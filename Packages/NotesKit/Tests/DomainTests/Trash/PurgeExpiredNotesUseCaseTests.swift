import Common
import Foundation
import Testing

@testable import Domain

/// Los límites exactos del vencimiento se prueban en `NoteTrashTests`: aquí las fechas dejan margen
/// de sobra porque el caso de uso usa `Calendar.current`.
@Suite(.timeLimit(.minutes(1)))
struct PurgeExpiredNotesUseCaseTests {
    private let expiredImage = NoteImage.fixture()
    private let recentImage = NoteImage.fixture()
    private let expired: TrashedNote
    private let recent: TrashedNote

    init() {
        expired = .fixture(.fixture(blocks: [.image(expiredImage)]), deletedAt: Self.daysAgo(40))
        recent = .fixture(.fixture(blocks: [.image(recentImage)]), deletedAt: Self.daysAgo(20))
    }

    private static func daysAgo(_ days: Double) -> Date {
        .fixture.addingTimeInterval(-days * 86_400)
    }

    private func makeImages() -> FakeNoteImageRepository {
        FakeNoteImageRepository(images: [expiredImage.id: Data(), recentImage.id: Data()])
    }

    private func makeSut(
        notes: FakeNoteRepository, images: FakeNoteImageRepository, settings: FakeSettingsRepository
    ) -> PurgeExpiredNotesUseCase {
        PurgeExpiredNotesUseCase(notes: notes, images: images, settings: settings, dateProvider: FixedDateProvider())
    }

    @Test(
        "given expired and recent notes when purging then deletes only the expired ones and their images (RF-64)",
        arguments: [TrashRetention.days30, nil]
    )
    func deletesOnlyExpired(retention: TrashRetention?) async throws {
        let notes = FakeNoteRepository(trash: [recent, expired])
        let images = makeImages()

        try await makeSut(notes: notes, images: images, settings: FakeSettingsRepository(trashRetention: retention))()

        #expect(notes.trash == [recent])
        #expect(images.deletedBatches == [[expiredImage.id]])
    }

    @Test("given the retention changes when purging then applies the current one to every note (RF-58)")
    func appliesCurrentRetention() async throws {
        let short = FakeNoteRepository(trash: [recent, expired])
        let long = FakeNoteRepository(trash: [recent, expired])

        try await makeSut(
            notes: short, images: makeImages(), settings: FakeSettingsRepository(trashRetention: .days7))()
        try await makeSut(
            notes: long, images: makeImages(), settings: FakeSettingsRepository(trashRetention: .days90))()

        #expect(short.trash.isEmpty)
        #expect(long.trash == [recent, expired])
        #expect(long.deleteFromTrashCalls.isEmpty)
    }

    @Test(
        "given never or an unreadable retention when purging then deletes nothing",
        arguments: [nil, AppError.corruptedData]
    )
    func neverDeletesNothing(readFailure: AppError?) async throws {
        let ancient = TrashedNote.fixture(deletedAt: Self.daysAgo(5_000))
        let notes = FakeNoteRepository(trash: [ancient, expired])
        let images = makeImages()
        let settings = FakeSettingsRepository(trashRetention: .never, trashRetentionReadFailure: readFailure)

        try await makeSut(notes: notes, images: images, settings: settings)()

        #expect(notes.trash == [ancient, expired])
        #expect(notes.deleteFromTrashCalls.isEmpty)
        #expect(images.deletedBatches.isEmpty)
    }

    @Test("given the trash cannot be read when purging then throws and deletes nothing")
    func readFailureDeletesNothing() async {
        let notes = FakeNoteRepository(trash: [expired], trashReadFailure: .corruptedData)
        let images = makeImages()

        await #expect(throws: AppError.corruptedData) {
            try await makeSut(notes: notes, images: images, settings: FakeSettingsRepository())()
        }
        #expect(notes.trash == [expired])
        #expect(notes.deleteFromTrashCalls.isEmpty)
        #expect(images.deletedBatches.isEmpty)
    }

    @Test("given deleting fails when purging then throws and keeps the note and its images")
    func deleteFailurePropagates() async {
        let notes = FakeNoteRepository(trash: [expired], deleteFromTrashFailure: .storageUnavailable)
        let images = makeImages()

        await #expect(throws: AppError.storageUnavailable) {
            try await makeSut(notes: notes, images: images, settings: FakeSettingsRepository())()
        }
        #expect(notes.trash == [expired])
        #expect(images.deletedBatches.isEmpty)
    }
}
