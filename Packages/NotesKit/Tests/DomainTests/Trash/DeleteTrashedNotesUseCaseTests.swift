import Common
import Foundation
import Testing

@testable import Domain

struct DeleteTrashedNotesUseCaseTests {
    private let firstImage = NoteImage.fixture()
    private let secondImage = NoteImage.fixture()
    private let otherImage = NoteImage.fixture()
    private let first: TrashedNote
    private let second: TrashedNote
    private let other: TrashedNote

    init() {
        first = .fixture(.fixture(title: "Primera", blocks: [.image(firstImage)]))
        second = .fixture(.fixture(title: "Segunda", blocks: [.text("a"), .image(secondImage)]))
        other = .fixture(.fixture(title: "Otra", blocks: [.image(otherImage)]))
    }

    private func makeImages(deleteFailure: AppError? = nil) -> FakeNoteImageRepository {
        FakeNoteImageRepository(
            images: [firstImage.id: Data(), secondImage.id: Data(), otherImage.id: Data()],
            deleteFailure: deleteFailure)
    }

    @Test("given notes in the trash when deleting some then removes them and only their images")
    func deletesNotesAndImages() async throws {
        let notes = FakeNoteRepository(trash: [first, second, other])
        let images = makeImages()

        try await DeleteTrashedNotesUseCase(notes: notes, images: images)([first, second])

        #expect(notes.deleteFromTrashCalls == [[first.id, second.id]])
        #expect(notes.trash == [other])
        #expect(images.deletedBatches == [[firstImage.id, secondImage.id]])
        #expect(images.currentIDs == [otherImage.id])
    }

    @Test("given one of the notes was restored meanwhile when deleting then keeps that note and its images")
    func restoredNoteKeepsImages() async throws {
        let notes = FakeNoteRepository(notes: [first.note], trash: [second])
        let images = makeImages()

        try await DeleteTrashedNotesUseCase(notes: notes, images: images)([first, second])

        var live = notes.observeNotes().makeAsyncIterator()
        #expect(await live.next() == .success([first.note]))
        #expect(notes.trash.isEmpty)
        #expect(images.deletedBatches == [[secondImage.id]])
        #expect(images.currentIDs == [firstImage.id, otherImage.id])
    }

    @Test("given no note is in the trash any more when deleting then does not delete any image")
    func nothingDeletedKeepsImages() async throws {
        let notes = FakeNoteRepository(notes: [first.note])
        let images = makeImages()

        try await DeleteTrashedNotesUseCase(notes: notes, images: images)([first])

        #expect(images.deletedBatches.isEmpty)
    }

    @Test("given deleting the images fails when deleting then does not throw and the note is gone")
    func imageFailureIsNotAnError() async throws {
        let notes = FakeNoteRepository(trash: [first])
        let images = makeImages(deleteFailure: .storageUnavailable)

        try await DeleteTrashedNotesUseCase(notes: notes, images: images)([first])

        #expect(notes.trash.isEmpty)
    }

    @Test("given deleting the notes fails when deleting then throws and keeps notes and images")
    func noteFailurePropagates() async {
        let notes = FakeNoteRepository(trash: [first, second], deleteFromTrashFailure: .storageUnavailable)
        let images = makeImages()

        await #expect(throws: AppError.storageUnavailable) {
            try await DeleteTrashedNotesUseCase(notes: notes, images: images)([first, second])
        }
        #expect(notes.trash == [first, second])
        #expect(images.deletedBatches.isEmpty)
    }

    @Test("given an empty list when deleting then does not call any repository")
    func emptyListDoesNothing() async throws {
        let notes = FakeNoteRepository(trash: [first], deleteFromTrashFailure: .storageUnavailable)
        let images = makeImages(deleteFailure: .storageUnavailable)

        try await DeleteTrashedNotesUseCase(notes: notes, images: images)([])

        #expect(notes.deleteFromTrashCalls.isEmpty)
        #expect(images.deletedBatches.isEmpty)
    }
}
