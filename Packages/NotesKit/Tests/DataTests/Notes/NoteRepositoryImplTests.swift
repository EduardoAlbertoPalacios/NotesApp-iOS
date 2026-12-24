import Common
import Domain
import Foundation
import SwiftData
import Testing
@testable import Data

@Suite(.timeLimit(.minutes(1)))
struct NoteRepositoryImplTests {
    private func makeContainer() throws -> ModelContainer {
        try DataAssembly.makeModelContainer(inMemory: true)
    }

    @Test("given stored notes when observing then first emission is the current content")
    func firstEmissionIsCurrentContent() async throws {
        let container = try makeContainer()
        let notes = [Note.fixture(title: "Uno", sequence: 0), Note.fixture(title: "Dos", sequence: 1)]
        try await DataAssembly.makeNoteRepository(container: container).save(notes)
        let repository = DataAssembly.makeNoteRepository(container: container)
        var results = repository.observeNotes().makeAsyncIterator()

        let first = try #require(await results.next())

        #expect(Set(try first.get()) == Set(notes))
    }

    @Test("given an open observation when saving a note then emits again with the new note")
    func reEmitsAfterSave() async throws {
        let existing = Note.fixture(title: "Existente", sequence: 0)
        let repository = DataAssembly.makeNoteRepository(container: try makeContainer())
        try await repository.save([existing])
        var results = repository.observeNotes().makeAsyncIterator()
        #expect(await results.next() == .success([existing]))
        let new = Note.fixture(title: "Nueva", sequence: 1)

        try await repository.save([new])

        #expect(await results.next(matching: [existing, new]) == [existing, new])
    }

    @Test("given corrupted entity in store when observing then emits corrupted data failure")
    func corruptedEntityEmitsFailure() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let entity = try Note.fixture().toEntity()
        entity.colorRawValue = "magenta"
        context.insert(entity)
        try context.save()
        var results = DataAssembly.makeNoteRepository(container: container).observeNotes().makeAsyncIterator()

        let first = await results.next()

        #expect(first == .failure(.corruptedData))
    }

    @Test("given notes saved by one repository when a second repository opens the same container then shows them")
    func notesPersistAcrossRepositories() async throws {
        let container = try makeContainer()
        let notes = [
            Note.fixture(title: "Fijada", isPinned: true, sequence: 0),
            Note.fixture(title: "Tareas", blocks: [.task(NoteTask(text: "Hecha", isDone: true))], sequence: 1),
        ]
        try await DataAssembly.makeNoteRepository(container: container).save(notes)

        var results = DataAssembly.makeNoteRepository(container: container).observeNotes().makeAsyncIterator()
        let first = try #require(await results.next())

        #expect(Set(try first.get()) == Set(notes))
    }

    @Test("given an open observation when deleting a note then emits again without the deleted note")
    func reEmitsAfterDelete() async throws {
        let kept = Note.fixture(title: "Se queda", sequence: 0)
        let deleted = Note.fixture(title: "Se borra", sequence: 1)
        let repository = DataAssembly.makeNoteRepository(container: try makeContainer())
        try await repository.save([kept, deleted])
        var results = repository.observeNotes().makeAsyncIterator()
        #expect(await results.next(matching: [kept, deleted]) == [kept, deleted])

        try await repository.delete(id: deleted.id)

        #expect(await results.next(matching: [kept]) == [kept])
    }

    @Test("given stored notes when deleting through the repository then the store no longer has that note")
    func deleteRemovesFromStore() async throws {
        let container = try makeContainer()
        let kept = Note.fixture(title: "Se queda", sequence: 0)
        let deleted = Note.fixture(title: "Se borra", sequence: 1)
        let repository = DataAssembly.makeNoteRepository(container: container)
        try await repository.save([kept, deleted])

        try await repository.delete(id: deleted.id)

        let stored = try await NoteLocalDataSource(modelContainer: container).fetchAll()
        #expect(stored == [kept])
    }

    @Test("given note with formatted text saved by one repository when another repository observes then emits it with the format")
    func formattedNotePersistsAcrossRepositories() async throws {
        let container = try makeContainer()
        let note = Note.fixture(blocks: [.text(.formattedFixture), .task(NoteTask(text: "Tarea"))])
        try await DataAssembly.makeNoteRepository(container: container).save([note])

        var results = DataAssembly.makeNoteRepository(container: container).observeNotes().makeAsyncIterator()
        let first = try #require(await results.next())

        #expect(try first.get() == [note])
    }

    @Test(
        "given note with formatted tasks, states and an empty line between tasks when saved and read by another repository then is unchanged (RF-38)"
    )
    func formattedTasksPersist() async throws {
        let container = try makeContainer()
        let note = Note.fixture(
            title: "La compra",
            blocks: [
                .task(NoteTask(text: .formattedFixture, isDone: true)),
                .text(""),
                .task(NoteTask(text: NoteText(runs: [NoteTextRun("Pan", styles: .bold), NoteTextRun(" integral")]))),
                .task(NoteTask(text: "Café")),
            ]
        )
        try await DataAssembly.makeNoteRepository(container: container).save([note])

        var results = DataAssembly.makeNoteRepository(container: container).observeNotes().makeAsyncIterator()
        let first = try #require(await results.next())

        #expect(try first.get() == [note])
    }

    @Test("given an open observation when saving a note with only its format changed then emits the new format")
    func reEmitsAfterFormatOnlyChange() async throws {
        let original = Note.fixture(blocks: [.text(NoteText(NoteText.formattedFixture.plainText))])
        let repository = DataAssembly.makeNoteRepository(container: try makeContainer())
        try await repository.save([original])
        var results = repository.observeNotes().makeAsyncIterator()
        #expect(await results.next(matching: [original]) == [original])
        var formatted = original
        formatted.blocks = [.text(.formattedFixture)]

        try await repository.save([formatted])

        #expect(await results.next(matching: [formatted]) == [formatted])
    }

    @Test("given stored notes when asking next sequence through the repository then returns highest plus one")
    func nextSequenceDelegates() async throws {
        let repository = DataAssembly.makeNoteRepository(container: try makeContainer())
        try await repository.save([Note.fixture(sequence: 4), Note.fixture(sequence: 2)])

        let next = try await repository.nextSequence()

        #expect(next == 5)
    }

    @Test("given empty store when asking next sequence through the repository then returns zero")
    func nextSequenceEmptyDelegates() async throws {
        let repository = DataAssembly.makeNoteRepository(container: try makeContainer())

        let next = try await repository.nextSequence()

        #expect(next == 0)
    }
}

@Suite(.timeLimit(.minutes(1)))
struct UnavailableNoteRepositoryTests {
    @Test("given unavailable storage when observing then emits storage unavailable failure")
    func observeEmitsFailure() async {
        var results = DataAssembly.makeUnavailableNoteRepository().observeNotes().makeAsyncIterator()

        let first = await results.next()

        #expect(first == .failure(.storageUnavailable))
    }

    @Test("given unavailable storage when saving then throws storage unavailable")
    func saveThrows() async {
        let repository = DataAssembly.makeUnavailableNoteRepository()

        await #expect(throws: AppError.storageUnavailable) {
            try await repository.save([.fixture()])
        }
    }

    @Test("given unavailable storage when deleting then throws storage unavailable")
    func deleteThrows() async {
        let repository = DataAssembly.makeUnavailableNoteRepository()

        await #expect(throws: AppError.storageUnavailable) {
            try await repository.delete(id: UUID())
        }
    }

    @Test("given unavailable storage when asking next sequence then throws storage unavailable")
    func nextSequenceThrows() async {
        let repository = DataAssembly.makeUnavailableNoteRepository()

        await #expect(throws: AppError.storageUnavailable) {
            try await repository.nextSequence()
        }
    }

    @Test("given unavailable storage when observing the trash then emits storage unavailable failure")
    func observeTrashEmitsFailure() async {
        var results = DataAssembly.makeUnavailableNoteRepository().observeTrash().makeAsyncIterator()

        #expect(await results.next() == .failure(.storageUnavailable))
    }

    @Test("given unavailable storage when moving to trash then throws storage unavailable")
    func moveToTrashThrows() async {
        let repository = DataAssembly.makeUnavailableNoteRepository()

        await #expect(throws: AppError.storageUnavailable) {
            try await repository.moveToTrash(.fixture(), at: .fixture)
        }
    }

    @Test("given unavailable storage when restoring then throws storage unavailable")
    func restoreThrows() async {
        let repository = DataAssembly.makeUnavailableNoteRepository()

        await #expect(throws: AppError.storageUnavailable) {
            try await repository.restore(id: UUID())
        }
    }

    @Test("given unavailable storage when deleting from trash then throws storage unavailable")
    func deleteFromTrashThrows() async {
        let repository = DataAssembly.makeUnavailableNoteRepository()

        await #expect(throws: AppError.storageUnavailable) {
            try await repository.deleteFromTrash(ids: [UUID()])
        }
    }
}
