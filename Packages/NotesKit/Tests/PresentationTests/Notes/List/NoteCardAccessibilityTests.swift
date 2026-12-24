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

    // MARK: - Vista "Lista" (spec 012, RF-48, RF-49)

    @Test("given a list card with more than four lines when building label then reads the whole content")
    func listLabelReadsClippedContent() {
        let note = Note.fixture(
            title: "Plan",
            blocks: [
                .text("Uno\nDos\nTres\nCuatro\nCinco"),
                .task(NoteTask(text: "Seis")),
                .image(.fixture()),
                .task(NoteTask(text: "Siete", isDone: true)),
            ]
        )

        let label = NoteCardAccessibility.label(for: note, dateText: "Ayer", includesCategory: true)

        #expect(label == "Plan. Uno\nDos\nTres\nCuatro\nCinco. Seis, pendiente. Imagen. Siete, completada. Ayer")
    }

    @Test(
        "given a pinned note with category when building list label then reads the category after Fijada",
        arguments: [(NoteCategory.work, "Trabajo"), (.personal, "Personal")])
    func listLabelReadsCategoryAfterPinned(category: NoteCategory, name: String) {
        let note = Note.fixture(title: "Plan", blocks: [.text("Algo")], category: category, isPinned: true)

        let label = NoteCardAccessibility.label(for: note, dateText: "Ayer", includesCategory: true)

        #expect(label == "Plan. Fijada. \(name). Algo. Ayer")
    }

    @Test("given an unpinned note with category when building list label then reads the category after the title")
    func listLabelReadsCategoryAfterTitle() {
        let note = Note.fixture(title: "Plan", blocks: [.text("Algo")], category: .work, isPinned: false)

        let label = NoteCardAccessibility.label(for: note, dateText: "Ayer", includesCategory: true)

        #expect(label == "Plan. Trabajo. Algo. Ayer")
    }

    @Test("given a note without category when building list label then reads the same as in the grid")
    func listLabelWithoutCategoryAddsNothing() {
        let note = Note.fixture(title: "Plan", blocks: [.text("Algo")], category: nil, isPinned: true)

        let label = NoteCardAccessibility.label(for: note, dateText: "Ayer", includesCategory: true)

        #expect(label == "Plan. Fijada. Algo. Ayer")
        #expect(label == NoteCardAccessibility.label(for: note, dateText: "Ayer"))
    }

    @Test("given a note with category when building the default grid label then does not read the category")
    func gridLabelOmitsCategory() {
        let note = Note.fixture(title: "Plan", blocks: [.text("Algo")], category: .work, isPinned: true)

        let label = NoteCardAccessibility.label(for: note, dateText: "Ayer")

        #expect(label == "Plan. Fijada. Algo. Ayer")
    }

    // MARK: - Papelera (spec 014, RF-24, RF-68)

    @Test("given a pinned note with category in the trash when building label then reads only title, content and days")
    func trashLabelReadsDaysLeft() {
        let note = Note.fixture(title: "Plan", blocks: [.text("Algo")], category: .work, isPinned: true)
        let item = TrashItem(trashed: .fixture(note), daysLeft: 5)

        let label = NoteCardAccessibility.label(for: item.displayNote, dateText: TrashStrings.daysLeft(item.daysLeft))

        #expect(label == "Plan. Algo. Se eliminará en 5 días")
    }

    @Test("given a note in the trash without deadline when building label then ends with the content")
    func trashLabelWithoutDaysLeft() {
        let note = Note.fixture(title: "Plan", blocks: [.text("Algo")], category: .work, isPinned: true)
        let item = TrashItem(trashed: .fixture(note), daysLeft: nil)

        let label = NoteCardAccessibility.label(for: item.displayNote, dateText: TrashStrings.daysLeft(item.daysLeft))

        #expect(label == "Plan. Algo")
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
