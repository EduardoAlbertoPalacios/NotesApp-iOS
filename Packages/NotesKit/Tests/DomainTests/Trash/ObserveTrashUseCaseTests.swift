import Common
import Foundation
import Testing

@testable import Domain

@Suite(.timeLimit(.minutes(1)))
struct ObserveTrashUseCaseTests {
    private let older = TrashedNote.fixture(deletedAt: .fixture)
    private let newer = TrashedNote.fixture(deletedAt: .fixture.addingTimeInterval(60))

    @Test("given unsorted trash when observing then emits the last deleted first")
    func emitsSorted() async {
        let repository = FakeNoteRepository(notes: [.fixture()], trash: [older, newer])
        var results = ObserveTrashUseCase(repository: repository)().makeAsyncIterator()

        #expect(await results.next() == .success([newer, older]))
    }

    @Test("given an open observation when another note is deleted then emits again sorted")
    func reEmits() async throws {
        let repository = FakeNoteRepository(trash: [older])
        var results = ObserveTrashUseCase(repository: repository)().makeAsyncIterator()
        #expect(await results.next() == .success([older]))

        try await repository.moveToTrash(newer.note, at: newer.deletedAt)

        #expect(await results.next() == .success([newer, older]))
    }

    @Test("given a read failure when observing then emits it and keeps emitting afterwards")
    func failureKeepsStreamOpen() async throws {
        let repository = FakeNoteRepository(trash: [older])
        var results = ObserveTrashUseCase(repository: repository)().makeAsyncIterator()
        #expect(await results.next() == .success([older]))

        repository.emitTrashReadFailure(.storageUnavailable)
        let failure = await results.next()
        try await repository.moveToTrash(newer.note, at: newer.deletedAt)
        let recovered = await results.next()

        #expect(failure == .failure(.storageUnavailable))
        #expect(recovered == .success([newer, older]))
    }
}
