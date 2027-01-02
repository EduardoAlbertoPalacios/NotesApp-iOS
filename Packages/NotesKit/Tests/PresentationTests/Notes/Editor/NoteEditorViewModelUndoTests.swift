import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Deshacer y rehacer en el editor: qué se registra, cómo se agrupa, qué se restaura y cómo se
/// guarda (spec 008; plan D-2, D-3, D-5, D-6, D-7, D-11). Las reglas puras de `NoteUndo` se
/// prueban en `DomainTests`; aquí se escribe como lo hacen las vistas, una pulsación cada vez.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelUndoTests {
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

    /// Editor de una nota existente con `blocks`, con el cursor del contenido en `selection`.
    private func makeContentFocusedViewModel(
        _ blocks: [NoteBlock],
        selection: Range<Int>
    ) -> (NoteEditorViewModel, Note) {
        let note = Note.fixture(title: "Compras", blocks: blocks)
        let viewModel = makeViewModel(.note(note))
        focusContent(viewModel, at: selection)
        return (viewModel, note)
    }

    /// Como `FormattedTextView`: el contenido toma el foco y avisa de dónde queda el cursor.
    private func focusContent(_ viewModel: NoteEditorViewModel, at selection: Range<Int>) {
        viewModel.send(.fieldFocused(.content))
        viewModel.send(.selectionChanged(selection))
    }

    /// Como el campo del título: toma el foco y avisa de dónde queda el cursor.
    private func focusTitle(_ viewModel: NoteEditorViewModel, at selection: Range<Int>) {
        viewModel.send(.fieldFocused(.title))
        viewModel.send(.titleSelectionChanged(selection))
    }

    /// Escribe `text` en el contenido una pulsación cada vez, sustituyendo la selección: envía el
    /// texto plano resultante y el cursor tras el carácter, como `FormattedTextView`.
    private func typeInContent(
        _ text: String,
        _ viewModel: NoteEditorViewModel,
        origin: NoteEditOrigin = .keyboard,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        for character in text {
            guard let selection = viewModel.state.selection else {
                Issue.record("El contenido no tiene el cursor", sourceLocation: sourceLocation)
                return
            }
            let typed = String(character)
            let plain = viewModel.state.content.text.plainText as NSString
            let result = plain.replacingCharacters(in: NSRange(selection), with: typed)
            let cursor = selection.lowerBound + typed.utf16.count
            viewModel.send(.contentChanged(plainText: result, selection: cursor..<cursor, origin: origin))
        }
    }

    /// Pega `text` sobre la selección del contenido en un solo cambio (RF-20).
    private func pasteInContent(_ text: String, _ viewModel: NoteEditorViewModel) {
        guard let selection = viewModel.state.selection else {
            Issue.record("El contenido no tiene el cursor")
            return
        }
        let plain = viewModel.state.content.text.plainText as NSString
        let result = plain.replacingCharacters(in: NSRange(selection), with: text)
        let cursor = selection.lowerBound + text.utf16.count
        viewModel.send(.contentChanged(plainText: result, selection: cursor..<cursor, origin: .pasteboard))
    }

    /// Escribe `text` en el título una pulsación cada vez, con el cursor tras el carácter.
    private func typeInTitle(_ text: String, _ viewModel: NoteEditorViewModel) {
        for character in text {
            let title = viewModel.state.title as NSString
            let selection = viewModel.state.titleSelection ?? title.length..<title.length
            let typed = String(character)
            let result = title.replacingCharacters(in: NSRange(selection), with: typed)
            let cursor = selection.lowerBound + typed.utf16.count
            viewModel.send(.titleChanged(result, selection: cursor..<cursor))
        }
    }

    private func apply(_ color: NoteColor, in viewModel: NoteEditorViewModel) {
        viewModel.send(.colorButtonTapped)
        viewModel.send(.colorOptionTapped(color))
        viewModel.send(.applyColorTapped)
    }

    /// Deja pasar 1 s tras escribir: se cierran el guardado automático y el paso de escritura
    /// (los dos `sleep` duran 1 s), y espera a que el guardado número `saveNumber` termine.
    private func letTypingSettle(_ viewModel: NoteEditorViewModel, saveNumber: Int = 1) async {
        await waitUntil { clock.sleeperCount == 2 }
        clock.advance(by: .seconds(1))
        await waitUntil { repository.saveCallCount == saveNumber }
        await waitUntil { viewModel.state.saveStatus != .idle }
        await yieldMany()
    }

    /// Deja pasar el guardado automático programado al deshacer o rehacer (sin paso de escritura
    /// abierto, solo hay un `sleep`).
    private func letRestoreSave(_ viewModel: NoteEditorViewModel, saveNumber: Int) async {
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: .seconds(1))
        await waitUntil { repository.saveCallCount == saveNumber }
        await waitUntil { viewModel.state.saveStatus != .idle }
    }

    // MARK: - Al abrir (RF-2, RF-4, RF-5)

    @Test(
        "given a note just opened when nothing was edited then there is nothing to undo or redo (RF-2, RF-4, RF-5)",
        arguments: [NoteEditorTarget.newNote(category: nil), .note(.fixture())])
    func emptyHistoryAtOpen(destination: NoteEditorTarget) {
        let viewModel = makeViewModel(destination)

        #expect(viewModel.state.canUndo == false)
        #expect(viewModel.state.canRedo == false)
        #expect(viewModel.state.cursorRequest == nil)
    }

    @Test("given nothing to undo or redo when undo and redo are requested then the state does not change (RF-8, RF-16)")
    func undoAndRedoWithEmptyHistoryDoNothing() async {
        let viewModel = makeViewModel(.note(.fixture()))
        focusContent(viewModel, at: 3..<3)
        let initial = viewModel.state

        viewModel.send(.undoRequested)
        viewModel.send(.redoRequested)
        await yieldMany()

        #expect(viewModel.state == initial)
        #expect(clock.sleeperCount == 0)
    }

    // MARK: - Qué se registra (RF-18 a RF-25)

    @Test("given the title focused when typing then it can be undone back to the empty title (RF-18)")
    func titleTypingIsRecorded() {
        let viewModel = makeViewModel()
        focusTitle(viewModel, at: 0..<0)

        typeInTitle("Compras", viewModel)
        let canUndoAfterTyping = viewModel.state.canUndo
        viewModel.send(.undoRequested)

        #expect(canUndoAfterTyping)
        #expect(viewModel.state.title == "")
        #expect(viewModel.state.focusedField == .title)
        #expect(viewModel.state.titleSelection == 0..<0)
        #expect(viewModel.state.cursorRequest?.cursor == .title(0..<0))
        #expect(viewModel.state.canUndo == false)
        #expect(viewModel.state.canRedo)
    }

    @Test("given the content focused when typing then it can be undone back to the empty content (RF-19, CL-10)")
    func contentTypingIsRecorded() {
        let viewModel = makeViewModel()
        focusContent(viewModel, at: 0..<0)

        typeInContent("Leche", viewModel)
        let canUndoAfterTyping = viewModel.state.canUndo
        viewModel.send(.undoRequested)

        #expect(canUndoAfterTyping)
        #expect(viewModel.state.content == NoteContent(blocks: [.text("")]))
        #expect(viewModel.state.isContentEmpty)
        #expect(viewModel.state.canUndo == false)
    }

    @Test(
        "given typing in progress when pasting then the paste is its own step and undo keeps the typing (RF-20, RF-33)"
    )
    func pasteIsItsOwnStep() {
        let (viewModel, _) = makeContentFocusedViewModel([.text("Hola")], selection: 4..<4)
        typeInContent("!", viewModel)

        pasteInContent("hoy", viewModel)
        viewModel.send(.undoRequested)

        #expect(viewModel.state.content.text.plainText == "Hola!")
        #expect(viewModel.state.selection == 5..<5)
        #expect(viewModel.state.canUndo)
    }

    @Test(
        "given a selection over formatted tasks when pasting over it then one undo restores text, format, tasks (CL-3)"
    )
    func pasteOverSelectionUndoRestoresTasksAndFormat() {
        let blocks: [NoteBlock] = [
            .task(NoteTask(text: "Leche")),
            .task(NoteTask(text: .styled(("Pan", .bold)), isDone: true)),
            .text("Fin"),
        ]
        let (viewModel, _) = makeContentFocusedViewModel(blocks, selection: 3..<8)

        pasteInContent("XY", viewModel)
        let pasted = viewModel.state.content
        viewModel.send(.undoRequested)

        #expect(pasted != NoteContent(blocks: blocks))
        #expect(viewModel.state.content == NoteContent(blocks: blocks))
        #expect(viewModel.state.selection == 3..<8)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given a selection when bold is applied then undo removes the bold and keeps the selection (RF-21)")
    func formatOnSelectionIsRecorded() {
        let (viewModel, note) = makeContentFocusedViewModel([.text("Un café hoy")], selection: 3..<7)

        viewModel.send(.formatOptionTapped(.bold))
        let canUndoAfterFormat = viewModel.state.canUndo
        viewModel.send(.undoRequested)

        #expect(canUndoAfterFormat)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.selection == 3..<7)
        #expect(viewModel.state.typingStyles == [])
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given no selection when a format is toggled then nothing is recorded (RF-24)")
    func formatWithoutSelectionIsNotRecorded() {
        let (viewModel, _) = makeContentFocusedViewModel([.text("Hola")], selection: 4..<4)

        viewModel.send(.formatOptionTapped(.bold))
        viewModel.send(.formatOptionTapped(.underline))

        #expect(viewModel.state.typingStyles == [.bold, .underline])
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given bold on without selection when typing then it is a normal typing step and undo removes it (CL-12)")
    func typingWithBoldToggledIsOneTypingStep() {
        let (viewModel, note) = makeContentFocusedViewModel([.text("Hola")], selection: 4..<4)
        viewModel.send(.formatOptionTapped(.bold))

        typeInContent("abc", viewModel)
        let typed = viewModel.state.content
        viewModel.send(.undoRequested)

        #expect(typed == .lines((.styled(("Hola", []), ("abc", .bold)), .text)))
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.selection == 4..<4)
        #expect(viewModel.state.typingStyles == [])
        #expect(viewModel.state.canUndo == false)
    }

    @Test(
        "given the cursor in a text line when the checklist button is tapped then undo turns it back into text (RF-22)"
    )
    func checklistButtonIsRecorded() {
        let (viewModel, note) = makeContentFocusedViewModel([.text("uno\ndos")], selection: 5..<5)

        viewModel.send(.checklistButtonTapped)
        let converted = viewModel.state.content
        viewModel.send(.undoRequested)

        #expect(converted == .lines(("uno", .text), ("dos", .pending)))
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.selection == 5..<5)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given a pending task when its checkbox is tapped then undo makes it pending again (RF-23)")
    func checkboxIsRecorded() {
        let (viewModel, note) = makeContentFocusedViewModel(
            [.task(NoteTask(text: "Leche")), .text("Fin")], selection: 8..<8)

        viewModel.send(.taskCheckboxTapped(line: 0))
        let toggled = viewModel.state.content
        viewModel.send(.undoRequested)

        #expect(toggled == .lines(("Leche", .done), ("Fin", .text)))
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given the cursor in the title when a checkbox is undone then the cursor goes to the end of its line (CL-7)")
    func checkboxUndoPutsCursorAtTaskLine() {
        let note = Note.fixture(
            title: "Compras", blocks: [.text("Hoy"), .task(NoteTask(text: "Leche")), .text("Fin")])
        let viewModel = makeViewModel(.note(note))
        focusTitle(viewModel, at: 3..<3)

        viewModel.send(.taskCheckboxTapped(line: 1))
        let focusAfterTap = viewModel.state.focusedField
        viewModel.send(.undoRequested)

        #expect(focusAfterTap == .title)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.focusedField == .content)
        #expect(viewModel.state.selection == 9..<9)
        #expect(viewModel.state.titleSelection == nil)
        #expect(viewModel.state.cursorRequest?.cursor == .content(9..<9))
    }

    @Test("given color, category and pin changed when undo is requested then nothing was recorded (RF-25, RF-45)")
    func colorCategoryAndPinAreNotRecorded() {
        let viewModel = makeViewModel(.note(.fixture(color: .mint, category: nil, isPinned: false)))

        apply(.pink, in: viewModel)
        viewModel.send(.categoryTapped(.work))
        viewModel.send(.pinTapped)
        viewModel.send(.undoRequested)

        #expect(viewModel.state.canUndo == false)
        #expect(viewModel.state.color == .pink)
        #expect(viewModel.state.category == .work)
        #expect(viewModel.state.isPinned)
    }

    @Test("given typing and then a new color when undo is requested then the text is undone and the color stays (CL-8)")
    func undoAfterColorChangeKeepsColor() {
        let (viewModel, note) = makeContentFocusedViewModel([.text("Leche")], selection: 5..<5)
        typeInContent("s", viewModel)
        apply(.pink, in: viewModel)
        viewModel.send(.pinTapped)

        viewModel.send(.undoRequested)

        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.color == .pink)
        #expect(viewModel.state.isPinned)
        #expect(viewModel.state.canUndo == false)
    }

    // MARK: - Agrupación (RF-26 a RF-34)

    @Test("given \"Hola mundo\" typed in one go when undoing twice then it goes to \"Hola \" and then empty (CL-1)")
    func holaMundoIsTwoSteps() {
        let viewModel = makeViewModel()
        focusContent(viewModel, at: 0..<0)
        typeInContent("Hola mundo", viewModel)

        viewModel.send(.undoRequested)
        let afterFirstUndo = viewModel.state.content.text.plainText
        viewModel.send(.undoRequested)

        #expect(afterFirstUndo == "Hola ")
        #expect(viewModel.state.content.text.plainText == "")
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given typing in the content when the cursor moves and typing goes on then each part is its own step (RF-32)")
    func movingContentCursorClosesStep() {
        let (viewModel, _) = makeContentFocusedViewModel([.text("")], selection: 0..<0)
        typeInContent("Hola", viewModel)

        viewModel.send(.selectionChanged(0..<0))
        typeInContent("X", viewModel)
        viewModel.send(.undoRequested)

        #expect(viewModel.state.content.text.plainText == "Hola")
        #expect(viewModel.state.selection == 0..<0)
        #expect(viewModel.state.canUndo)
    }

    @Test("given typing in the title when the cursor moves and typing goes on then each part is its own step (RF-32)")
    func movingTitleCursorClosesStep() {
        let viewModel = makeViewModel()
        focusTitle(viewModel, at: 0..<0)
        typeInTitle("Hola", viewModel)

        viewModel.send(.titleSelectionChanged(0..<0))
        typeInTitle("X", viewModel)
        viewModel.send(.undoRequested)

        #expect(viewModel.state.title == "Hola")
        #expect(viewModel.state.titleSelection == 0..<0)
        #expect(viewModel.state.canUndo)
    }

    @Test("given typing when the field loses and gets the cursor back then typing goes on in a new step (RF-32)")
    func changingFieldClosesStep() {
        let (viewModel, _) = makeContentFocusedViewModel([.text("")], selection: 0..<0)
        typeInContent("ab", viewModel)

        viewModel.send(.fieldUnfocused(.content))
        viewModel.send(.fieldFocused(.content))
        viewModel.send(.contentChanged(plainText: "abc", selection: 3..<3))
        viewModel.send(.undoRequested)

        #expect(viewModel.state.content.text.plainText == "ab")
        #expect(viewModel.state.canUndo)
    }

    @Test("given a word typed with a one-second pause in it when undoing then each part is its own step (RF-30, CL-2)")
    func pauseOfOneSecondClosesStep() async {
        let viewModel = makeViewModel()
        focusContent(viewModel, at: 0..<0)
        typeInContent("Super", viewModel)
        await letTypingSettle(viewModel)

        typeInContent("mercado", viewModel)
        viewModel.send(.undoRequested)

        #expect(viewModel.state.content.text.plainText == "Super")
        #expect(viewModel.state.canUndo)
    }

    @Test("given a word typed with a pause under one second when undoing then the whole word is undone (RF-26, RF-30)")
    func pauseShorterThanOneSecondKeepsStep() async {
        let viewModel = makeViewModel()
        focusContent(viewModel, at: 0..<0)
        typeInContent("Super", viewModel)
        await waitUntil { clock.sleeperCount == 2 }
        clock.advance(by: .milliseconds(999))
        await yieldMany()

        typeInContent("mercado", viewModel)
        viewModel.send(.undoRequested)

        #expect(viewModel.state.content.text.plainText == "")
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given title and then content typed when undoing twice then content goes first and title second (CL-9)")
    func titleThenContentUndoneInOrder() {
        let viewModel = makeViewModel()
        focusTitle(viewModel, at: 0..<0)
        typeInTitle("Compras", viewModel)
        focusContent(viewModel, at: 0..<0)
        typeInContent("Leche", viewModel)

        viewModel.send(.undoRequested)
        let afterFirst = viewModel.state
        viewModel.send(.undoRequested)

        #expect(afterFirst.title == "Compras")
        #expect(afterFirst.content.text.plainText == "")
        #expect(afterFirst.focusedField == .content)
        #expect(viewModel.state.title == "")
        #expect(viewModel.state.focusedField == .title)
        #expect(viewModel.state.titleSelection == 0..<0)
        #expect(viewModel.state.selection == nil)
        #expect(viewModel.state.canUndo == false)
    }

    // MARK: - Restaurar (RF-35 a RF-42)

    @Test("given Enter in a task with text when undone then the line break and the new task disappear (CL-4)")
    func undoEnterInTask() {
        let (viewModel, note) = makeContentFocusedViewModel([.task(NoteTask(text: "Leche"))], selection: 5..<5)

        typeInContent("\n", viewModel)
        let afterEnter = viewModel.state.content
        viewModel.send(.undoRequested)

        #expect(afterEnter == .lines(("Leche", .pending), ("", .pending), ("", .text)))
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks + [.text("")]))
        #expect(viewModel.state.selection == 5..<5)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given Enter in an empty task when undone then the line is a task again (CL-5)")
    func undoEnterInEmptyTask() {
        let blocks: [NoteBlock] = [.task(NoteTask(text: "Leche")), .task(NoteTask(text: "")), .text("Fin")]
        let (viewModel, _) = makeContentFocusedViewModel(blocks, selection: 6..<6)

        typeInContent("\n", viewModel)
        let afterEnter = viewModel.state.content
        viewModel.send(.undoRequested)

        #expect(afterEnter == .lines(("Leche", .pending), ("", .text), ("Fin", .text)))
        #expect(viewModel.state.content == NoteContent(blocks: blocks))
        #expect(viewModel.state.selection == 6..<6)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given backspace at the start of a completed task when undone then it is a completed task again (CL-6)")
    func undoDeleteBackwardAtTaskStart() {
        let pan = NoteText.styled(("Pan", .bold))
        let (viewModel, note) = makeContentFocusedViewModel(
            [.text("Leche"), .task(NoteTask(text: pan, isDone: true))], selection: 6..<6)

        viewModel.send(.deleteBackwardAtLineStart(line: 1))
        let afterDelete = viewModel.state.content
        viewModel.send(.undoRequested)

        #expect(afterDelete == .lines(("Leche", .text), (pan, .text), ("", .text)))
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks + [.text("")]))
        #expect(viewModel.state.selection == 6..<6)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given a formatted selection deleted when undone then text, format and selection come back (CL-14)")
    func undoSelectionDeleted() {
        let text = NoteText.styled(("Hola ", []), ("mundo", .bold))
        let (viewModel, note) = makeContentFocusedViewModel([.text(text)], selection: 5..<10)

        viewModel.send(.contentChanged(plainText: "Hola ", selection: 5..<5))
        viewModel.send(.undoRequested)

        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.focusedField == .content)
        #expect(viewModel.state.selection == 5..<10)
        #expect(viewModel.state.typingStyles == .bold)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given bold turned off after bold text when typing is undone then active formats follow the cursor (RF-42)")
    func undoRecomputesTypingStyles() {
        let (viewModel, _) = makeContentFocusedViewModel([.text(.styled(("Hola", .bold)))], selection: 4..<4)
        viewModel.send(.formatOptionTapped(.bold))
        typeInContent("x", viewModel)
        let stylesBeforeUndo = viewModel.state.typingStyles

        viewModel.send(.undoRequested)

        #expect(stylesBeforeUndo == [])
        #expect(viewModel.state.content == .lines((.styled(("Hola", .bold)), .text)))
        #expect(viewModel.state.typingStyles == .bold)
    }

    @Test("given the cursor in the title when content typing is undone then the cursor moves to the content (RF-40)")
    func undoMovesCursorToChangedField() {
        let viewModel = makeViewModel()
        focusContent(viewModel, at: 0..<0)
        typeInContent("Leche", viewModel)
        focusTitle(viewModel, at: 0..<0)

        viewModel.send(.undoRequested)

        #expect(viewModel.state.focusedField == .content)
        #expect(viewModel.state.selection == 0..<0)
        #expect(viewModel.state.titleSelection == nil)
        #expect(viewModel.state.cursorRequest?.cursor == .content(0..<0))
    }

    @Test("given undo, redo and undo again when each happens then each makes a new cursor request (D-10)")
    func eachRestoreMakesNewCursorRequest() throws {
        let (viewModel, _) = makeContentFocusedViewModel([.text("")], selection: 0..<0)
        typeInContent("ab", viewModel)

        viewModel.send(.undoRequested)
        let first = try #require(viewModel.state.cursorRequest)
        viewModel.send(.redoRequested)
        let second = try #require(viewModel.state.cursorRequest)
        viewModel.send(.undoRequested)
        let third = try #require(viewModel.state.cursorRequest)

        #expect(first.cursor == .content(0..<0))
        #expect(second.cursor == .content(2..<2))
        #expect(third.cursor == first.cursor)
        #expect(Set([first.id, second.id, third.id]).count == 3)
    }

    // MARK: - Emojis que comparten una mitad UTF-16 (😀 D83D DE00, 😁 D83D DE01, 😂 D83D DE02)

    /// Una línea con formato y una tarea completada, las dos con 😀 (offsets 5..<7 y 14..<16).
    private let emojiBlocks: [NoteBlock] = [
        .text(.styled(("Hola ", []), ("😀", .bold), (" mundo", .underline))),
        .task(NoteTask(text: "😀Leche", isDone: true)),
        .text("Fin"),
    ]

    @Test("given a bold emoji when replaced by a similar one then the new one is bold and the rest does not change")
    func replacingSimilarEmojiKeepsFormat() {
        let (viewModel, _) = makeContentFocusedViewModel(emojiBlocks, selection: 5..<7)

        typeInContent("😁", viewModel)

        #expect(
            viewModel.state.content
                == .lines(
                    (.styled(("Hola ", []), ("😁", .bold), (" mundo", .underline)), .text),
                    ("😀Leche", .done), ("Fin", .text)))
        #expect(viewModel.state.selection == 7..<7)
    }

    @Test("given an emoji in a completed task when replaced by a similar one then the task stays completed")
    func replacingSimilarEmojiKeepsTask() {
        let (viewModel, _) = makeContentFocusedViewModel(emojiBlocks, selection: 14..<16)

        typeInContent("😁", viewModel)

        #expect(
            viewModel.state.content
                == .lines(
                    (.styled(("Hola ", []), ("😀", .bold), (" mundo", .underline)), .text),
                    ("😁Leche", .done), ("Fin", .text)))
        #expect(viewModel.state.selection == 16..<16)
    }

    @Test("given an emoji replaced twice by similar ones when undoing and redoing then each version comes back")
    func undoAndRedoSimilarEmojis() {
        let (viewModel, note) = makeContentFocusedViewModel(emojiBlocks, selection: 14..<16)
        typeInContent("😁", viewModel)
        viewModel.send(.selectionChanged(14..<16))
        typeInContent("😂", viewModel)
        var versions: [NoteContent] = [viewModel.state.content]

        for intent in [NoteEditorIntent.undoRequested, .undoRequested, .redoRequested, .redoRequested] {
            viewModel.send(intent)
            versions.append(viewModel.state.content)
        }

        let original = NoteContent(blocks: note.blocks)
        let expected = ["😂Leche", "😁Leche", "😀Leche", "😁Leche", "😂Leche"]
        #expect(versions.map { $0.lines[1].plainText } == expected)
        #expect(versions.map(\.lineKinds) == expected.map { _ in original.lineKinds })
        #expect(versions.map { $0.lines[0] } == expected.map { _ in original.lines[0] })
        #expect(viewModel.state.canRedo == false)
    }

    // MARK: - Rehacer (RF-11 a RF-16, CL-19, CL-20)

    @Test("given two steps undone when redoing twice then note and cursor come back step by step (RF-14, RF-41, CL-20)")
    func redoAfterUndo() {
        let viewModel = makeViewModel()
        focusContent(viewModel, at: 0..<0)
        typeInContent("Hola mundo", viewModel)
        viewModel.send(.undoRequested)
        viewModel.send(.undoRequested)

        viewModel.send(.redoRequested)
        let afterFirstRedo = viewModel.state
        viewModel.send(.redoRequested)

        #expect(afterFirstRedo.content.text.plainText == "Hola ")
        #expect(afterFirstRedo.selection == 5..<5)
        #expect(viewModel.state.content.text.plainText == "Hola mundo")
        #expect(viewModel.state.selection == 10..<10)
        #expect(viewModel.state.cursorRequest?.cursor == .content(10..<10))
        #expect(viewModel.state.canRedo == false)
        #expect(viewModel.state.canUndo)
    }

    @Test("given a step undone and redone when undone again then it is undone like the first time (RF-13)")
    func redoneStepCanBeUndoneAgain() {
        let viewModel = makeViewModel()
        focusTitle(viewModel, at: 0..<0)
        typeInTitle("Compras", viewModel)
        viewModel.send(.undoRequested)
        viewModel.send(.redoRequested)

        viewModel.send(.undoRequested)

        #expect(viewModel.state.title == "")
        #expect(viewModel.state.canRedo)
    }

    @Test("given two steps undone and one redone when typing then nothing is left to redo (RF-15, CL-19)")
    func newChangeEmptiesRedo() {
        let viewModel = makeViewModel()
        focusContent(viewModel, at: 0..<0)
        typeInContent("Hola mundo", viewModel)
        viewModel.send(.undoRequested)
        viewModel.send(.undoRequested)
        viewModel.send(.redoRequested)

        typeInContent("x", viewModel)
        let afterTyping = viewModel.state
        viewModel.send(.redoRequested)

        #expect(afterTyping.canRedo == false)
        #expect(afterTyping.content.text.plainText == "Hola x")
        #expect(viewModel.state == afterTyping)
    }

    // MARK: - Guardado (RF-50 a RF-52)

    @Test(
        "given two steps when one is undone then the autosave waits one second and saves with a new date (RF-50, RF-51)"
    )
    func undoIsAutosaved() async throws {
        let (viewModel, note) = makeContentFocusedViewModel([.text("")], selection: 0..<0)
        typeInContent("Hola mundo", viewModel)

        viewModel.send(.undoRequested)
        #expect(viewModel.state.saveStatus == .idle)
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: .milliseconds(999))
        await yieldMany()
        #expect(repository.saveCallCount == 0)
        clock.advance(by: .milliseconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }

        let saved = try #require(repository.notes.first)
        #expect(saved.id == note.id)
        #expect(saved.blocks == [.text("Hola ")])
        #expect(saved.updatedAt == savedAt)
        #expect(viewModel.state.headerDate == savedAt)
    }

    @Test(
        "given an edited and saved note when undone to how it opened then it is saved with its old date (RF-52, CL-11)"
    )
    func undoToOpeningStateRestoresDate() async throws {
        let (viewModel, note) = makeContentFocusedViewModel([.text("Leche")], selection: 5..<5)
        typeInContent("s", viewModel)
        await letTypingSettle(viewModel)
        let savedEdit = try #require(repository.notes.first)

        viewModel.send(.undoRequested)
        await letRestoreSave(viewModel, saveNumber: 2)

        let saved = try #require(repository.notes.first)
        #expect(savedEdit.updatedAt == savedAt)
        #expect(saved == note)
        #expect(viewModel.state.headerDate == note.updatedAt)
        #expect(viewModel.state.saveStatus == .saved)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given an edited and recolored note when undone to the opening text then the date is the new one (CL-15)")
    func undoToOpeningTextAfterColorKeepsNewDate() async throws {
        let (viewModel, note) = makeContentFocusedViewModel([.text("Leche")], selection: 5..<5)
        typeInContent("s", viewModel)
        apply(.pink, in: viewModel)
        await letTypingSettle(viewModel)

        viewModel.send(.undoRequested)
        await letRestoreSave(viewModel, saveNumber: 2)

        let saved = try #require(repository.notes.first)
        #expect(saved.blocks == note.blocks)
        #expect(saved.color == .pink)
        #expect(saved.updatedAt == savedAt)
        #expect(viewModel.state.headerDate == savedAt)
    }

    @Test("given a new note typed and saved when everything is undone then it is empty and deleted (CL-10)")
    func undoEverythingInNewNoteDeletesIt() async throws {
        let viewModel = makeViewModel()
        focusContent(viewModel, at: 0..<0)
        typeInContent("Leche", viewModel)
        await letTypingSettle(viewModel)
        let created = try #require(repository.notes.first)

        viewModel.send(.undoRequested)
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: .seconds(1))
        await waitUntil { repository.deletedIDs == [created.id] }

        #expect(viewModel.state.isContentEmpty)
        #expect(viewModel.state.canUndo == false)
        #expect(repository.notes.isEmpty)
    }

    // MARK: - Salir o eliminar (spec 002, spec 003)

    @Test("given back in progress when undo is requested then it is ignored")
    func undoIgnoredWhileLeaving() async {
        let (viewModel, _) = makeContentFocusedViewModel([.text("Leche")], selection: 5..<5)
        var effects = viewModel.effects().makeAsyncIterator()
        repository.holdSaves()
        typeInContent("s", viewModel)
        viewModel.send(.backTapped)
        await waitUntil { repository.heldSaveCount == 1 }

        viewModel.send(.undoRequested)
        let afterUndo = viewModel.state
        repository.releaseSaves()

        #expect(await effects.next() == .close)
        #expect(afterUndo.content.text.plainText == "Leches")
        #expect(afterUndo.canUndo)
        #expect(repository.notes.first?.blocks == [.text("Leches")])
    }

    @Test("given delete in progress when undo or redo is requested then they are ignored")
    func undoAndRedoIgnoredWhileDeleting() async {
        let (viewModel, note) = makeContentFocusedViewModel([.text("Leche")], selection: 5..<5)
        var effects = viewModel.effects().makeAsyncIterator()
        repository.holdSaves()
        typeInContent("s", viewModel)
        await waitUntil { clock.sleeperCount == 2 }
        clock.advance(by: .seconds(1))
        await waitUntil { repository.heldSaveCount == 1 }
        let beforeDelete = viewModel.state

        viewModel.send(.deleteTapped)
        viewModel.send(.undoRequested)
        viewModel.send(.redoRequested)
        let afterRequests = viewModel.state
        repository.releaseSaves()

        #expect(afterRequests == beforeDelete)
        #expect(afterRequests.canUndo)
        #expect(
            await effects.next()
                == .deleted(.fixture(id: note.id, title: "Compras", blocks: [.text("Leches")], updatedAt: savedAt)))
    }

    // MARK: - Efectos

    @Test("given a step undone when resubscribing to effects then the new stream receives close")
    func effectsSurviveResubscriptionAfterUndo() async {
        let viewModel = makeViewModel()
        let first = viewModel.effects()
        let consumer = Task { for await _ in first {} }
        focusContent(viewModel, at: 0..<0)
        typeInContent("Leche", viewModel)
        viewModel.send(.undoRequested)
        consumer.cancel()
        await consumer.value
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }
}
