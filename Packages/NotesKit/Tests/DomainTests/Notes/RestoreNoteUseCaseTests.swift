import Common
import Foundation
import Testing

@testable import Domain

struct RestoreNoteUseCaseTests {
    private func makeSut(repository: FakeNoteRepository = FakeNoteRepository()) -> RestoreNoteUseCase {
        RestoreNoteUseCase(repository: repository)
    }

    @Test("given note in the trash when restoring by id then it returns as it entered and leaves the trash")
    func restoresNoteAsIs() async throws {
        let note = Note.fixture(
            title: "Compras", blocks: [.task(NoteTask(text: "Pan", isDone: true)), .image(.fixture())], color: .mint,
            category: .personal, isPinned: true, updatedAt: .fixture, sequence: 9)
        let other = TrashedNote.fixture(.fixture(title: "Otra"))
        let repository = FakeNoteRepository(trash: [.fixture(note), other])

        try await makeSut(repository: repository)(id: note.id)

        var notes = repository.observeNotes().makeAsyncIterator()
        #expect(await notes.next() == .success([note]))
        #expect(repository.restoreCalls == [note.id])
        #expect(repository.trash == [other])
        #expect(repository.savedBatches.isEmpty)
    }

    @Test("given note that no longer exists when restoring then throws not found and keeps the rest of the trash")
    func missingNoteThrowsNotFound() async {
        let other = TrashedNote.fixture()
        let repository = FakeNoteRepository(trash: [other])

        await #expect(throws: AppError.notFound) {
            try await makeSut(repository: repository)(id: UUID())
        }
        #expect(repository.trash == [other])
    }

    @Test("given restore fails when restoring then throws the same AppError and the note stays in the trash")
    func restoreFailurePropagates() async {
        let trashed = TrashedNote.fixture()
        let repository = FakeNoteRepository(trash: [trashed], restoreFailure: .storageUnavailable)
        var caught: AppError?

        do {
            try await makeSut(repository: repository)(id: trashed.id)
        } catch {
            caught = error
        }

        #expect(caught == .storageUnavailable)
        #expect(repository.trash == [trashed])
        #expect(repository.savedBatches.isEmpty)
    }
}
