import Domain
import Foundation
import Testing

@testable import Presentation

struct NoteEditorStateTests {
    private let task = NoteBlock.task(NoteTask(text: "Leche"))

    @Test("given new note destination when building initial state then editor is empty and idle")
    func initialNewNote() {
        let now = Date.fixture

        let state = NoteEditorState.initial(for: .newNote, now: now, defaultColor: .mint)

        #expect(
            state
                == NoteEditorState(
                    title: "",
                    blocks: [.text("")],
                    category: nil,
                    color: .mint,
                    isPinned: false,
                    headerDate: now,
                    saveStatus: .idle
                )
        )
        #expect(state.isDiscardDialogPresented == false)
        #expect(state.colorSheet == nil)
    }

    @Test("given existing note when building initial state then shows its data, own color, update date and saved status")
    func initialExistingNote() {
        let updatedAt = Date.fixture.addingTimeInterval(-86_400)
        let note = Note.fixture(
            title: "Compras",
            blocks: [.text("Lista")],
            color: .lavender,
            category: .personal,
            isPinned: true,
            updatedAt: updatedAt
        )

        let state = NoteEditorState.initial(for: .note(note), now: .fixture, defaultColor: .mint)

        #expect(
            state
                == NoteEditorState(
                    title: "Compras",
                    blocks: [.text("Lista")],
                    category: .personal,
                    color: .lavender,
                    isPinned: true,
                    headerDate: updatedAt,
                    saveStatus: .saved
                )
        )
    }

    @Test("given existing note ending with tasks when building initial state then appends empty text block")
    func initialExistingNoteEndingWithTasks() {
        let note = Note.fixture(blocks: [.text("Intro"), task])

        let state = NoteEditorState.initial(for: .note(note), now: .fixture, defaultColor: .mint)

        #expect(state.blocks == [.text("Intro"), task, .text("")])
    }

    @Test("given existing note ending with text when building initial state then keeps blocks as they are")
    func initialExistingNoteEndingWithText() {
        let note = Note.fixture(blocks: [task, .text("Fin")])

        let state = NoteEditorState.initial(for: .note(note), now: .fixture, defaultColor: .mint)

        #expect(state.blocks == [task, .text("Fin")])
    }

    @Test("given no blocks when adding trailing text block then returns a single empty text block")
    func trailingTextBlockOnEmpty() {
        #expect(NoteEditorState.withTrailingTextBlock([]) == [.text("")])
    }

    @Test(
        "given title when checking emptiness then only an empty string counts as empty",
        arguments: [
            ("", true),
            ("Compras", false),
        ])
    func isTitleEmpty(title: String, expected: Bool) {
        var state = NoteEditorState.initial(for: .newNote, now: .fixture, defaultColor: .aqua)

        state.title = title

        #expect(state.isTitleEmpty == expected)
    }

    @Test("given only empty text blocks when checking content then content is empty")
    func contentEmptyWithEmptyTextBlocks() {
        var state = NoteEditorState.initial(for: .newNote, now: .fixture, defaultColor: .aqua)

        state.blocks = [.text(""), .text("")]

        #expect(state.isContentEmpty)
    }

    @Test("given written text when checking content then content is not empty")
    func contentNotEmptyWithText() {
        var state = NoteEditorState.initial(for: .newNote, now: .fixture, defaultColor: .aqua)

        state.blocks = [.text("Hola")]

        #expect(state.isContentEmpty == false)
    }

    @Test("given a task and empty text when checking content then content is not empty")
    func contentNotEmptyWithTask() {
        var state = NoteEditorState.initial(for: .newNote, now: .fixture, defaultColor: .aqua)

        state.blocks = [task, .text("")]

        #expect(state.isContentEmpty == false)
    }

    // MARK: - Formato (spec 006)

    private func formatState(
        blocks: [NoteBlock] = [.text("Hola")],
        focusedField: NoteEditorField? = nil,
        selection: Range<Int>? = nil,
        typingStyles: NoteTextStyles = []
    ) -> NoteEditorState {
        var state = NoteEditorState.initial(for: .newNote, now: .fixture, defaultColor: .aqua)
        state.blocks = blocks
        state.focusedField = focusedField
        state.selection = selection
        state.typingStyles = typingStyles
        return state
    }

    @Test("given cursor in a content text block when checking the format button then it is enabled")
    func formatButtonEnabledInContent() {
        let state = formatState(blocks: [task, .text("Hola")], focusedField: .content(index: 1))

        #expect(state.isFormatButtonEnabled)
        #expect(state.focusedTextBlockIndex == 1)
    }

    @Test(
        "given cursor in the title, nowhere, on a task or out of range when checking the format button then it is disabled",
        arguments: [NoteEditorField.title, nil, .content(index: 0), .content(index: 5)])
    func formatButtonDisabledOutsideContent(field: NoteEditorField?) {
        let state = formatState(blocks: [task, .text("Hola")], focusedField: field)

        #expect(state.isFormatButtonEnabled == false)
        #expect(state.focusedTextBlockIndex == nil)
    }

    @Test("given a selection over runs with different formats when reading active menu styles then returns their intersection")
    func formatMenuActiveStylesWithSelection() {
        let text = NoteText.styled(("ab", [.bold, .underline]), ("cd", [.bold, .strikethrough]))
        let state = formatState(
            blocks: [.text(text)], focusedField: .content(index: 0), selection: 0..<4, typingStyles: .underline)

        #expect(state.formatMenuActiveStyles == .bold)
    }

    @Test("given only a cursor when reading active menu styles then returns the typing styles")
    func formatMenuActiveStylesWithCursor() {
        let text = NoteText.styled(("ab", [.bold, .underline]))
        let state = formatState(
            blocks: [.text(text)], focusedField: .content(index: 0), selection: 2..<2, typingStyles: .strikethrough)

        #expect(state.formatMenuActiveStyles == .strikethrough)
    }

    @Test("given no selection when reading active menu styles then returns the typing styles")
    func formatMenuActiveStylesWithoutSelection() {
        let state = formatState(focusedField: .content(index: 0), selection: nil, typingStyles: [.bold, .underline])

        #expect(state.formatMenuActiveStyles == [.bold, .underline])
    }
}
