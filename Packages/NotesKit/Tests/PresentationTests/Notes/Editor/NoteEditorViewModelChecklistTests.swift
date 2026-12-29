import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Listas de tareas en el editor: botón "Lista de tareas", edición, casillas, formato y guardado
/// (spec 007; plan D-6, D-7, D-10, D-11).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelChecklistTests {
    private let clock = ManualClock()
    private let repository = FakeNoteRepository()
    /// Fecha que `SaveNoteUseCase` pone a lo que guarda; distinta de la fecha de la nota (`Date.fixture`).
    private let savedAt = Date.fixture.addingTimeInterval(120)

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

    /// Editor de una nota existente con `blocks`, con el cursor en el contenido y `selection`.
    /// Si la nota acaba en tarea, el editor añade una línea de texto vacía al final.
    private func makeFocusedViewModel(
        _ blocks: [NoteBlock],
        selection: Range<Int>
    ) -> (NoteEditorViewModel, Note) {
        let note = Note.fixture(title: "Compras", blocks: blocks)
        let viewModel = makeViewModel(.note(note))
        viewModel.send(.fieldFocused(.content))
        viewModel.send(.selectionChanged(selection))
        return (viewModel, note)
    }

    private func expectNoScheduledSave(sourceLocation: SourceLocation = #_sourceLocation) async {
        await yieldMany()
        #expect(clock.sleeperCount == 0, sourceLocation: sourceLocation)
    }

    /// Deja pasar el guardado automático y devuelve la nota guardada.
    private func autosave(_ viewModel: NoteEditorViewModel) async throws -> Note {
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: .seconds(1))
        await waitUntil { repository.saveCallCount == 1 }
        await waitUntil { viewModel.state.saveStatus != .idle }
        return try #require(repository.notes.first)
    }

    // MARK: - Botón "Lista de tareas" (RF-2 a RF-4)

    @Test("given an editor just opened when no field has the cursor then the checklist button is disabled (RF-4)")
    func checklistDisabledWithoutFocus() {
        let viewModel = makeViewModel(.note(.fixture()))

        #expect(viewModel.state.isChecklistButtonEnabled == false)
    }

    @Test(
        "given the content focused when the title gets the cursor then the checklist button goes from enabled to disabled (RF-2, RF-3)"
    )
    func checklistFollowsFocus() {
        let viewModel = makeViewModel()

        viewModel.send(.fieldFocused(.content))
        let enabledInContent = viewModel.state.isChecklistButtonEnabled
        viewModel.send(.fieldFocused(.title))

        #expect(enabledInContent)
        #expect(viewModel.state.isChecklistButtonEnabled == false)
    }

    @Test(
        "given the cursor outside the content when the checklist button is tapped then nothing changes and no save is scheduled",
        arguments: [NoteEditorField?.none, .title])
    func checklistIgnoredWhenDisabled(field: NoteEditorField?) async {
        let note = Note.fixture(blocks: [.text("Leche")])
        let viewModel = makeViewModel(.note(note))
        if let field { viewModel.send(.fieldFocused(field)) }

        viewModel.send(.checklistButtonTapped)

        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        await expectNoScheduledSave()
    }

    // MARK: - Convertir (RF-5 a RF-13)

    @Test(
        "given the cursor in a text line when the checklist button is tapped then that line becomes a pending task and the cursor stays (RF-5, RF-13)"
    )
    func convertLineWithCursor() {
        let (viewModel, _) = makeFocusedViewModel([.text("uno\ndos")], selection: 5..<5)

        viewModel.send(.checklistButtonTapped)

        #expect(viewModel.state.content == .lines(("uno", .text), ("dos", .pending)))
        #expect(viewModel.state.selection == 5..<5)
        #expect(viewModel.state.focusedField == .content)
    }

    @Test(
        "given a selection over text lines and a completed task when the checklist button is tapped then text lines become pending, the task stays done and the selection stays (RF-7, RF-8, RF-13)"
    )
    func convertMixedSelection() {
        let blocks: [NoteBlock] = [.text("a\nb"), .task(NoteTask(text: "c", isDone: true)), .text("d")]
        let (viewModel, _) = makeFocusedViewModel(blocks, selection: 0..<5)

        viewModel.send(.checklistButtonTapped)

        #expect(viewModel.state.content.lineKinds == [.pending, .pending, .done, .text])
        #expect(viewModel.state.selection == 0..<5)
    }

    @Test(
        "given a selection over completed and pending formatted tasks when the checklist button is tapped then all become text with the same text and format (RF-9 to RF-12)"
    )
    func convertTasksBackToText() {
        let done = NoteText.styled(("Leche", .bold))
        let blocks: [NoteBlock] = [
            .task(NoteTask(text: done, isDone: true)), .task(NoteTask(text: "Pan")), .text("Fin"),
        ]
        let (viewModel, _) = makeFocusedViewModel(blocks, selection: 0..<9)

        viewModel.send(.checklistButtonTapped)

        #expect(viewModel.state.content == .lines((done, .text), ("Pan", .text), ("Fin", .text)))
        #expect(viewModel.state.selection == 0..<9)
    }

    @Test(
        "given an empty new note with the cursor in the content when the checklist button is tapped then it has one empty pending task"
    )
    func convertEmptyNewNote() {
        let viewModel = makeViewModel()
        viewModel.send(.fieldFocused(.content))

        viewModel.send(.checklistButtonTapped)

        #expect(viewModel.state.content == .lines(("", .pending)))
        #expect(viewModel.state.isContentEmpty == false)
    }

    @Test("given a line converted to a task when one second passes then saves the task with a new date (RF-36, RF-37)")
    func convertIsAutosaved() async throws {
        let (viewModel, note) = makeFocusedViewModel([.text("uno\ndos")], selection: 5..<5)

        viewModel.send(.checklistButtonTapped)
        #expect(viewModel.state.saveStatus == .idle)
        let saved = try await autosave(viewModel)

        #expect(saved.id == note.id)
        #expect(saved.blocks == [.text("uno"), .task(NoteTask(text: "dos"))])
        #expect(saved.updatedAt == savedAt)
        #expect(viewModel.state.headerDate == savedAt)
    }

    // MARK: - Escribir (RF-14 a RF-21)

    @Test(
        "given the cursor at the end of a completed task when Enter is typed then a pending task is added below (RF-14)"
    )
    func enterAtEndOfTask() {
        let (viewModel, _) = makeFocusedViewModel(
            [.task(NoteTask(text: "Leche", isDone: true)), .text("Pan")], selection: 5..<5)

        viewModel.send(.contentChanged(plainText: "Leche\n\nPan", selection: 6..<6))

        #expect(viewModel.state.content == .lines(("Leche", .done), ("", .pending), ("Pan", .text)))
        #expect(viewModel.state.selection == 6..<6)
    }

    @Test(
        "given the cursor in the middle of a completed formatted task when Enter is typed then the right-hand text moves to a pending task with its format (RF-14, RF-15)"
    )
    func enterInMiddleOfTask() {
        let text = NoteText.styled(("Leche ", []), ("de avena", .bold))
        let (viewModel, _) = makeFocusedViewModel([.task(NoteTask(text: text, isDone: true))], selection: 6..<6)

        viewModel.send(.contentChanged(plainText: "Leche \nde avena\n", selection: 7..<7))

        #expect(
            viewModel.state.content == .lines(("Leche ", .done), (.styled(("de avena", .bold)), .pending), ("", .text)))
        #expect(viewModel.state.selection == 7..<7)
    }

    @Test(
        "given the cursor in an empty task when Enter is typed then the line becomes text without a new line and the cursor stays (RF-16)"
    )
    func enterInEmptyTask() {
        let blocks: [NoteBlock] = [.task(NoteTask(text: "Leche")), .task(NoteTask(text: "")), .text("Fin")]
        let (viewModel, _) = makeFocusedViewModel(blocks, selection: 6..<6)

        viewModel.send(.contentChanged(plainText: "Leche\n\n\nFin", selection: 7..<7))

        #expect(viewModel.state.content == .lines(("Leche", .pending), ("", .text), ("Fin", .text)))
        #expect(viewModel.state.selection == 6..<6)
    }

    @Test(
        "given the cursor at the start of a completed formatted task when Enter is typed then an empty pending task is added above and the task stays done (RF-14)"
    )
    func enterAtStartOfCompletedTask() {
        let pan = NoteText.styled(("Pan", .bold))
        let (viewModel, _) = makeFocusedViewModel(
            [.text("Hoy"), .task(NoteTask(text: pan, isDone: true))], selection: 4..<4)

        viewModel.send(.contentChanged(plainText: "Hoy\n\nPan\n", selection: 5..<5))

        #expect(viewModel.state.content == .lines(("Hoy", .text), ("", .pending), (pan, .done), ("", .text)))
        #expect(viewModel.state.selection == 5..<5)
    }

    @Test(
        "given the cursor in a completed task when several lines are pasted then the first joins the task and the rest are pending tasks (RF-20)"
    )
    func pasteInTask() {
        let (viewModel, _) = makeFocusedViewModel([.task(NoteTask(text: "Compra", isDone: true))], selection: 6..<6)

        viewModel.send(.contentChanged(plainText: "Compras\nLeche\nPan\n", selection: 17..<17))

        #expect(
            viewModel.state.content
                == .lines(("Compras", .done), ("Leche", .pending), ("Pan", .pending), ("", .text)))
    }

    @Test("given the cursor in a text line when several lines are pasted then all of them are text (RF-21)")
    func pasteInText() {
        let (viewModel, _) = makeFocusedViewModel([.text("Nota")], selection: 4..<4)

        viewModel.send(.contentChanged(plainText: "Nota:\nuno", selection: 9..<9))

        #expect(viewModel.state.content == .lines(("Nota:", .text), ("uno", .text)))
    }

    @Test(
        "given a text line after a completed task when the newline between them is deleted then its text joins the task (RF-18)"
    )
    func deletingNewlineMergesIntoTask() {
        let (viewModel, _) = makeFocusedViewModel(
            [.task(NoteTask(text: "Leche", isDone: true)), .text(" entera")], selection: 5..<6)

        viewModel.send(.contentChanged(plainText: "Leche entera", selection: 5..<5))

        #expect(viewModel.state.content == .lines(("Leche entera", .done)))
        #expect(viewModel.state.selection == 5..<5)
    }

    @Test(
        "given bold active in a task when a character is typed then it is inserted bold and the task keeps its state (RF-19, RF-34)"
    )
    func typedTextTakesTypingStyles() {
        let (viewModel, _) = makeFocusedViewModel([.task(NoteTask(text: "Le"))], selection: 2..<2)
        viewModel.send(.formatOptionTapped(.bold))

        viewModel.send(.contentChanged(plainText: "Lec\n", selection: 3..<3))

        #expect(viewModel.state.content == .lines((.styled(("Le", []), ("c", .bold)), .pending), ("", .text)))
    }

    // MARK: - Borrar al inicio de una línea (RF-17, RF-18)

    @Test(
        "given the cursor at the start of a completed task when deleting backward then it becomes text and the cursor stays (RF-17)"
    )
    func deleteBackwardAtTaskStart() {
        let pan = NoteText.styled(("Pan", .bold))
        let (viewModel, _) = makeFocusedViewModel(
            [.text("Leche"), .task(NoteTask(text: pan, isDone: true))], selection: 6..<6)

        viewModel.send(.deleteBackwardAtLineStart(line: 1))

        #expect(viewModel.state.content == .lines(("Leche", .text), (pan, .text), ("", .text)))
        #expect(viewModel.state.selection == 6..<6)
    }

    @Test(
        "given the cursor at the start of a text line after a completed task when deleting backward then its text joins the task (RF-18)"
    )
    func deleteBackwardJoinsTask() {
        let (viewModel, _) = makeFocusedViewModel(
            [.task(NoteTask(text: "Leche", isDone: true)), .text(" entera")], selection: 6..<6)

        viewModel.send(.deleteBackwardAtLineStart(line: 1))

        #expect(viewModel.state.content == .lines(("Leche entera", .done)))
        #expect(viewModel.state.selection == 5..<5)
    }

    @Test("given the cursor at the start of the first line being text when deleting backward then nothing changes")
    func deleteBackwardAtContentStart() async {
        let (viewModel, note) = makeFocusedViewModel([.text("Hola")], selection: 0..<0)

        viewModel.send(.deleteBackwardAtLineStart(line: 0))

        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.selection == 0..<0)
        await expectNoScheduledSave()
    }

    // MARK: - Casillas (RF-23 a RF-27, RF-31, RF-36, RF-37)

    @Test(
        "given a pending task with bold and strikethrough when its checkbox is tapped twice then it is completed and pending again without changing text, format, selection or focus"
    )
    func checkboxTogglesKeepingEverythingElse() {
        let text = NoteText.styled(("Leche", [.bold, .strikethrough]))
        let (viewModel, _) = makeFocusedViewModel([.task(NoteTask(text: text)), .text("Fin")], selection: 8..<8)

        viewModel.send(.taskCheckboxTapped(line: 0))
        let afterFirst = viewModel.state.content
        viewModel.send(.taskCheckboxTapped(line: 0))

        #expect(afterFirst == .lines((text, .done), ("Fin", .text)))
        #expect(viewModel.state.content == .lines((text, .pending), ("Fin", .text)))
        #expect(viewModel.state.selection == 8..<8)
        #expect(viewModel.state.focusedField == .content)
    }

    @Test("given no field focused when a checkbox is tapped then the task changes and no field gets the cursor (RF-26)")
    func checkboxWithoutFocus() {
        let viewModel = makeViewModel(.note(.fixture(blocks: [.task(NoteTask(text: "Leche"))])))

        viewModel.send(.taskCheckboxTapped(line: 0))

        #expect(viewModel.state.content.lineKinds == [.done, .text])
        #expect(viewModel.state.focusedField == nil)
        #expect(viewModel.state.selection == nil)
    }

    @Test("given a task marked done when one second passes then saves its state with a new date (RF-36, RF-37)")
    func checkboxIsAutosaved() async throws {
        let note = Note.fixture(title: "Compras", blocks: [.task(NoteTask(text: "Leche")), .text("Fin")])
        let viewModel = makeViewModel(.note(note))

        viewModel.send(.taskCheckboxTapped(line: 0))
        #expect(viewModel.state.saveStatus == .idle)
        let saved = try await autosave(viewModel)

        #expect(saved.blocks == [.task(NoteTask(text: "Leche", isDone: true)), .text("Fin")])
        #expect(saved.updatedAt == savedAt)
        #expect(viewModel.state.headerDate == savedAt)
    }

    @Test("given a text line when a checkbox notice arrives for it then nothing changes and no save is scheduled")
    func checkboxOnTextLineIgnored() async {
        let note = Note.fixture(blocks: [.text("Leche")])
        let viewModel = makeViewModel(.note(note))

        viewModel.send(.taskCheckboxTapped(line: 0))

        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        await expectNoScheduledSave()
    }

    // MARK: - Formato en tareas (RF-32 a RF-34)

    @Test(
        "given a selection over a completed task without stored strikethrough when the menu opens then strikethrough is not active (RF-32)"
    )
    func completedTaskMenuWithoutStrikethrough() {
        let (viewModel, _) = makeFocusedViewModel([.task(NoteTask(text: "Leche", isDone: true))], selection: 0..<5)

        viewModel.send(.formatButtonTapped)

        #expect(viewModel.state.isFormatMenuPresented)
        #expect(viewModel.state.formatMenuActiveStyles == [])
    }

    @Test(
        "given a selection over a completed task with stored strikethrough when the menu opens then strikethrough is active (RF-32)"
    )
    func completedTaskMenuWithStrikethrough() {
        let text = NoteText.styled(("Leche", .strikethrough))
        let (viewModel, _) = makeFocusedViewModel([.task(NoteTask(text: text, isDone: true))], selection: 0..<5)

        viewModel.send(.formatButtonTapped)

        #expect(viewModel.state.formatMenuActiveStyles == .strikethrough)
    }

    @Test(
        "given a selection inside a task when bold is chosen then the task text is bold and the task keeps its state (RF-33, RF-34)"
    )
    func boldInTask() {
        let (viewModel, _) = makeFocusedViewModel(
            [.task(NoteTask(text: "Leche de avena", isDone: true))], selection: 0..<5)

        let enabled = viewModel.state.isFormatButtonEnabled
        viewModel.send(.formatOptionTapped(.bold))

        #expect(enabled)
        #expect(viewModel.state.content == .lines((.styled(("Leche", .bold), (" de avena", [])), .done), ("", .text)))
        #expect(viewModel.state.selection == 0..<5)
    }

    @Test(
        "given a selection fully bold across two lines when bold is chosen then bold is removed from all of it (spec 006, RF-11)"
    )
    func boldRemovedAcrossLines() {
        let (viewModel, _) = makeFocusedViewModel(
            [.task(NoteTask(text: .styled(("Leche", .bold)))), .text(.styled(("Pan", .bold)))], selection: 0..<9)

        let activeBefore = viewModel.state.formatMenuActiveStyles
        viewModel.send(.formatOptionTapped(.bold))

        #expect(activeBefore == .bold)
        #expect(viewModel.state.content == .lines(("Leche", .pending), ("Pan", .text)))
    }

    // MARK: - Guardar y reabrir (RF-38, RF-42, RF-43)

    @Test(
        "given lines converted and a task marked when saved and reopened then the editor shows the same tasks and states (RF-38)"
    )
    func reopenShowsSameContent() async throws {
        let (viewModel, _) = makeFocusedViewModel([.text("Leche\nPan")], selection: 0..<9)
        viewModel.send(.checklistButtonTapped)
        viewModel.send(.taskCheckboxTapped(line: 1))
        let saved = try await autosave(viewModel)

        let reopened = makeViewModel(.note(saved))

        #expect(saved.blocks == [.task(NoteTask(text: "Leche")), .task(NoteTask(text: "Pan", isDone: true))])
        #expect(reopened.state.content == .lines(("Leche", .pending), ("Pan", .done), ("", .text)))
    }

    @Test(
        "given a new note where only the checklist button was tapped when back tapped then closes without saving (RF-42)"
    )
    func onlyEmptyTaskIsNotSaved() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.fieldFocused(.content))
        viewModel.send(.checklistButtonTapped)

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(repository.saveCallCount == 0)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test(
        "given a new note with a title and only empty tasks when autosaved then saves the title without tasks (RF-43)")
    func titleWithEmptyTasksSavesTitle() async throws {
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("Compras"))
        viewModel.send(.fieldFocused(.content))
        viewModel.send(.checklistButtonTapped)

        let saved = try await autosave(viewModel)

        #expect(saved.title == "Compras")
        #expect(saved.blocks == [])
    }
}
