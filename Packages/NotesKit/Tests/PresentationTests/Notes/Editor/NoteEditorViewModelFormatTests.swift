import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Formato de texto en el editor: foco, botón "Aa", menú, selección y formatos activos
/// (spec 006, RF-1 a RF-19, RF-25 a RF-28, RF-38).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelFormatTests {
    private let clock = ManualClock()
    private let repository = FakeNoteRepository()
    /// Fecha que `SaveNoteUseCase` pone a lo que guarda; distinta de la fecha de la nota (`Date.fixture`).
    private let savedAt = Date.fixture.addingTimeInterval(120)
    private let task = NoteBlock.task(NoteTask(text: "Leche"))

    private func makeViewModel(_ destination: NoteEditorTarget = .newNote(category: nil)) -> NoteEditorViewModel {
        NoteEditorViewModel(
            destination: destination,
            saveNote: SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(savedAt)),
            deleteNote: DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(.fixture)),
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: FakeSettingsRepository()),
            getAutosave: GetAutosaveUseCase(settings: FakeSettingsRepository(isAutosaveEnabled: true)),
            keepDraft: KeepNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            discardDraft: DiscardNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            importImage: ImportNoteImageUseCase(repository: FakeNoteImageRepository()),
            loadImageData: LoadNoteImageDataUseCase(repository: FakeNoteImageRepository()),
            cameraAccess: FakeCameraAccess(),
            clock: clock,
            dateProvider: FixedDateProvider(.fixture)
        )
    }

    /// Editor de una nota existente con `text` como único bloque, con el cursor en él y `selection`.
    private func makeFocusedViewModel(
        _ text: NoteText,
        selection: Range<Int>? = nil
    ) -> (NoteEditorViewModel, Note) {
        let note = Note.fixture(title: "Proyecto", blocks: [.text(text)])
        let viewModel = makeViewModel(.note(note))
        viewModel.send(.fieldFocused(.content))
        if let selection {
            viewModel.send(.selectionChanged(selection))
        }
        return (viewModel, note)
    }

    /// Cede el actor para que un guardado programado registre su espera, y comprueba que no hay ninguno.
    private func expectNoScheduledSave(sourceLocation: SourceLocation = #_sourceLocation) async {
        await yieldMany()
        #expect(clock.sleeperCount == 0, sourceLocation: sourceLocation)
    }

    // MARK: - Foco y botón "Aa" (RF-1 a RF-3)

    @Test("given an editor just opened when no field has the cursor then the format button is disabled")
    func formatButtonDisabledWithoutFocus() {
        let viewModel = makeViewModel(.note(.fixture()))

        #expect(viewModel.state.focusedField == nil)
        #expect(viewModel.state.isFormatButtonEnabled == false)
    }

    @Test("given the content focused when the title gets the cursor then the format button goes from enabled to disabled")
    func focusEnablesAndDisablesFormatButton() {
        let viewModel = makeViewModel()

        viewModel.send(.fieldFocused(.content))
        let enabledInContent = viewModel.state.isFormatButtonEnabled
        viewModel.send(.fieldFocused(.title))

        #expect(enabledInContent)
        #expect(viewModel.state.focusedField == .title)
        #expect(viewModel.state.isFormatButtonEnabled == false)
    }

    @Test("given the content focused when it loses the cursor then no field is focused and the format button is disabled")
    func unfocusingContentDisablesFormatButton() {
        let viewModel = makeViewModel()
        viewModel.send(.fieldFocused(.content))

        viewModel.send(.fieldUnfocused(.content))

        #expect(viewModel.state.focusedField == nil)
        #expect(viewModel.state.isFormatButtonEnabled == false)
    }

    @Test("given the cursor moved from title to content when the title unfocus notice arrives late then the content stays focused")
    func lateUnfocusOfOtherFieldIsIgnored() {
        let viewModel = makeViewModel()
        viewModel.send(.fieldFocused(.title))
        viewModel.send(.fieldFocused(.content))

        viewModel.send(.fieldUnfocused(.title))

        #expect(viewModel.state.focusedField == .content)
        #expect(viewModel.state.isFormatButtonEnabled)
    }

    @Test(
        "given a note with a task when the content gets the cursor then the format button is enabled (spec 007, RF-33)"
    )
    func taskFocusEnablesFormatButton() {
        let viewModel = makeViewModel(.note(.fixture(blocks: [task, .text("Fin")])))

        viewModel.send(.fieldFocused(.content))

        #expect(viewModel.state.isFormatButtonEnabled)
    }

    @Test("given the format menu open when the content loses the cursor then the menu closes")
    func unfocusingContentClosesMenu() {
        let (viewModel, _) = makeFocusedViewModel("Hola")
        viewModel.send(.formatButtonTapped)

        viewModel.send(.fieldUnfocused(.content))

        #expect(viewModel.state.isFormatMenuPresented == false)
    }

    @Test("given the format menu open when the title gets the cursor then the menu closes")
    func focusingTitleClosesMenu() {
        let (viewModel, _) = makeFocusedViewModel("Hola")
        viewModel.send(.formatButtonTapped)

        viewModel.send(.fieldFocused(.title))

        #expect(viewModel.state.isFormatMenuPresented == false)
    }

    @Test("given a selection and typing styles in the content when the title gets the cursor then both are reset")
    func changingFieldResetsSelectionAndTypingStyles() {
        let text = NoteText.styled(("ab", .bold))
        let viewModel = makeViewModel(.note(.fixture(blocks: [.text(text), task, .text("Fin")])))
        viewModel.send(.fieldFocused(.content))
        viewModel.send(.selectionChanged(2..<2))
        let stylesBefore = viewModel.state.typingStyles

        viewModel.send(.fieldFocused(.title))

        #expect(stylesBefore == .bold)
        #expect(viewModel.state.focusedField == .title)
        #expect(viewModel.state.selection == nil)
        #expect(viewModel.state.typingStyles == [])
    }

    @Test("given a focused text block with a selection when the same field focus notice repeats then the selection is kept")
    func repeatedFocusKeepsSelection() {
        let (viewModel, _) = makeFocusedViewModel(.styled(("ab", .bold)), selection: 0..<2)

        viewModel.send(.fieldFocused(.content))

        #expect(viewModel.state.selection == 0..<2)
        #expect(viewModel.state.typingStyles == .bold)
    }

    // MARK: - Menú (RF-4 a RF-6)

    @Test(
        "given the cursor outside the content when the format button is tapped then the menu does not open",
        arguments: [NoteEditorField?.none, .title])
    func formatButtonIgnoredOutsideContent(field: NoteEditorField?) {
        let viewModel = makeViewModel()
        if let field { viewModel.send(.fieldFocused(field)) }

        viewModel.send(.formatButtonTapped)

        #expect(viewModel.state.isFormatMenuPresented == false)
    }

    @Test("given the cursor in the content when the format button is tapped then the menu opens")
    func formatButtonOpensMenu() {
        let (viewModel, _) = makeFocusedViewModel("Hola")

        viewModel.send(.formatButtonTapped)

        #expect(viewModel.state.isFormatMenuPresented)
    }

    @Test("given the menu open with a selection when dismissed then it closes without changing text, formats or saving")
    func menuDismissedChangesNothing() async {
        let (viewModel, note) = makeFocusedViewModel("Hola mundo", selection: 0..<4)
        viewModel.send(.formatButtonTapped)

        viewModel.send(.formatMenuDismissed)

        #expect(viewModel.state.isFormatMenuPresented == false)
        #expect(viewModel.state.content.blocks == note.blocks)
        #expect(viewModel.state.typingStyles == [])
        #expect(viewModel.state.selection == 0..<4)
        await expectNoScheduledSave()
    }

    @Test("given the menu open when an option is tapped then the menu closes")
    func optionTappedClosesMenu() {
        let (viewModel, _) = makeFocusedViewModel("Hola", selection: 4..<4)
        viewModel.send(.formatButtonTapped)

        viewModel.send(.formatOptionTapped(.bold))

        #expect(viewModel.state.isFormatMenuPresented == false)
    }

    // MARK: - Con selección (RF-9 a RF-12, RF-25, RF-26)

    @Test("given a plain selection when bold is chosen then the selection becomes bold and stays selected")
    func boldAppliedToSelection() {
        let (viewModel, _) = makeFocusedViewModel("Un café hoy", selection: 0..<7)

        viewModel.send(.formatOptionTapped(.bold))

        #expect(viewModel.state.content.blocks == [.text(.styled(("Un café", .bold), (" hoy", [])))])
        #expect(viewModel.state.selection == 0..<7)
        #expect(viewModel.state.formatMenuActiveStyles == .bold)
    }

    @Test("given a selection partly underlined when underline is chosen then all of it is underlined")
    func formatAppliedToMixedSelection() {
        let (viewModel, _) = makeFocusedViewModel(.styled(("Reu", .underline), ("nión hoy", [])), selection: 0..<7)

        viewModel.send(.formatOptionTapped(.underline))

        #expect(viewModel.state.content.blocks == [.text(.styled(("Reunión", .underline), (" hoy", [])))])
    }

    @Test("given a selection fully struck through when strikethrough is chosen then it is removed from all of it")
    func formatRemovedFromFullSelection() {
        let (viewModel, _) = makeFocusedViewModel(.styled(("Revisar", .strikethrough), (" textos", [])), selection: 0..<7)

        viewModel.send(.formatOptionTapped(.strikethrough))

        #expect(viewModel.state.content.blocks == [.text("Revisar textos")])
        #expect(viewModel.state.selection == 0..<7)
    }

    @Test("given a bold selection when underline is chosen then it keeps bold and adds underline")
    func formatKeepsOtherFormats() {
        let (viewModel, _) = makeFocusedViewModel(.styled(("viernes 12", .bold)), selection: 0..<10)

        viewModel.send(.formatOptionTapped(.underline))

        #expect(viewModel.state.content.blocks == [.text(.styled(("viernes 12", [.bold, .underline])))])
    }

    @Test("given a format applied to a selection when one second passes then saves the formatted text with a new date")
    func formatOnSelectionIsAutosaved() async throws {
        let (viewModel, note) = makeFocusedViewModel("Un café hoy", selection: 3..<7)

        viewModel.send(.formatOptionTapped(.bold))
        #expect(viewModel.state.saveStatus == .idle)
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }

        let saved = try #require(repository.notes.first)
        #expect(saved.id == note.id)
        #expect(saved.blocks == [.text(.styled(("Un ", []), ("café", .bold), (" hoy", [])))])
        #expect(saved.updatedAt == savedAt)
        #expect(viewModel.state.headerDate == savedAt)
    }

    /// RF-38: lo que se escriba sobre la selección toma los formatos de su primer carácter, que
    /// acaban de cambiar. `FormattedTextView` fija los `typingAttributes` desde `state.typingStyles`.
    @Test("given a plain selection when bold is applied to it then typing over the selection is bold")
    func typingStylesFollowFormattedSelection() {
        let (viewModel, _) = makeFocusedViewModel("Un café hoy", selection: 0..<7)

        viewModel.send(.formatOptionTapped(.bold))

        #expect(viewModel.state.typingStyles == .bold)
    }

    // MARK: - Sin selección (RF-13, RF-14, RF-27)

    @Test("given only a cursor when bold is chosen twice then it is activated and deactivated for typing")
    func typingStyleToggledWithoutSelection() {
        let (viewModel, note) = makeFocusedViewModel("Hola", selection: 4..<4)

        viewModel.send(.formatOptionTapped(.bold))
        let afterFirst = viewModel.state.typingStyles
        viewModel.send(.formatOptionTapped(.bold))

        #expect(afterFirst == .bold)
        #expect(viewModel.state.typingStyles == [])
        #expect(viewModel.state.content.blocks == note.blocks)
    }

    @Test("given an empty new note with the cursor in the content when underline is chosen then it is active for typing")
    func typingStyleOnEmptyContent() {
        let viewModel = makeViewModel()
        viewModel.send(.fieldFocused(.content))

        viewModel.send(.formatOptionTapped(.underline))

        #expect(viewModel.state.typingStyles == .underline)
        #expect(viewModel.state.formatMenuActiveStyles == .underline)
    }

    @Test("given only a cursor when a format is activated then no save is scheduled and the date does not change")
    func typingStyleDoesNotScheduleSave() async {
        let (viewModel, note) = makeFocusedViewModel("Hola", selection: 2..<2)

        viewModel.send(.formatOptionTapped(.strikethrough))

        await expectNoScheduledSave()
        #expect(viewModel.state.saveStatus == .saved)
        #expect(viewModel.state.headerDate == note.updatedAt)
    }

    @Test("given a format activated without writing when back tapped then closes without saving the note")
    func typingStyleWithoutWritingLeavesNoteUnchanged() async {
        let (viewModel, _) = makeFocusedViewModel("Hola", selection: 4..<4)
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.formatOptionTapped(.bold))

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(repository.saveCallCount == 0)
    }

    @Test("given first effects subscription cancelled and a format activated when back tapped then the new stream receives close")
    func effectsSurviveResubscriptionAfterFormat() async {
        let (viewModel, _) = makeFocusedViewModel("Hola", selection: 4..<4)
        let first = viewModel.effects()
        let consumer = Task { for await _ in first {} }
        consumer.cancel()
        await consumer.value
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.formatOptionTapped(.bold))

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }

    // MARK: - Solo el contenido tiene formato (RF-18, RF-19)

    @Test("given the cursor in the title when a format option arrives then nothing changes")
    func formatOptionIgnoredInTitle() async {
        let note = Note.fixture(title: "Proyecto", blocks: [.text("Hola")])
        let viewModel = makeViewModel(.note(note))
        viewModel.send(.fieldFocused(.title))

        viewModel.send(.formatOptionTapped(.bold))

        #expect(viewModel.state.title == "Proyecto")
        #expect(viewModel.state.content.blocks == note.blocks)
        #expect(viewModel.state.typingStyles == [])
        await expectNoScheduledSave()
    }

    @Test("given formatted content when the title changes then the saved title is plain text")
    func titleStaysPlain() async throws {
        let (viewModel, _) = makeFocusedViewModel(.styled(("Hola", .bold)), selection: 4..<4)
        viewModel.send(.formatOptionTapped(.underline))

        viewModel.send(.titleChanged("Reunión"))
        // El guardado y el cierre del paso de deshacer (spec 008, D-5).
        await waitUntil { clock.sleeperCount == 2 }
        clock.advance(by: .seconds(1))
        await waitUntil { repository.saveCallCount == 1 }

        let saved = try #require(repository.notes.first)
        #expect(saved.title == "Reunión")
        #expect(saved.blocks == [.text(.styled(("Hola", .bold)))])
    }

    // MARK: - Escribir (RF-15)

    @Test("given text with format typed in the focused block when one second passes then saves it with its format")
    func contentChangedSavesFormat() async throws {
        let (viewModel, _) = makeFocusedViewModel("Hola", selection: 4..<4)
        viewModel.send(.formatOptionTapped(.bold))
        let typed = NoteText.styled(("Hola", []), (" mundo", .bold))

        viewModel.send(.contentChanged(plainText: "Hola mundo", selection: 10..<10))
        // El guardado y el cierre del paso de deshacer (spec 008, D-5).
        await waitUntil { clock.sleeperCount == 2 }
        clock.advance(by: .seconds(1))
        await waitUntil { repository.saveCallCount == 1 }

        let saved = try #require(repository.notes.first)
        #expect(saved.blocks == [.text(typed)])
        #expect(viewModel.state.content.blocks == [.text(typed)])
    }

    @Test("given an active format when text changes then the selection is updated and typing styles are not recalculated")
    func contentChangedUpdatesSelectionOnly() {
        let (viewModel, _) = makeFocusedViewModel("Hola", selection: 4..<4)
        viewModel.send(.formatOptionTapped(.underline))

        viewModel.send(.contentChanged(plainText: "Hola!", selection: 5..<5))

        #expect(viewModel.state.selection == 5..<5)
        #expect(viewModel.state.typingStyles == .underline)
    }

    @Test("given the same text with a new selection when text change arrives then only the selection changes and no save is scheduled")
    func sameTextDoesNotScheduleSave() async {
        let (viewModel, note) = makeFocusedViewModel("Hola", selection: 4..<4)

        viewModel.send(.contentChanged(plainText: "Hola", selection: 1..<1))

        #expect(viewModel.state.selection == 1..<1)
        #expect(viewModel.state.content.blocks == note.blocks)
        await expectNoScheduledSave()
    }

    @Test(
        "given the cursor in the title when the content text changes then the text changes and the selection does not"
    )
    func textChangeWithoutContentFocusIgnoresSelection() {
        let viewModel = makeViewModel(.note(.fixture(blocks: [.text("Uno"), task, .text("Dos")])))
        viewModel.send(.fieldFocused(.title))

        viewModel.send(.contentChanged(plainText: "Uno!\nLeche\nDos", selection: 4..<4))

        #expect(viewModel.state.content == .lines(("Uno!", .text), ("Leche", .pending), ("Dos", .text)))
        #expect(viewModel.state.selection == nil)
    }

    // MARK: - Mover el cursor (RF-16, RF-17, RF-38)

    @Test("given the cursor moved after a bold and underlined character then those formats are active")
    func cursorTakesPreviousCharacterFormats() {
        let (viewModel, _) = makeFocusedViewModel(.styled(("Lanzamiento ", []), ("viernes", [.bold, .underline])))

        viewModel.send(.selectionChanged(15..<15))

        #expect(viewModel.state.selection == 15..<15)
        #expect(viewModel.state.typingStyles == [.bold, .underline])
    }

    @Test("given formatted text when the cursor moves to the start then no format is active")
    func cursorAtStartHasNoFormats() {
        let (viewModel, _) = makeFocusedViewModel(.styled(("viernes", .bold)), selection: 3..<3)

        viewModel.send(.selectionChanged(0..<0))

        #expect(viewModel.state.typingStyles == [])
    }

    @Test("given a selection starting on a struck through character then its formats are active for typing over it")
    func selectionTakesFirstCharacterFormats() {
        let (viewModel, _) = makeFocusedViewModel(.styled(("ab", .bold), ("cd", .strikethrough), ("ef", [])))

        viewModel.send(.selectionChanged(2..<6))

        #expect(viewModel.state.selection == 2..<6)
        #expect(viewModel.state.typingStyles == .strikethrough)
    }

    @Test("given a format activated without writing when the same selection notice repeats then the format stays active")
    func repeatedSelectionKeepsActivatedFormat() {
        let (viewModel, _) = makeFocusedViewModel("Hola", selection: 2..<2)
        viewModel.send(.formatOptionTapped(.bold))

        viewModel.send(.selectionChanged(2..<2))

        #expect(viewModel.state.typingStyles == .bold)
    }

    @Test("given a format activated without writing when the cursor moves after a plain character then it is no longer active")
    func movingCursorDropsActivatedFormat() {
        let (viewModel, _) = makeFocusedViewModel("Hola", selection: 2..<2)
        viewModel.send(.formatOptionTapped(.bold))

        viewModel.send(.selectionChanged(3..<3))

        #expect(viewModel.state.typingStyles == [])
    }

    @Test("given the cursor in the title when a content selection notice arrives then it is ignored")
    func selectionWithoutContentFocusIgnored() {
        let viewModel = makeViewModel(.note(.fixture(blocks: [.text(.styled(("Uno", .bold))), task, .text("Dos")])))
        viewModel.send(.fieldFocused(.title))

        viewModel.send(.selectionChanged(3..<3))

        #expect(viewModel.state.selection == nil)
        #expect(viewModel.state.typingStyles == [])
    }

    // MARK: - Reabrir (RF-28)

    @Test("given a note saved with formats when reopened then the editor shows the same formatted text")
    func reopenedNoteKeepsFormats() async throws {
        let (viewModel, _) = makeFocusedViewModel("Un café hoy", selection: 3..<7)
        viewModel.send(.formatOptionTapped(.bold))
        viewModel.send(.formatOptionTapped(.underline))
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }
        let saved = try #require(repository.notes.first)

        let reopened = makeViewModel(.note(saved))

        let expected = NoteText.styled(("Un ", []), ("café", [.bold, .underline]), (" hoy", []))
        #expect(reopened.state.content.blocks == [.text(expected)])
        #expect(reopened.state.content.blocks == viewModel.state.content.blocks)
    }
}
