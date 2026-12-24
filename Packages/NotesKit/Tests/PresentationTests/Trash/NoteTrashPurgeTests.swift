import Domain
import Testing

@testable import Presentation

/// Borrado automático al pasar la app a activa (spec 014, RF-64, RF-66, plan D-26).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteTrashPurgeTests {
    private let expired = TrashedNote.fixture("Vencida", daysAgo: 31)
    private let recent = TrashedNote.fixture("Reciente", daysAgo: 1)

    private func makePurge(_ repository: FakeNoteRepository) -> NoteTrashPurge {
        NoteTrashPurge(
            purgeExpiredNotes: PurgeExpiredNotesUseCase(
                notes: repository,
                images: FakeNoteImageRepository(),
                settings: FakeSettingsRepository(),
                dateProvider: FixedDateProvider(.trashNow)))
    }

    @Test("given an expired note when running then deletes only that note")
    func deletesExpired() async {
        let repository = FakeNoteRepository(trash: [expired, recent])

        await makePurge(repository).run()

        #expect(repository.trash == [recent])
    }

    @Test("given a purge in progress when running again then does not start another")
    func doesNotOverlap() async {
        let repository = FakeNoteRepository(trash: [expired, recent])
        repository.holdTrashDeletes()
        let purge = makePurge(repository)
        let first = Task { await purge.run() }
        await waitUntil { repository.heldTrashDeleteCount == 1 }

        let second = Task { await purge.run() }
        await yieldMany()
        #expect(repository.heldTrashDeleteCount == 1)
        repository.releaseTrashDeletes()
        await first.value
        await second.value

        #expect(repository.deleteFromTrashCalls == [[expired.id]])
        #expect(repository.trash == [recent])
    }

    @Test("given a failed purge when running again then retries")
    func retriesAfterFailure() async {
        let repository = FakeNoteRepository(
            trash: [expired, recent], deleteFromTrashFailure: .storageUnavailable)
        let purge = makePurge(repository)
        await purge.run()
        #expect(repository.trash == [expired, recent])
        repository.failDeletesFromTrash(with: nil)

        await purge.run()

        #expect(repository.trash == [recent])
        #expect(repository.deleteFromTrashCalls.count == 2)
    }
}
