import Common
import Foundation
import Testing

@testable import Domain

/// Casos de uso de las imágenes (spec 010, plan D-6, D-7, D-24).
@Suite(.timeLimit(.minutes(1)))
struct NoteImageUseCasesTests {
    private let bytes = Data([0x89, 0x50, 0x4E, 0x47])

    // MARK: - ImportNoteImageUseCase

    @Test("given readable data when importing then returns the stored image")
    func importReturnsImage() async throws {
        let stored = NoteImage.fixture(pixelWidth: 640, pixelHeight: 480)
        let repository = FakeNoteImageRepository(importResult: stored)

        let result = try await ImportNoteImageUseCase(repository: repository)(bytes)

        #expect(result == stored)
        #expect(repository.importedData == [bytes])
    }

    @Test(
        "given the repository fails when importing then throws its error",
        arguments: [NoteImageError.unreadable, .notEnoughSpace, .storage]
    )
    func importPropagatesError(error: NoteImageError) async {
        let repository = FakeNoteImageRepository(importFailure: error)

        await #expect(throws: error) {
            try await ImportNoteImageUseCase(repository: repository)(bytes)
        }
        #expect(repository.importedData.isEmpty)
    }

    // MARK: - LoadNoteImageDataUseCase

    @Test("given a stored image when loading its data then returns its bytes")
    func loadReturnsBytes() async throws {
        let id = NoteImageID()
        let repository = FakeNoteImageRepository(images: [id: bytes])

        let data = try await LoadNoteImageDataUseCase(repository: repository)(id)

        #expect(data == bytes)
    }

    @Test("given a missing image when loading its data then throws not found")
    func loadMissingThrowsNotFound() async {
        let repository = FakeNoteImageRepository()

        await #expect(throws: NoteImageError.notFound) {
            try await LoadNoteImageDataUseCase(repository: repository)(NoteImageID())
        }
    }

    @Test("given an unreadable stored image when loading its data then throws unreadable")
    func loadPropagatesUnreadable() async {
        let id = NoteImageID()
        let repository = FakeNoteImageRepository(images: [id: bytes], readFailure: .unreadable)

        await #expect(throws: NoteImageError.unreadable) {
            try await LoadNoteImageDataUseCase(repository: repository)(id)
        }
    }

    // MARK: - PurgeUnusedNoteImagesUseCase (D-24)

    @Test("given stored images used by several notes and orphans when purging then deletes only the orphans")
    func purgeKeepsImagesOfAllNotes() async throws {
        let inFirst = NoteImage.fixture()
        let inSecond = NoteImage.fixture()
        let orphan = NoteImageID()
        let notes = FakeNoteRepository(notes: [
            .fixture(blocks: [.image(inFirst)]),
            .fixture(blocks: [.text("a"), .image(inSecond)]),
            .fixture(blocks: [.text("sin imágenes")]),
        ])
        let images = FakeNoteImageRepository(images: [inFirst.id: bytes, inSecond.id: bytes, orphan: bytes])

        try await PurgeUnusedNoteImagesUseCase(notes: notes, images: images, drafts: FakeNoteDraftRepository())()

        #expect(images.deletedBatches == [[orphan]])
        #expect(images.currentIDs == [inFirst.id, inSecond.id])
    }

    @Test("given no saved notes when purging then deletes every stored image")
    func purgeWithoutNotesDeletesAll() async throws {
        let stored: Set<NoteImageID> = [NoteImageID(), NoteImageID()]
        let images = FakeNoteImageRepository(images: Dictionary(uniqueKeysWithValues: stored.map { ($0, bytes) }))

        try await PurgeUnusedNoteImagesUseCase(
            notes: FakeNoteRepository(), images: images, drafts: FakeNoteDraftRepository())()

        #expect(images.deletedBatches == [stored])
        #expect(images.currentIDs.isEmpty)
    }

    @Test("given every stored image is used when purging then does not call delete")
    func purgeWithoutOrphansDoesNotDelete() async throws {
        let image = NoteImage.fixture()
        let notes = FakeNoteRepository(notes: [.fixture(blocks: [.image(image)])])
        let images = FakeNoteImageRepository(images: [image.id: bytes], deleteFailure: .storageUnavailable)

        try await PurgeUnusedNoteImagesUseCase(notes: notes, images: images, drafts: FakeNoteDraftRepository())()

        #expect(images.deletedBatches.isEmpty)
    }

    @Test("given the notes stream yields a failure when purging then throws it and deletes nothing")
    func purgeWithNotesFailureDeletesNothing() async {
        let notes = FakeNoteRepository(readFailure: .corruptedData)
        let images = FakeNoteImageRepository(images: [NoteImageID(): bytes])

        await #expect(throws: AppError.corruptedData) {
            try await PurgeUnusedNoteImagesUseCase(notes: notes, images: images, drafts: FakeNoteDraftRepository())()
        }
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs.count == 1)
    }

    @Test("given listing stored images fails when purging then throws it and deletes nothing")
    func purgeWithStoredIDsFailureThrows() async {
        let images = FakeNoteImageRepository(images: [NoteImageID(): bytes], storedIDsFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await PurgeUnusedNoteImagesUseCase(
                notes: FakeNoteRepository(), images: images, drafts: FakeNoteDraftRepository())()
        }
        #expect(images.deletedBatches.isEmpty)
    }

    @Test("given deleting the orphans fails when purging then throws its error")
    func purgeWithDeleteFailureThrows() async {
        let images = FakeNoteImageRepository(images: [NoteImageID(): bytes], deleteFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await PurgeUnusedNoteImagesUseCase(
                notes: FakeNoteRepository(), images: images, drafts: FakeNoteDraftRepository())()
        }
    }

    // MARK: - PurgeUnusedNoteImagesUseCase y la papelera (spec 014, D-16)

    @Test("given images used only by notes in the trash when purging then keeps them and deletes the orphans")
    func purgeKeepsImagesOfTrash() async throws {
        let inNote = NoteImage.fixture()
        let inTrash = NoteImage.fixture()
        let orphan = NoteImageID()
        let notes = FakeNoteRepository(
            notes: [.fixture(blocks: [.image(inNote)])],
            trash: [.fixture(.fixture(blocks: [.text("a"), .image(inTrash)]))])
        let images = FakeNoteImageRepository(images: [inNote.id: bytes, inTrash.id: bytes, orphan: bytes])

        try await PurgeUnusedNoteImagesUseCase(notes: notes, images: images, drafts: FakeNoteDraftRepository())()

        #expect(images.deletedBatches == [[orphan]])
        #expect(images.currentIDs == [inNote.id, inTrash.id])
    }

    @Test("given the trash cannot be read when purging then throws it and deletes nothing")
    func purgeWithTrashFailureDeletesNothing() async {
        let notes = FakeNoteRepository(trashReadFailure: .corruptedData)
        let images = FakeNoteImageRepository(images: [NoteImageID(): bytes])

        await #expect(throws: AppError.corruptedData) {
            try await PurgeUnusedNoteImagesUseCase(notes: notes, images: images, drafts: FakeNoteDraftRepository())()
        }
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs.count == 1)
    }

    @Test("given only the second read of the trash fails when purging then throws it and deletes nothing")
    func purgeWithSecondTrashReadFailureDeletesNothing() async {
        let notes = FakeNoteRepository(scriptedTrashReads: [.success([]), .failure(.storageUnavailable)])
        let images = FakeNoteImageRepository(images: [NoteImageID(): bytes])

        await #expect(throws: AppError.storageUnavailable) {
            try await PurgeUnusedNoteImagesUseCase(notes: notes, images: images, drafts: FakeNoteDraftRepository())()
        }
        #expect(images.deletedBatches.isEmpty)
    }

    @Test(
        "given a note deleted or restored between reads when purging then keeps its images",
        arguments: [true, false]
    )
    func purgeKeepsImagesOfNoteMovedMeanwhile(isDeletedMeanwhile: Bool) async throws {
        let image = NoteImage.fixture()
        let moved: [TrashedNote] = [.fixture(.fixture(blocks: [.image(image)]))]
        // La lectura de las notas no la ve en ningún caso: solo aparece en una de las dos de la papelera.
        let notes = FakeNoteRepository(
            scriptedTrashReads: isDeletedMeanwhile
                ? [.success([]), .success(moved)] : [.success(moved), .success([])])
        let images = FakeNoteImageRepository(images: [image.id: bytes])

        try await PurgeUnusedNoteImagesUseCase(notes: notes, images: images, drafts: FakeNoteDraftRepository())()

        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs == [image.id])
    }

    // MARK: - PurgeUnusedNoteImagesUseCase y los cambios sin guardar (spec 016, CL-20, plan D-15)

    @Test("given images used only by unsaved changes when purging then keeps them and deletes the orphans")
    func purgeKeepsImagesOfDrafts() async throws {
        let inFirst = NoteImage.fixture()
        let inSecond = NoteImage.fixture()
        let orphan = NoteImageID()
        let images = FakeNoteImageRepository(images: [inFirst.id: bytes, inSecond.id: bytes, orphan: bytes])
        let drafts = FakeNoteDraftRepository([
            NoteDraft(isNew: true, blocks: [.image(inFirst)], color: .yellow),
            NoteDraft(isNew: false, blocks: [.text("a"), .image(inSecond)], color: .yellow),
        ])

        try await PurgeUnusedNoteImagesUseCase(notes: FakeNoteRepository(), images: images, drafts: drafts)()

        #expect(images.deletedBatches == [[orphan]])
        #expect(images.currentIDs == [inFirst.id, inSecond.id])
    }

    @Test("given the unsaved changes cannot be read when purging then throws it and deletes nothing")
    func purgeWithDraftsFailureDeletesNothing() async {
        let images = FakeNoteImageRepository(images: [NoteImageID(): bytes])
        let drafts = FakeNoteDraftRepository(readFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await PurgeUnusedNoteImagesUseCase(notes: FakeNoteRepository(), images: images, drafts: drafts)()
        }
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs.count == 1)
    }

    @Test("given the images of only some unsaved changes can be known when purging then throws and deletes nothing")
    func purgeWithUnreadableDraftDeletesNothing() async {
        let images = FakeNoteImageRepository(images: [NoteImageID(): bytes])
        // `drafts()` no fallaría: se saltaría el que no se puede leer.
        let drafts = FakeNoteDraftRepository(
            [NoteDraft(isNew: true, title: "Legible", color: .yellow)], imageIDsFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await PurgeUnusedNoteImagesUseCase(notes: FakeNoteRepository(), images: images, drafts: drafts)()
        }
        #expect(drafts.calls == [.readImageIDs])
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs.count == 1)
    }

    @Test("given unsaved changes saved to a note while they are read when purging then keeps their images")
    func purgeReadsDraftsBeforeNotes() async throws {
        let image = NoteImage.fixture()
        let notes = FakeNoteRepository()
        let images = FakeNoteImageRepository(images: [image.id: bytes])
        // El borrador ya no está cuando se lee: su imagen solo aparece si las notas se leen después.
        let drafts = FakeNoteDraftRepository(onRead: {
            await #expect(throws: Never.self) { try await notes.save([.fixture(blocks: [.image(image)])]) }
        })

        try await PurgeUnusedNoteImagesUseCase(notes: notes, images: images, drafts: drafts)()

        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs == [image.id])
    }

    @Test("given an image added while the unsaved changes are read when purging then keeps it")
    func purgeListsImagesBeforeDrafts() async throws {
        let orphan = NoteImageID()
        let added = NoteImage.fixture()
        let images = FakeNoteImageRepository(images: [orphan: bytes], importResult: added)
        let drafts = FakeNoteDraftRepository(onRead: { [bytes] in
            await #expect(throws: Never.self) { _ = try await images.importImage(bytes) }
        })

        try await PurgeUnusedNoteImagesUseCase(notes: FakeNoteRepository(), images: images, drafts: drafts)()

        #expect(images.deletedBatches == [[orphan]])
        #expect(images.currentIDs == [added.id])
    }
}
