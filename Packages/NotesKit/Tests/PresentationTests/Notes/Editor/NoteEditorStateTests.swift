import Domain
import Foundation
import Testing

@testable import Presentation

struct NoteEditorStateTests {
    private let task = NoteBlock.task(NoteTask(text: "Leche"))

    @Test("given new note destination when building initial state then editor is empty and idle")
    func initialNewNote() {
        let now = Date.fixture

        let state = NoteEditorState.initial(for: .newNote(category: nil), now: now, defaultColor: .mint)

        #expect(
            state
                == NoteEditorState(
                    title: "",
                    content: NoteContent(blocks: [.text("")]),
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

    @Test(
        "given new note destination with an initial category when building initial state then uses that category and the editor is empty (spec 009, RF-26 to RF-28)",
        arguments: [NoteCategory.work, .personal, nil])
    func initialNewNoteWithCategory(category: NoteCategory?) {
        let now = Date.fixture

        let state = NoteEditorState.initial(for: .newNote(category: category), now: now, defaultColor: .mint)

        #expect(
            state
                == NoteEditorState(
                    title: "",
                    content: NoteContent(blocks: [.text("")]),
                    category: category,
                    color: .mint,
                    isPinned: false,
                    headerDate: now,
                    saveStatus: .idle
                )
        )
        #expect(state.isTitleEmpty)
        #expect(state.isContentEmpty)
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
                    content: NoteContent(blocks: [.text("Lista")]),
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

        #expect(state.content == .lines(("Intro", .text), ("Leche", .pending), ("", .text)))
    }

    @Test("given existing note ending with text when building initial state then keeps blocks as they are")
    func initialExistingNoteEndingWithText() {
        let note = Note.fixture(blocks: [task, .text("Fin")])

        let state = NoteEditorState.initial(for: .note(note), now: .fixture, defaultColor: .mint)

        #expect(state.content == .lines(("Leche", .pending), ("Fin", .text)))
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
        var state = NoteEditorState.initial(for: .newNote(category: nil), now: .fixture, defaultColor: .aqua)

        state.title = title

        #expect(state.isTitleEmpty == expected)
    }

    @Test("given a single empty text line when checking content then content is empty")
    func contentEmptyWithEmptyLine() {
        let state = NoteEditorState.initial(for: .newNote(category: nil), now: .fixture, defaultColor: .aqua)

        #expect(state.isContentEmpty)
    }

    @Test("given written text when checking content then content is not empty")
    func contentNotEmptyWithText() {
        var state = NoteEditorState.initial(for: .newNote(category: nil), now: .fixture, defaultColor: .aqua)

        state.content = NoteContent(blocks: [.text("Hola")])

        #expect(state.isContentEmpty == false)
    }

    @Test("given a task and empty text when checking content then content is not empty")
    func contentNotEmptyWithTask() {
        var state = NoteEditorState.initial(for: .newNote(category: nil), now: .fixture, defaultColor: .aqua)

        state.content = NoteContent(blocks: [task, .text("")])

        #expect(state.isContentEmpty == false)
    }

    @Test(
        "given only an empty task when checking content then content is not empty so the placeholder hides (spec 007)"
    )
    func contentNotEmptyWithEmptyTask() {
        var state = NoteEditorState.initial(for: .newNote(category: nil), now: .fixture, defaultColor: .aqua)

        state.content = .lines(("", .pending))

        #expect(state.isContentEmpty == false)
    }

    // MARK: - Formato (spec 006)

    private func formatState(
        content: NoteContent = NoteContent(blocks: [.text("Hola")]),
        focusedField: NoteEditorField? = nil,
        selection: Range<Int>? = nil,
        typingStyles: NoteTextStyles = []
    ) -> NoteEditorState {
        var state = NoteEditorState.initial(for: .newNote(category: nil), now: .fixture, defaultColor: .aqua)
        state.content = content
        state.focusedField = focusedField
        state.selection = selection
        state.typingStyles = typingStyles
        return state
    }

    @Test(
        "given cursor in the content, also on a task, when checking the buttons then format and checklist are enabled"
    )
    func buttonsEnabledInContent() {
        let state = formatState(content: .lines(("Leche", .done), ("Hola", .text)), focusedField: .content)

        #expect(state.isFormatButtonEnabled)
        #expect(state.isChecklistButtonEnabled)
    }

    @Test(
        "given cursor in the title or nowhere when checking the buttons then format and checklist are disabled (spec 007, RF-3, RF-4)",
        arguments: [NoteEditorField.title, nil])
    func buttonsDisabledOutsideContent(field: NoteEditorField?) {
        let state = formatState(content: .lines(("Leche", .done), ("Hola", .text)), focusedField: field)

        #expect(state.isFormatButtonEnabled == false)
        #expect(state.isChecklistButtonEnabled == false)
    }

    @Test("given a selection over runs with different formats when reading active menu styles then returns their intersection")
    func formatMenuActiveStylesWithSelection() {
        let text = NoteText.styled(("ab", [.bold, .underline]), ("cd", [.bold, .strikethrough]))
        let state = formatState(
            content: NoteContent(blocks: [.text(text)]), focusedField: .content, selection: 0..<4,
            typingStyles: .underline)

        #expect(state.formatMenuActiveStyles == .bold)
    }

    @Test("given a selection over two lines when reading active menu styles then uses the whole content text")
    func formatMenuActiveStylesAcrossLines() {
        let content = NoteContent.lines((.styled(("ab", .bold)), .done), (.styled(("cd", .bold)), .text))
        let state = formatState(content: content, focusedField: .content, selection: 0..<5)

        #expect(state.formatMenuActiveStyles == .bold)
    }

    @Test(
        "given a selection over a completed task without stored strikethrough when reading active menu styles then strikethrough is not active (spec 007, RF-32)"
    )
    func completedTaskDoesNotActivateStrikethrough() {
        let state = formatState(
            content: .lines(("Leche", .done), ("", .text)), focusedField: .content, selection: 0..<5)

        #expect(state.formatMenuActiveStyles == [])
    }

    @Test(
        "given a selection over a completed task with stored strikethrough when reading active menu styles then strikethrough is active (spec 007, RF-32)"
    )
    func completedTaskWithStoredStrikethrough() {
        let state = formatState(
            content: .lines((.styled(("Leche", .strikethrough)), .done), ("", .text)), focusedField: .content,
            selection: 0..<5)

        #expect(state.formatMenuActiveStyles == .strikethrough)
    }

    @Test("given only a cursor when reading active menu styles then returns the typing styles")
    func formatMenuActiveStylesWithCursor() {
        let text = NoteText.styled(("ab", [.bold, .underline]))
        let state = formatState(
            content: NoteContent(blocks: [.text(text)]), focusedField: .content, selection: 2..<2,
            typingStyles: .strikethrough)

        #expect(state.formatMenuActiveStyles == .strikethrough)
    }

    @Test("given no selection when reading active menu styles then returns the typing styles")
    func formatMenuActiveStylesWithoutSelection() {
        let state = formatState(focusedField: .content, selection: nil, typingStyles: [.bold, .underline])

        #expect(state.formatMenuActiveStyles == [.bold, .underline])
    }
}
