import Common
import Foundation
import Testing

@testable import Domain

struct DeleteNoteUseCaseTests {
    private let now = Date.fixture.addingTimeInterval(3_600)

    private func makeSut(repository: FakeNoteRepository = FakeNoteRepository()) -> DeleteNoteUseCase {
        DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(now))
    }

    // MARK: - Vacía

    @Test("given new empty draft never saved when deleting then discards without touching the repository")
    func newEmptyUnsavedDiscards() async throws {
        let repository = FakeNoteRepository()
        let draft = NoteDraft(isNew: true, title: " \n ", blocks: [.text("  ")], color: .aqua)

        let result = try await makeSut(repository: repository)(draft, lastSaved: nil)

        #expect(result == .discarded)
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.moveToTrashCalls.isEmpty)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test(
        "given new draft already saved and then emptied when deleting then deletes it for good without entering the trash (RF-4)"
    )
    func newEmptySavedDeletesAndDiscards() async throws {
        let saved = Note.fixture(title: "Compras")
        let repository = FakeNoteRepository(notes: [saved])
        let draft = NoteDraft(id: saved.id, isNew: true, color: saved.color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .discarded)
        #expect(repository.deletedIDs == [saved.id])
        #expect(repository.moveToTrashCalls.isEmpty)
        #expect(repository.trash.isEmpty)
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given existing note emptied when deleting then its last saved version enters the trash (RF-5)")
    func existingEmptiedReturnsLastSaved() async throws {
        let saved = Note.fixture(
            title: "Compras", blocks: [.text("Leche")], color: .pink, category: .personal,
            isPinned: true, sequence: 7)
        let repository = FakeNoteRepository(notes: [saved])
        let draft = NoteDraft(id: saved.id, isNew: false, title: "  ", blocks: [.text("\n")], color: saved.color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .deleted(saved))
        #expect(repository.trash == [TrashedNote(note: saved, deletedAt: now)])
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.savedBatches.isEmpty)
    }

    // MARK: - Con contenido

    @Test(
        "given draft with unsaved changes and color when deleting then it enters the trash as written with the saved edit date and order (RF-2, RF-6, RF-29)"
    )
    func contentWithLastSavedEntersTrashAsWritten() async throws {
        let saved = Note.fixture(
            title: "Compras", blocks: [.text("Leche")], color: .lavender, category: nil,
            isPinned: false, updatedAt: .fixture, sequence: 4)
        let repository = FakeNoteRepository(notes: [saved])
        let draft = NoteDraft(
            id: saved.id, isNew: false, title: "Compras del sábado",
            blocks: [.text("Leche y pan")], color: .sand, category: .work, isPinned: true)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        let expected = Note(
            id: saved.id, title: "Compras del sábado", blocks: [.text("Leche y pan")],
            color: .sand, category: .work, isPinned: true, updatedAt: .fixture, sequence: 4)
        #expect(result == .deleted(expected))
        #expect(repository.moveToTrashCalls == [.init(note: expected, date: now)])
        #expect(repository.trash == [TrashedNote(note: expected, deletedAt: now)])
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test(
        "given new draft with content never saved when deleting then it enters the trash as its first save would be (RF-3, RF-6)"
    )
    func contentNeverSavedEntersTrash() async throws {
        let repository = FakeNoteRepository(nextSequence: 12)
        let draft = NoteDraft(
            isNew: true, title: "Ideas", blocks: [.text("Viaje")], color: .sand,
            category: .personal, isPinned: true)

        let result = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let expected = Note(
            id: draft.id, title: "Ideas", blocks: [.text("Viaje")], color: .sand,
            category: .personal, isPinned: true, updatedAt: now, sequence: 12)
        #expect(result == .deleted(expected))
        #expect(repository.trash == [TrashedNote(note: expected, deletedAt: now)])
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.savedBatches.isEmpty)
        #expect(repository.nextSequenceCallCount == 1)
    }

    @Test(
        "given new draft with only an image never saved when deleting then it enters the trash with the image (RF-3, RF-7)"
    )
    func imageOnlyNeverSavedEntersTrash() async throws {
        let image = NoteImage.fixture()
        let repository = FakeNoteRepository()
        let draft = NoteDraft(isNew: true, blocks: [.image(image), .text("")], color: .aqua)

        let result = try await makeSut(repository: repository)(draft, lastSaved: nil)

        let note = try #require(result.deletedNote)
        #expect(note.imageIDs == [image.id])
        #expect(repository.trash == [TrashedNote(note: note, deletedAt: now)])
    }

    // MARK: - Limpieza

    // Spec 007, plan D-12: solo se quitan los bloques de texto en blanco del final.
    @Test(
        "given title with outer whitespace and blank text blocks when deleting then the note in the trash has trimmed title, no trailing blank text and keeps tasks"
    )
    func cleansDraftInTrash() async throws {
        let saved = Note.fixture(title: "Tareas")
        let repository = FakeNoteRepository(notes: [saved])
        let done = NoteTask(text: "Pagar luz", isDone: true)
        let pending = NoteTask(text: "", isDone: false)
        let draft = NoteDraft(
            id: saved.id, isNew: false, title: " \n Tareas  de hoy \t\n",
            blocks: [.text("  "), .task(done), .text("Nota"), .task(pending), .text("\n")], color: saved.color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        let note = try #require(result.deletedNote)
        #expect(note.title == "Tareas  de hoy")
        #expect(note.blocks == [.text("  "), .task(done), .text("Nota"), .task(pending)])
        #expect(repository.trash.map(\.note) == [note])
    }

    @Test("given only tasks and blank title when deleting then is not treated as empty")
    func tasksOnlyIsContent() async throws {
        let saved = Note.fixture()
        let repository = FakeNoteRepository(notes: [saved])
        let task = NoteTask(text: "Llamar", isDone: false)
        let draft = NoteDraft(id: saved.id, isNew: true, title: "  ", blocks: [.task(task)], color: saved.color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        let note = try #require(result.deletedNote)
        #expect(note.title == "")
        #expect(note.blocks == [.task(task)])
        #expect(repository.trash.map(\.note) == [note])
    }

    // MARK: - Formato de texto (spec 006, RF-30)

    @Test("given draft with formatted text not yet saved when deleting then the note in the trash keeps the format")
    func trashKeepsFormat() async throws {
        let saved = Note.fixture(title: "Acta", blocks: [.text("Reunión hoy")], sequence: 2)
        let repository = FakeNoteRepository(notes: [saved])
        let formatted = NoteText.styled(("Reunión", [.bold, .underline]), (" hoy", .strikethrough))
        var draft = NoteDraft(editing: saved)
        draft.blocks = [.text(formatted), .text("")]

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        let note = try #require(result.deletedNote)
        #expect(note.blocks == [.text(formatted)])
        #expect(repository.trash.map(\.note) == [note])
    }

    @Test(
        "given draft with only formats and blank text when deleting an existing note then its last saved version enters the trash"
    )
    func formatOnlyDraftIsEmptyWhenDeleting() async throws {
        let saved = Note.fixture(title: "Acta", blocks: [.text(.styled(("Leche", .bold)))])
        let repository = FakeNoteRepository(notes: [saved])
        let draft = NoteDraft(
            id: saved.id, isNew: false, title: "", blocks: [.text(.styled((" ", .bold)))], color: saved.color)

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        #expect(result == .deleted(saved))
        #expect(repository.trash.map(\.note) == [saved])
    }

    // MARK: - Lista de tareas (spec 007)

    @Test(
        "given draft with completed and pending formatted tasks when deleting then the note in the trash keeps tasks, states and format (spec 007, RF-40)"
    )
    func trashKeepsTasks() async throws {
        let saved = Note.fixture(title: "Compras", blocks: [.task(NoteTask(text: "Leche"))], sequence: 4)
        let repository = FakeNoteRepository(notes: [saved])
        let blocks: [NoteBlock] = [
            .task(NoteTask(text: .styled(("Leche", .bold), (" de avena", [])), isDone: true)),
            .text(""),
            .task(NoteTask(text: .styled(("Pan", [.underline, .strikethrough])))),
        ]
        var draft = NoteDraft(editing: saved)
        draft.blocks = blocks + [.text("")]

        let result = try await makeSut(repository: repository)(draft, lastSaved: saved)

        let note = try #require(result.deletedNote)
        #expect(note.blocks == blocks)
        #expect(repository.trash.map(\.note) == [note])
    }

    // MARK: - Errores

    @Test(
        "given moving to the trash fails when deleting a saved note with content then throws the same AppError and keeps the note (RF-9)"
    )
    func moveFailureWithContent() async {
        let saved = Note.fixture()
        let repository = FakeNoteRepository(notes: [saved], moveToTrashFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await makeSut(repository: repository)(NoteDraft(editing: saved), lastSaved: saved)
        }
        var notes = repository.observeNotes().makeAsyncIterator()
        #expect(await notes.next() == .success([saved]))
        #expect(repository.trash.isEmpty)
    }

    @Test("given moving to the trash fails when deleting an emptied existing note then throws the same AppError")
    func moveFailureWhenEmptied() async {
        let saved = Note.fixture()
        let repository = FakeNoteRepository(notes: [saved], moveToTrashFailure: .corruptedData)

        await #expect(throws: AppError.corruptedData) {
            try await makeSut(repository: repository)(
                NoteDraft(id: saved.id, isNew: false, color: saved.color), lastSaved: saved)
        }
    }

    @Test("given moving to the trash fails when deleting a never saved note then throws the same AppError")
    func moveFailureWhenNeverSaved() async {
        let repository = FakeNoteRepository(moveToTrashFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await makeSut(repository: repository)(
                NoteDraft(isNew: true, title: "Ideas", color: .aqua), lastSaved: nil)
        }
        #expect(repository.trash.isEmpty)
    }

    @Test("given delete fails when discarding a saved new empty note then throws the same AppError")
    func deleteFailureWhenDiscarding() async {
        let saved = Note.fixture()
        let repository = FakeNoteRepository(notes: [saved], deleteFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await makeSut(repository: repository)(
                NoteDraft(id: saved.id, isNew: true, color: saved.color), lastSaved: saved)
        }
    }

    @Test("given next sequence fails when deleting a never saved note then throws the same AppError")
    func nextSequenceFailure() async {
        let repository = FakeNoteRepository(sequenceFailure: .corruptedData)

        await #expect(throws: AppError.corruptedData) {
            try await makeSut(repository: repository)(
                NoteDraft(isNew: true, title: "Ideas", color: .aqua), lastSaved: nil)
        }
        #expect(repository.moveToTrashCalls.isEmpty)
    }

    @Test("given moving to the trash fails when deleting then the error is statically typed as AppError")
    func errorIsTypedAppError() async {
        let saved = Note.fixture()
        let repository = FakeNoteRepository(notes: [saved], moveToTrashFailure: .storageUnavailable)
        var caught: AppError?

        do {
            _ = try await makeSut(repository: repository)(NoteDraft(editing: saved), lastSaved: saved)
        } catch {
            caught = error
        }

        #expect(caught == .storageUnavailable)
    }
}

extension NoteDeletionResult {
    fileprivate var deletedNote: Note? {
        guard case .deleted(let note) = self else { return nil }
        return note
    }
}
