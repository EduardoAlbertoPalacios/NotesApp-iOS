import Common
import Foundation
import Testing

@testable import Domain

struct SaveNoteUseCaseTests {
    private let now = Date.fixture.addingTimeInterval(3_600)

    private func makeSut(repository: FakeNoteRepository = FakeNoteRepository()) -> SaveNoteUseCase {
        SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(now))
    }

    // MARK: - Vacía

    @Test(
        "given new empty draft never saved when saving then skips without touching the repository")
    func newEmptyUnsavedSkips() async throws {
        let repository = FakeNoteRepository()

        let result = try await makeSut(repository: repository)(
            NoteDraft(isNew: true, color: .aqua), lastSaved: nil)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test("given new note already saved when emptied then deletes it and returns deleted")
    func newSavedEmptiedDeletes() async throws {
        let saved = Note.fixture(title: "Compras")
        let repository = FakeNoteRepository(notes: [saved])
        let draft = NoteDraft(id: saved.id, isNew: true, color: saved.color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .deleted)
        #expect(repository.deletedIDs == [saved.id])
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given existing note when emptied then skips without saving or deleting")
    func existingEmptiedSkips() async throws {
        let saved = Note.fixture(title: "Compras")
        let repository = FakeNoteRepository(notes: [saved])
        let draft = NoteDraft(id: saved.id, isNew: false, color: saved.color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.deletedIDs.isEmpty)
    }

    @Test(
        "given title and text blocks with only spaces and newlines when saving new draft then counts as empty"
    )
    func whitespaceOnlyCountsAsEmpty() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(
            isNew: true, title: "  \n\t ", blocks: [.text(" "), .text("\n\n"), .text("")], color: .aqua)

        let result = try await makeSut(repository: repository)(draft, lastSaved: nil)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given saved new note emptied to whitespace when saving then deletes it")
    func whitespaceOnlyDeletesSavedNewNote() async throws {
        let saved = Note.fixture()
        let repository = FakeNoteRepository(notes: [saved])
        let draft = NoteDraft(id: saved.id, isNew: true, title: " \n ", blocks: [.text("  \n")], color: saved.color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .deleted)
        #expect(repository.deletedIDs == [saved.id])
    }

    // MARK: - Sin cambios

    @Test("given draft equal to last saved when saving then skips and keeps updatedAt")
    func unchangedSkips() async throws {
        let saved = Note.fixture(title: "Compras", category: .personal, isPinned: true)
        let repository = FakeNoteRepository(notes: [saved])

        let result = try await makeSut(repository: repository)(
            NoteDraft(editing: saved), lastSaved: saved)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given draft equal to last saved plus trailing empty text block when saving then skips")
    func unchangedWithTrailingEmptyBlockSkips() async throws {
        let saved = Note.fixture(title: "Compras", blocks: [.text("Leche")])
        let repository = FakeNoteRepository(notes: [saved])
        var draft = NoteDraft(editing: saved)
        draft.blocks.append(.text(""))

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given note saved with consecutive text blocks when saving it as the editor joins them then skips (spec 016)")
    func unchangedWithJoinedTextBlocksSkips() async throws {
        let saved = Note.fixture(title: "Compras", blocks: [.text("Leche"), .text("Pan")])
        let repository = FakeNoteRepository(notes: [saved])
        var draft = NoteDraft(editing: saved)
        draft.blocks = NoteContent(blocks: saved.blocks).blocks

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(draft.blocks == [.text("Leche\nPan")])
        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.nextSequenceCallCount == 0)
    }

    // MARK: - Cambios

    @Test(
        "given one field changed from last saved when saving then saves with updatedAt now",
        arguments: [
            "title", "content", "color", "category", "pinned",
        ]
    )
    func changedFieldSaves(field: String) async throws {
        let saved = Note.fixture(
            title: "Compras", blocks: [.text("Leche")], color: .yellow, category: .work,
            isPinned: false)
        let repository = FakeNoteRepository(notes: [saved])
        var draft = NoteDraft(editing: saved)
        switch field {
        case "title": draft.title = "Súper"
        case "content": draft.blocks = [.text("Pan")]
        case "color": draft.color = .sand
        case "category": draft.category = nil
        default: draft.isPinned = true
        }

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        let expected = Note(
            id: saved.id,
            title: draft.title,
            blocks: draft.blocks,
            color: draft.color,
            category: draft.category,
            isPinned: draft.isPinned,
            updatedAt: now,
            sequence: saved.sequence
        )
        #expect(result == .saved(expected))
        #expect(repository.savedBatches == [[expected]])
    }

    // MARK: - Primera vez y siguientes

    @Test(
        "given never saved draft when saving then uses the draft color and the next sequence",
        arguments: NoteColor.allCases
    )
    func firstSaveUsesDraftColorAndNextSequence(color: NoteColor) async throws {
        let repository = FakeNoteRepository(nextSequence: 7)
        let draft = NoteDraft(isNew: true, title: "Ideas", color: color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(result == .saved(note))
        #expect(note.id == draft.id)
        #expect(note.color == color)
        #expect(note.sequence == 7)
        #expect(note.updatedAt == now)
        #expect(repository.nextSequenceCallCount == 1)
    }

    @Test(
        "given new empty draft with a non default color when saving then skips without creating the note"
    )
    func newEmptyDraftWithColorSkips() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(isNew: true, title: " ", blocks: [.text("")], color: .sand)

        let result = try await makeSut(repository: repository)(draft, lastSaved: nil)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test(
        "given color changed and changed back to the saved one when saving then skips and keeps updatedAt"
    )
    func colorChangedBackSkips() async throws {
        let saved = Note.fixture(title: "Ideas", color: .lavender)
        let repository = FakeNoteRepository(notes: [saved])
        var draft = NoteDraft(editing: saved)
        draft.color = .peach
        draft.color = .lavender

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test(
        "given previously saved note when saving changes then keeps its color and sequence without asking for one"
    )
    func laterSaveKeepsColorAndSequence() async throws {
        let saved = Note.fixture(title: "Ideas", color: .lavender, sequence: 3)
        let repository = FakeNoteRepository(notes: [saved], nextSequence: 99)
        var draft = NoteDraft(id: saved.id, isNew: true, title: saved.title, blocks: saved.blocks, color: saved.color)
        draft.title = "Ideas nuevas"

        _ = try await makeSut(repository: repository)(draft, lastSaved: saved)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.color == .lavender)
        #expect(note.sequence == 3)
        #expect(repository.nextSequenceCallCount == 0)
    }

    // MARK: - Título y bloques

    @Test("given empty title with content when saving then saves an empty title")
    func emptyTitleWithContentSaves() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(isNew: true, title: "  ", blocks: [.text("Leche")], color: .aqua)

        _ = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.title == "")
        #expect(note.blocks == [.text("Leche")])
    }

    @Test("given title surrounded by spaces and newlines when saving then saves it trimmed")
    func titleIsTrimmed() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(isNew: true, title: " \n Compras \t\n", color: .aqua)

        _ = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.title == "Compras")
    }

    // Spec 007, plan D-12: solo se quitan los bloques de texto en blanco del final.
    @Test(
        "given blank text blocks among tasks when saving then drops only trailing blank text and keeps the rest in order"
    )
    func blankTextDroppedTasksKept() async throws {
        let repository = FakeNoteRepository()
        let pending = NoteTask(text: "Leche")
        let blankTask = NoteTask(text: "  ", isDone: true)
        let draft = NoteDraft(
            isNew: true,
            title: "Compras",
            blocks: [
                .text(" "), .task(pending), .text("Notas"), .text("\n"), .task(blankTask),
                .text(""),
            ],
            color: .aqua
        )

        _ = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.blocks == [.text(" "), .task(pending), .text("Notas"), .text("\n"), .task(blankTask)])
    }

    // MARK: - Formato de texto (spec 006)

    @Test("given new draft whose text blocks only have formats and blank text when saving then counts as empty")
    func formatOnlyDraftIsEmpty() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(
            isNew: true, title: " ",
            blocks: [.text(.styled(("", .bold))), .text(.styled((" \n", [.bold, .underline])))],
            color: .aqua)

        let result = try await makeSut(repository: repository)(draft, lastSaved: nil)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test("given only the format of a saved note changed when saving then saves it with updatedAt now")
    func formatOnlyChangeSaves() async throws {
        let saved = Note.fixture(title: "Acta", blocks: [.text("Reunión hoy")])
        let repository = FakeNoteRepository(notes: [saved])
        var draft = NoteDraft(editing: saved)
        draft.blocks = [.text(NoteFormatting.toggle(.bold, in: 0..<7, of: "Reunión hoy"))]

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(result == .saved(note))
        #expect(note.updatedAt == now)
        #expect(note.blocks == [.text(.styled(("Reunión", .bold), (" hoy", [])))])
    }

    @Test("given format applied and removed again with the same text when saving then skips and keeps updatedAt")
    func sameTextAndFormatSkips() async throws {
        let formatted = NoteText.styled(("Reunión", .underline), (" hoy", []))
        let saved = Note.fixture(title: "Acta", blocks: [.text(formatted)])
        let repository = FakeNoteRepository(notes: [saved])
        var draft = NoteDraft(editing: saved)
        let toggledTwice = NoteFormatting.toggle(
            .bold, in: 0..<11, of: NoteFormatting.toggle(.bold, in: 0..<11, of: formatted))
        draft.blocks = [.text(toggledTwice)]

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given saved note with the same text built from differently split runs when saving then skips")
    func sameLookingRunsSkip() async throws {
        let saved = Note.fixture(title: "Acta", blocks: [.text(.styled(("Reunión", .bold), (" hoy", [])))])
        let repository = FakeNoteRepository(notes: [saved])
        var draft = NoteDraft(editing: saved)
        draft.blocks = [.text(.styled(("Reu", .bold), ("", .underline), ("nión", .bold), (" ", []), ("hoy", [])))]

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given new draft with formatted text when saving then the saved note keeps the format")
    func savedNoteKeepsFormat() async throws {
        let repository = FakeNoteRepository()
        let text = NoteText.styled(("Leche", [.bold, .strikethrough]), ("\nPan", .underline))
        let task = NoteTask(text: "Huevos")
        let draft = NoteDraft(isNew: true, title: "Compras", blocks: [.text(text), .task(task)], color: .aqua)

        _ = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.blocks == [.text(text), .task(task)])
    }

    // MARK: - Lista de tareas (spec 007, plan D-12)

    @Test(
        "given new draft whose content only has empty tasks when saving then counts as empty and is not created (RF-42)"
    )
    func onlyEmptyTasksIsEmpty() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(
            isNew: true, title: " ",
            blocks: [.task(NoteTask(text: "")), .task(NoteTask(text: " ", isDone: true)), .text("")],
            color: .aqua)

        let result = try await makeSut(repository: repository)(draft, lastSaved: nil)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test(
        "given existing note whose title and task texts were all erased when saving then keeps its last saved version (RF-42)"
    )
    func existingNoteWithOnlyEmptyTasksSkips() async throws {
        let saved = Note.fixture(title: "Compras", blocks: [.task(NoteTask(text: "Leche", isDone: true))])
        let repository = FakeNoteRepository(notes: [saved])
        var draft = NoteDraft(editing: saved)
        draft.title = ""
        draft.blocks = [.task(NoteTask(text: "", isDone: true))]

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.deletedIDs.isEmpty)
    }

    @Test("given draft with title and only empty tasks when saving then saves the title without the tasks (RF-43)")
    func titleWithOnlyEmptyTasksSavesTitle() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(
            isNew: true, title: "Compras",
            blocks: [.task(NoteTask(text: "")), .task(NoteTask(text: "  ", isDone: true)), .text("")],
            color: .aqua)

        _ = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.title == "Compras")
        #expect(note.blocks == [])
    }

    @Test("given an empty task between text lines when saving then keeps it")
    func emptyTaskBetweenTextKept() async throws {
        let repository = FakeNoteRepository()
        let blocks: [NoteBlock] = [.text("Antes"), .task(NoteTask(text: "")), .text("Después")]
        let draft = NoteDraft(isNew: true, title: "Lista", blocks: blocks, color: .aqua)

        _ = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.blocks == blocks)
    }

    @Test(
        "given a blank line between tasks and trailing blank text when saving then keeps the blank line and drops the trailing text (RF-38)"
    )
    func blankLineBetweenTasksKept() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(
            isNew: true, title: "Compras",
            blocks: [
                .task(NoteTask(text: "Leche")), .text(""), .task(NoteTask(text: "Pan", isDone: true)),
                .text(" "), .text(""),
            ],
            color: .aqua)

        _ = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.blocks == [.task(NoteTask(text: "Leche")), .text(""), .task(NoteTask(text: "Pan", isDone: true))])
    }

    @Test("given content ending with an empty task when saving then keeps that task")
    func trailingEmptyTaskKept() async throws {
        let repository = FakeNoteRepository()
        let blocks: [NoteBlock] = [.text("Lista"), .task(NoteTask(text: ""))]
        let draft = NoteDraft(isNew: true, title: "", blocks: blocks, color: .aqua)

        _ = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.blocks == blocks)
    }

    // MARK: - Fecha al volver al estado de apertura (spec 008, plan D-11)

    @Test(
        "given draft equal to the original after cleaning and different from last saved when saving then keeps the original updatedAt (RF-52, CL-11)"
    )
    func draftBackToOriginalRestoresDate() async throws {
        let original = Note.fixture(
            title: "Compras", blocks: [.text("Leche")], color: .sand, category: .personal, isPinned: true,
            sequence: 4)
        var lastSaved = original
        lastSaved.title = "Compras hoy"
        lastSaved.updatedAt = now
        let repository = FakeNoteRepository(notes: [lastSaved])
        var draft = NoteDraft(editing: original)
        draft.title = "  Compras \n"
        draft.blocks.append(.text(""))

        let result = try await makeSut(repository: repository)(
            draft, lastSaved: lastSaved, restoringDateOf: original)

        #expect(result == .saved(original))
        #expect(repository.savedBatches == [[original]])
    }

    @Test(
        "given draft equal to the original except for the color when saving then saves with updatedAt now (CL-15)")
    func draftWithOtherColorDoesNotRestoreDate() async throws {
        let original = Note.fixture(title: "Compras", blocks: [.text("Leche")], color: .yellow)
        var lastSaved = original
        lastSaved.title = "Compras hoy"
        lastSaved.color = .lavender
        let repository = FakeNoteRepository(notes: [lastSaved])
        var draft = NoteDraft(editing: original)
        draft.color = .lavender

        let result = try await makeSut(repository: repository)(
            draft, lastSaved: lastSaved, restoringDateOf: original)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(result == .saved(note))
        #expect(note.updatedAt == now)
        #expect(note.color == .lavender)
    }

    @Test("given draft different from the original when saving with it then saves with updatedAt now")
    func draftDifferentFromOriginalUsesNow() async throws {
        let original = Note.fixture(title: "Compras", blocks: [.text("Leche")])
        let repository = FakeNoteRepository(notes: [original])
        var draft = NoteDraft(editing: original)
        draft.blocks = [.text("Pan")]

        _ = try await makeSut(repository: repository)(draft, lastSaved: original, restoringDateOf: original)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.updatedAt == now)
    }

    @Test("given draft equal to last saved and to the original when saving then skips (D-11)")
    func draftEqualToLastSavedSkipsEvenWithOriginal() async throws {
        let original = Note.fixture(title: "Compras")
        let repository = FakeNoteRepository(notes: [original])

        let result = try await makeSut(repository: repository)(
            NoteDraft(editing: original), lastSaved: original, restoringDateOf: original)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given draft equal to last saved but not to the original when saving then skips (D-11)")
    func draftEqualToLastSavedButNotOriginalSkips() async throws {
        let original = Note.fixture(title: "Compras")
        var lastSaved = original
        lastSaved.title = "Compras hoy"
        lastSaved.updatedAt = now
        let repository = FakeNoteRepository(notes: [lastSaved])

        let result = try await makeSut(repository: repository)(
            NoteDraft(editing: lastSaved), lastSaved: lastSaved, restoringDateOf: original)

        #expect(result == .skipped)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given draft equal to the original when saving without it then saves with updatedAt now (RF-51)")
    func nilOriginalKeepsOldBehavior() async throws {
        let original = Note.fixture(title: "Compras")
        var lastSaved = original
        lastSaved.title = "Compras hoy"
        let repository = FakeNoteRepository(notes: [lastSaved])

        _ = try await makeSut(repository: repository)(
            NoteDraft(editing: original), lastSaved: lastSaved, restoringDateOf: nil)

        let note = try #require(repository.savedBatches.first?.first)
        #expect(note.updatedAt == now)
    }

    // MARK: - Errores

    @Test("given save fails when saving changes then throws the same AppError")
    func saveFailurePropagates() async {
        let repository = FakeNoteRepository(saveFailure: .storageUnavailable)
        let draft = NoteDraft(isNew: true, title: "Compras", color: .aqua)

        await #expect(throws: AppError.storageUnavailable) {
            try await makeSut(repository: repository)(draft, lastSaved: nil)
        }
    }

    @Test("given delete fails when emptying a saved new note then throws the same AppError")
    func deleteFailurePropagates() async {
        let saved = Note.fixture()
        let repository = FakeNoteRepository(notes: [saved], deleteFailure: .corruptedData)
        let draft = NoteDraft(id: saved.id, isNew: true, color: saved.color)

        await #expect(throws: AppError.corruptedData) {
            try await makeSut(repository: repository)(draft, lastSaved: saved)
        }
    }

    @Test(
        "given next sequence fails when saving for the first time then throws the same AppError and saves nothing"
    )
    func nextSequenceFailurePropagates() async {
        let repository = FakeNoteRepository(sequenceFailure: .storageUnavailable)
        let draft = NoteDraft(isNew: true, title: "Compras", color: .aqua)

        await #expect(throws: AppError.storageUnavailable) {
            try await makeSut(repository: repository)(draft, lastSaved: nil)
        }

        #expect(repository.savedBatches.isEmpty)
    }
}
