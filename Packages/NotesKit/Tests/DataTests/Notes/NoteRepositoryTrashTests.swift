import Common
import Domain
import Foundation
import SwiftData
import Testing

@testable import Data

/// Papelera en el repositorio (spec 014, plan D-3 a D-5), con el almacén en memoria.
@Suite(.timeLimit(.minutes(1)))
struct NoteRepositoryTrashTests {
    private let container: ModelContainer
    private let repository: any NoteRepository
    private let deletedAt = Date.fixture.addingTimeInterval(3_600)

    init() throws {
        container = try DataAssembly.makeModelContainer(inMemory: true)
        repository = DataAssembly.makeNoteRepository(container: container)
    }

    /// Lecturas con un `ModelContext` propio: comprueban lo guardado, no lo que el actor tenga en memoria.
    private func storedNotes() async throws -> Set<Note> {
        Set(try await NoteLocalDataSource(modelContainer: container).fetchAll())
    }

    private func storedTrash() async throws -> Set<TrashedNote> {
        Set(try await NoteLocalDataSource(modelContainer: container).fetchTrash())
    }

    // MARK: - Observar

    @Test("given notes in and out of the trash when observing both then each stream emits only its own (RF-8)")
    func streamsDoNotMix() async throws {
        let live = Note.fixture(title: "Viva", sequence: 0)
        let trashed = Note.fixture(title: "Eliminada", sequence: 1)
        try await repository.save([live, trashed])
        try await repository.moveToTrash(trashed, at: deletedAt)

        var notes = repository.observeNotes().makeAsyncIterator()
        var trash = repository.observeTrash().makeAsyncIterator()

        #expect(await notes.next() == .success([live]))
        #expect(await trash.next() == .success([TrashedNote(note: trashed, deletedAt: deletedAt)]))
    }

    @Test("given open observations when moving, restoring and deleting then both emit each change")
    func streamsReEmit() async throws {
        let note = Note.fixture()
        let trashedNote = TrashedNote(note: note, deletedAt: deletedAt)
        try await repository.save([note])
        var notes = repository.observeNotes().makeAsyncIterator()
        var trash = repository.observeTrash().makeAsyncIterator()
        #expect(await notes.next() == .success([note]))
        #expect(await trash.next() == .success([]))

        try await repository.moveToTrash(note, at: deletedAt)
        #expect(await notes.next(matching: []) == [])
        #expect(await trash.next(matching: [trashedNote]) == [trashedNote])

        try await repository.restore(id: note.id)
        #expect(await notes.next(matching: [note]) == [note])
        #expect(await trash.next(matching: []) == [])

        try await repository.moveToTrash(note, at: deletedAt)
        #expect(await trash.next(matching: [trashedNote]) == [trashedNote])
        _ = try await repository.deleteFromTrash(ids: [note.id])
        #expect(await trash.next(matching: []) == [])
    }

    @Test("given a corrupted note in the trash when observing then only the trash emits the failure")
    func corruptedTrashedNote() async throws {
        let context = ModelContext(container)
        let entity = try Note.fixture().toEntity()
        entity.colorRawValue = "magenta"
        entity.deletedAt = deletedAt
        context.insert(entity)
        try context.save()

        var notes = repository.observeNotes().makeAsyncIterator()
        var trash = repository.observeTrash().makeAsyncIterator()

        #expect(await notes.next() == .success([]))
        #expect(await trash.next() == .failure(.corruptedData))
    }

    // MARK: - Mover a la papelera

    @Test("given a saved note when moving it to trash edited then stores the edits and the date (RF-2, RF-6)")
    func moveSavedNoteWithNewContent() async throws {
        let saved = Note.fixture(title: "Guardada", color: .yellow)
        try await repository.save([saved])
        let edited = Note.fixture(
            id: saved.id, title: "Editada", blocks: [.text(.formattedFixture)], color: .mint, category: .work,
            isPinned: true, updatedAt: .fixture.addingTimeInterval(60))

        try await repository.moveToTrash(edited, at: deletedAt)

        #expect(try await storedNotes().isEmpty)
        #expect(try await storedTrash() == [TrashedNote(note: edited, deletedAt: deletedAt)])
    }

    @Test("given a note never saved when moving it to trash then is stored only in the trash (RF-3)")
    func moveUnsavedNote() async throws {
        let note = Note.fixture(title: "Nueva")

        try await repository.moveToTrash(note, at: deletedAt)

        #expect(try await storedNotes().isEmpty)
        #expect(try await storedTrash() == [TrashedNote(note: note, deletedAt: deletedAt)])
    }

    @Test("given a restored note when moving it to trash again then keeps the last date (CL-6)")
    func moveAgainUpdatesDate() async throws {
        let note = Note.fixture()
        let later = deletedAt.addingTimeInterval(86_400)
        try await repository.moveToTrash(note, at: deletedAt)
        try await repository.restore(id: note.id)

        try await repository.moveToTrash(note, at: later)

        #expect(try await storedTrash() == [TrashedNote(note: note, deletedAt: later)])
    }

    @Test("given a note in the trash when a late save arrives then stays in the trash with its date (D-4)")
    func lateSaveKeepsNoteInTrash() async throws {
        let note = Note.fixture(title: "Original")
        try await repository.moveToTrash(note, at: deletedAt)
        let late = Note.fixture(id: note.id, title: "Guardado tardío")

        try await repository.save([late])

        #expect(try await storedNotes().isEmpty)
        #expect(try await storedTrash() == [TrashedNote(note: late, deletedAt: deletedAt)])
    }

    // MARK: - Restaurar

    @Test("given a note with every field set when moved to trash and restored then is unchanged (RF-29)")
    func restoreKeepsEveryField() async throws {
        let note = Note.fixture(
            title: "Completa",
            blocks: [
                .text(.formattedFixture),
                .task(NoteTask(text: "Hecha", isDone: true)),
                .task(NoteTask(text: "Pendiente")),
                .image(NoteImage(id: NoteImageID(), pixelWidth: 640, pixelHeight: 480)),
                .text(""),
            ],
            color: .lavender,
            category: .personal,
            isPinned: true,
            updatedAt: .fixture.addingTimeInterval(-500),
            sequence: 7
        )
        try await repository.save([note])
        try await repository.moveToTrash(note, at: deletedAt)

        try await repository.restore(id: note.id)

        #expect(try await storedNotes() == [note])
        #expect(try await storedTrash().isEmpty)
    }

    @Test("given several notes in the trash when restoring one then the others stay")
    func restoreOnlyThatNote() async throws {
        let restored = Note.fixture(title: "Vuelve", sequence: 0)
        let other = Note.fixture(title: "Se queda", sequence: 1)
        try await repository.moveToTrash(restored, at: deletedAt)
        try await repository.moveToTrash(other, at: deletedAt)

        try await repository.restore(id: restored.id)

        #expect(try await storedNotes() == [restored])
        #expect(try await storedTrash() == [TrashedNote(note: other, deletedAt: deletedAt)])
    }

    @Test("given a note that no longer exists when restoring then throws not found (D-5)")
    func restoreMissingThrows() async throws {
        let note = Note.fixture()
        try await repository.moveToTrash(note, at: deletedAt)
        _ = try await repository.deleteFromTrash(ids: [note.id])

        await #expect(throws: AppError.notFound) {
            try await repository.restore(id: note.id)
        }
    }

    // MARK: - Eliminar de la papelera

    @Test("given trashed, restored, live and unknown ids when deleting from trash then only deletes the trashed")
    func deleteFromTrashIgnoresOthers() async throws {
        let first = Note.fixture(title: "Primera", sequence: 0)
        let second = Note.fixture(title: "Segunda", sequence: 1)
        let restored = Note.fixture(title: "Restaurada", sequence: 2)
        let live = Note.fixture(title: "Viva", sequence: 3)
        let notRequested = Note.fixture(title: "No pedida", sequence: 4)
        try await repository.save([live])
        for note in [first, second, restored, notRequested] {
            try await repository.moveToTrash(note, at: deletedAt)
        }
        try await repository.restore(id: restored.id)

        let deleted = try await repository.deleteFromTrash(
            ids: [first.id, second.id, restored.id, live.id, UUID()])

        #expect(deleted == [first.id, second.id])
        #expect(try await storedNotes() == [restored, live])
        #expect(try await storedTrash() == [TrashedNote(note: notRequested, deletedAt: deletedAt)])
    }

    @Test("given no requested note in the trash when deleting from trash then returns none and keeps the notes")
    func deleteFromTrashNothingToDelete() async throws {
        let live = Note.fixture()
        try await repository.save([live])

        #expect(try await repository.deleteFromTrash(ids: [live.id]) == [])
        #expect(try await repository.deleteFromTrash(ids: []) == [])
        #expect(try await storedNotes() == [live])
    }

    // MARK: - Orden de creación

    @Test("given the highest sequence in the trash when asking the next one then counts it")
    func nextSequenceCountsTrash() async throws {
        try await repository.save([.fixture(sequence: 2)])
        try await repository.moveToTrash(.fixture(sequence: 8), at: deletedAt)

        #expect(try await repository.nextSequence() == 9)
    }
}
