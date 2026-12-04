import Domain
import Testing
@testable import Presentation

struct NoteCardAccessibilityTests {
    @Test("given pinned note with tasks when building label then reads title, Fijada, each task status and date")
    func pinnedNoteWithTasks() {
        let note = Note.fixture(
            title: "La compra",
            blocks: [
                .task(NoteTask(text: "Tomates")),
                .task(NoteTask(text: "Pan integral", isDone: true)),
            ],
            isPinned: true
        )

        let label = NoteCardAccessibility.label(for: note, dateText: "Hoy, 9:38")

        #expect(label == "La compra. Fijada. Tomates, pendiente. Pan integral, completada. Hoy, 9:38")
    }

    @Test("given unpinned text note when building label then reads title, text and date without Fijada")
    func unpinnedTextNote() {
        let note = Note.fixture(title: "Ideas sueltas", blocks: [.text("Un café y una libreta.")], isPinned: false)

        let label = NoteCardAccessibility.label(for: note, dateText: "Ayer")

        #expect(label == "Ideas sueltas. Un café y una libreta.. Ayer")
        #expect(!label.contains("Fijada"))
    }

    @Test("given note without title when building label then starts with Sin título")
    func untitledNoteLabelStartsWithPlaceholder() {
        let note = Note.fixture(title: "", blocks: [.text("Algo")], isPinned: false)

        let label = NoteCardAccessibility.label(for: note, dateText: "Ayer")

        #expect(label.hasPrefix("Sin título. "))
        #expect(label == "Sin título. Algo. Ayer")
    }

    @Test(
        "given note with formatted tasks when building label then reads their plain text and status without format words (RF-46)"
    )
    func formattedTasksReadAsPlainText() {
        let note = Note.fixture(
            title: "La compra",
            blocks: [
                .task(NoteTask(text: .styled(("Leche", [.bold, .underline]), (" de avena", [])))),
                .task(NoteTask(text: .styled(("Pan", .strikethrough), (" integral", .bold)), isDone: true)),
            ],
            isPinned: false
        )

        let label = NoteCardAccessibility.label(for: note, dateText: "Ayer")

        #expect(label == "La compra. Leche de avena, pendiente. Pan integral, completada. Ayer")
        #expect(!label.localizedCaseInsensitiveContains("negrita"))
        #expect(!label.localizedCaseInsensitiveContains("subrayado"))
        #expect(!label.localizedCaseInsensitiveContains("tachado"))
    }
}

struct NoteDisplayTitleTests {
    @Test("given empty title when reading display title then returns Sin título")
    func emptyTitleShowsPlaceholder() {
        #expect(Note.fixture(title: "").displayTitle == "Sin título")
    }

    @Test("given title when reading display title then returns the title unchanged")
    func titleIsReturned() {
        #expect(Note.fixture(title: "La compra").displayTitle == "La compra")
    }
}
