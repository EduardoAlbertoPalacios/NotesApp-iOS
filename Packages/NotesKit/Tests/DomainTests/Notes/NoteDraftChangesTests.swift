import Foundation
import Testing

@testable import Domain

/// `NoteDraft.hasChanges(from:)` (spec 016, RF-13, RF-15, CL-2 a CL-6; plan 016, D-6).
struct NoteDraftChangesTests {
    private static let image = NoteImage.fixture()

    private static let saved = Note.fixture(
        title: "Compras",
        blocks: [.text("Para el sábado"), .task(NoteTask(text: "Leche")), .image(image), .text("Fin")],
        color: .yellow,
        category: .work,
        isPinned: false
    )

    /// Un cambio en el editor de uno de los campos de RF-13.
    enum Change: CaseIterable {
        case title, text, format, taskText, taskDone, taskAdded, imageAdded, imageRemoved
        case color, category, noCategory, pinned

        func apply(to draft: inout NoteDraft) {
            switch self {
            case .title: draft.title = "Súper"
            case .text: draft.blocks[0] = .text("Para el domingo")
            case .format: draft.blocks[0] = .text(.styled(("Para", .bold), (" el sábado", [])))
            case .taskText: draft.blocks[1] = .task(NoteTask(text: "Pan"))
            case .taskDone: draft.blocks[1] = .task(NoteTask(text: "Leche", isDone: true))
            case .taskAdded: draft.blocks.insert(.task(NoteTask(text: "Pan")), at: 2)
            case .imageAdded: draft.blocks.insert(.image(.fixture()), at: 3)
            case .imageRemoved: draft.blocks.remove(at: 2)
            case .color: draft.color = .sand
            case .category: draft.category = .personal
            case .noCategory: draft.category = nil
            case .pinned: draft.isPinned = true
            }
        }
    }

    // MARK: - Nota ya guardada

    @Test("given a saved note when opening it then has no changes")
    func openedNoteHasNoChanges() {
        #expect(NoteDraft(editing: Self.saved).hasChanges(from: Self.saved) == false)
    }

    @Test("given a saved note when changing one field then has changes (RF-13)", arguments: Change.allCases)
    func changedFieldHasChanges(change: Change) {
        var draft = NoteDraft(editing: Self.saved)

        change.apply(to: &draft)

        #expect(draft.hasChanges(from: Self.saved))
    }

    @Test(
        "given one field changed when setting its original value again then has no changes (CL-2, CL-3)",
        arguments: Change.allCases
    )
    func restoredFieldHasNoChanges(change: Change) {
        var draft = NoteDraft(editing: Self.saved)
        change.apply(to: &draft)

        draft.title = Self.saved.title
        draft.blocks = Self.saved.blocks
        draft.color = Self.saved.color
        draft.category = Self.saved.category
        draft.isPinned = Self.saved.isPinned

        #expect(draft.hasChanges(from: Self.saved) == false)
    }

    @Test("given a saved note when emptying it then has changes (CL-6)", arguments: [true, false])
    func emptiedNoteHasChanges(isNew: Bool) {
        let draft = NoteDraft(
            id: Self.saved.id, isNew: isNew, color: Self.saved.color, category: Self.saved.category)

        #expect(draft.hasChanges(from: Self.saved))
    }

    // MARK: - Diferencias que no cuentan

    @Test("given a saved note when adding spaces at the end of the title then has no changes")
    func trailingTitleSpacesAreIgnored() {
        var draft = NoteDraft(editing: Self.saved)

        draft.title += "  "

        #expect(draft.hasChanges(from: Self.saved) == false)
    }

    @Test(
        "given a saved note when the editor adds its empty last line then has no changes",
        arguments: [
            [NoteBlock.text("Lista"), .task(NoteTask(text: "Leche"))],
            [.text("Foto"), .image(image)],
        ]
    )
    func editorTrailingLineIsIgnored(blocks: [NoteBlock]) {
        let saved = Note.fixture(blocks: blocks)
        var draft = NoteDraft(editing: saved)

        draft.blocks = NoteContent(blocks: blocks + [.text("")]).blocks

        #expect(draft.blocks.count == blocks.count + 1)
        #expect(draft.hasChanges(from: saved) == false)
    }

    @Test("given a note saved with consecutive text blocks when the editor joins them then has no changes")
    func joinedTextBlocksHaveNoChanges() {
        let saved = Note.fixture(blocks: [.text("Uno"), .text("Dos"), .task(NoteTask(text: "Leche"))])
        var draft = NoteDraft(editing: saved)

        draft.blocks = NoteContent(blocks: saved.blocks).blocks

        #expect(draft.blocks != saved.blocks)
        #expect(draft.hasChanges(from: saved) == false)
    }

    @Test("given a note saved with consecutive text blocks when changing the second one then has changes")
    func changeInJoinedTextBlocksHasChanges() {
        let saved = Note.fixture(blocks: [.text("Uno"), .text("Dos")])
        var draft = NoteDraft(editing: saved)

        draft.blocks = [.text("Uno\nTres")]

        #expect(draft.hasChanges(from: saved))
    }

    // MARK: - Nota nunca guardada

    @Test(
        "given a note never saved when it is empty then has no changes (CL-4)",
        arguments: [
            NoteDraft(isNew: true, color: .aqua),
            NoteDraft(isNew: true, title: "  ", blocks: [.text(" \n ")], color: .aqua),
            NoteDraft(isNew: true, blocks: [.task(NoteTask(text: ""))], color: .aqua),
            NoteDraft(isNew: true, color: .sand),
            NoteDraft(isNew: true, color: .aqua, category: .work),
            NoteDraft(isNew: true, color: .aqua, isPinned: true),
        ]
    )
    func emptyUnsavedNoteHasNoChanges(draft: NoteDraft) {
        #expect(draft.hasChanges(from: nil) == false)
    }

    @Test(
        "given a note never saved when it has a title or any content then has changes (CL-5)",
        arguments: [
            NoteDraft(isNew: true, title: "Compras", color: .aqua),
            NoteDraft(isNew: true, blocks: [.text("Leche")], color: .aqua),
            NoteDraft(isNew: true, blocks: [.task(NoteTask(text: "Leche"))], color: .aqua),
            NoteDraft(isNew: true, blocks: [.image(image)], color: .aqua),
        ]
    )
    func unsavedNoteWithContentHasChanges(draft: NoteDraft) {
        #expect(draft.hasChanges(from: nil))
    }
}
