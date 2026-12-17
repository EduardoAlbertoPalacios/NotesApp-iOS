import Common
import Domain
import Foundation
import Testing
@testable import Presentation

/// Archivos de imagen al eliminar una nota de forma definitiva y limpieza al arrancar
/// (spec 010, RF-47, RF-48; plan D-24).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteListViewModelImageTests {
    private let clock = ManualClock()
    private let imageID = NoteImageID()

    private func makeViewModel(
        repository: FakeNoteRepository = FakeNoteRepository(finishesStreams: true),
        images: FakeNoteImageRepository = FakeNoteImageRepository(),
        settings: FakeSettingsRepository = FakeSettingsRepository(hasSeededSampleNotes: true)
    ) -> NoteListViewModel {
        NoteListViewModel(
            observeNotes: ObserveNotesUseCase(repository: repository),
            seedSampleNotes: SeedSampleNotesUseCase(
                notes: repository,
                settings: settings,
                dateProvider: FixedDateProvider()
            ),
            restoreNote: RestoreNoteUseCase(repository: repository),
            deleteNoteImages: DeleteNoteImagesUseCase(repository: images),
            imagePurge: NoteImagePurge(purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase(notes: repository, images: images)),
            getNotesViewMode: GetNotesViewModeUseCase(settings: settings),
            setNotesViewMode: SetNotesViewModeUseCase(settings: settings),
            observeNotesViewMode: ObserveNotesViewModeUseCase(settings: settings),
            clock: clock
        )
    }

    private func noteWithImage(_ id: NoteImageID? = nil) -> Note {
        .fixture(
            title: "Pizarra",
            blocks: [.text("Antes"), .image(.fixture(id: id ?? imageID)), .text("Después")]
        )
    }

    private func imagesStoring(_ ids: NoteImageID...) -> FakeNoteImageRepository {
        FakeNoteImageRepository(images: Dictionary(uniqueKeysWithValues: ids.map { ($0, Data.imageFixture) }))
    }

    /// Espera a que la caducidad del aviso esté dormida en el reloj antes de avanzarlo.
    private func waitForBannerTimeout() async {
        await waitUntil { clock.sleeperCount == 1 }
    }

    /// Muestra el aviso de la eliminación de `note` y espera a que su caducidad esté programada.
    private func showDeletedBanner(of note: Note, in viewModel: NoteListViewModel) async {
        viewModel.send(.noteDeleted(NoteDeletion(note: note)))
        await waitForBannerTimeout()
    }

    // MARK: - Eliminación definitiva (RF-48)

    @Test("given deleted note with an image when banner expires then deletes its image files")
    func bannerExpiryDeletesImages() async {
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(images: images)
        await showDeletedBanner(of: noteWithImage(), in: viewModel)

        clock.advance(by: NoteListViewModel.bannerDuration)
        await waitUntil { !images.deletedBatches.isEmpty }

        #expect(viewModel.state.banner == nil)
        #expect(images.deletedBatches == [[imageID]])
        #expect(images.currentIDs.isEmpty)
    }

    @Test("given deleted note with an image when banner has not expired yet then keeps its image files")
    func bannerNotExpiredKeepsImages() async {
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(images: images)
        await showDeletedBanner(of: noteWithImage(), in: viewModel)

        clock.advance(by: .milliseconds(4_900))
        await yieldMany()

        #expect(images.deletedBatches.isEmpty)
    }

    @Test("given deleted note with several images when banner expires then deletes all of them in one call")
    func bannerExpiryDeletesAllImages() async {
        let second = NoteImageID()
        let images = imagesStoring(imageID, second)
        let viewModel = makeViewModel(images: images)
        let note = Note.fixture(blocks: [.image(.fixture(id: imageID)), .text(""), .image(.fixture(id: second))])
        await showDeletedBanner(of: note, in: viewModel)

        clock.advance(by: NoteListViewModel.bannerDuration)
        await waitUntil { !images.deletedBatches.isEmpty }

        #expect(images.deletedBatches == [[imageID, second]])
    }

    @Test("given deleted note with an image when new note tapped then deletes its image files")
    func newNoteTappedDeletesImages() async {
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(images: images)
        await showDeletedBanner(of: noteWithImage(), in: viewModel)

        viewModel.send(.newNoteTapped)
        await waitUntil { !images.deletedBatches.isEmpty }

        #expect(images.deletedBatches == [[imageID]])
    }

    @Test("given deleted note with an image when another note tapped then deletes its image files")
    func noteTappedDeletesImages() async {
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(images: images)
        await showDeletedBanner(of: noteWithImage(), in: viewModel)

        viewModel.send(.noteTapped(.fixture(title: "Otra")))
        await waitUntil { !images.deletedBatches.isEmpty }

        #expect(images.deletedBatches == [[imageID]])
    }

    @Test("given deleted note with an image when settings tapped then deletes its image files")
    func settingsTappedDeletesImages() async {
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(images: images)
        await showDeletedBanner(of: noteWithImage(), in: viewModel)

        viewModel.send(.settingsTapped)
        await waitUntil { !images.deletedBatches.isEmpty }

        #expect(images.deletedBatches == [[imageID]])
    }

    @Test("given deleted note with an image when app moves to background then deletes its image files")
    func movedToBackgroundDeletesImages() async {
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(images: images)
        await showDeletedBanner(of: noteWithImage(), in: viewModel)

        viewModel.send(.movedToBackground)
        await waitUntil { !images.deletedBatches.isEmpty }

        #expect(images.deletedBatches == [[imageID]])
    }

    @Test("given deleted note with an image when another deletion replaces the banner then deletes only its images")
    func replacedBannerDeletesPreviousImages() async {
        let otherImageID = NoteImageID()
        let images = imagesStoring(imageID, otherImageID)
        let viewModel = makeViewModel(images: images)
        let second = noteWithImage(otherImageID)
        await showDeletedBanner(of: noteWithImage(), in: viewModel)

        viewModel.send(.noteDeleted(NoteDeletion(note: second)))
        await waitUntil { !images.deletedBatches.isEmpty }

        #expect(viewModel.state.banner == .deleted(second))
        #expect(images.deletedBatches == [[imageID]])
        #expect(images.currentIDs == [otherImageID])
    }

    // MARK: - Recuperar con "Deshacer" (RF-47)

    @Test("given deleted note with an image when undo tapped then keeps its image files and restores the note")
    func undoKeepsImages() async {
        let repository = FakeNoteRepository(finishesStreams: true)
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(repository: repository, images: images)
        let note = noteWithImage()
        await showDeletedBanner(of: note, in: viewModel)

        viewModel.send(.undoTapped)
        await waitUntil { repository.saveCallCount == 1 }
        clock.advance(by: NoteListViewModel.bannerDuration)
        await yieldMany()

        #expect(repository.notes == [note])
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs == [imageID])
    }

    @Test("given restored note with an image when another screen opens then its image files are not deleted")
    func undoThenOpeningScreenKeepsImages() async {
        let repository = FakeNoteRepository(finishesStreams: true)
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(repository: repository, images: images)
        await showDeletedBanner(of: noteWithImage(), in: viewModel)
        viewModel.send(.undoTapped)
        await waitUntil { repository.saveCallCount == 1 }

        viewModel.send(.newNoteTapped)
        viewModel.send(.movedToBackground)
        await yieldMany()

        #expect(images.deletedBatches.isEmpty)
    }

    // MARK: - Sin imágenes

    @Test("given deleted note without images when banner expires then the image repository is not called")
    func noteWithoutImagesDoesNotDelete() async {
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(images: images)
        await showDeletedBanner(of: .fixture(blocks: [.text("Solo texto")]), in: viewModel)

        clock.advance(by: NoteListViewModel.bannerDuration)
        await yieldMany()

        #expect(viewModel.state.banner == nil)
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs == [imageID])
    }

    // MARK: - Fallos (plan D-24)

    @Test("given image deletion fails when banner expires then state is the same as without the failure")
    func deletionFailureDoesNotChangeState() async {
        let note = Note.fixture(title: "Guardada")
        let failing = FakeNoteImageRepository(images: [imageID: .imageFixture], deleteFailure: .storageUnavailable)
        let failingViewModel = makeViewModel(
            repository: FakeNoteRepository(notes: [note], finishesStreams: true),
            images: failing
        )
        await failingViewModel.start()
        let expected = failingViewModel.state
        await showDeletedBanner(of: noteWithImage(), in: failingViewModel)

        clock.advance(by: NoteListViewModel.bannerDuration)
        await waitUntil { failingViewModel.state.banner == nil }
        await yieldMany()

        #expect(failingViewModel.state == expected)
        #expect(failing.currentIDs == [imageID])
    }

    // MARK: - Limpieza al arrancar (plan D-24)

    @Test("given stored images when starting then purge keeps the images of saved notes and deletes the rest")
    func startPurgesUnusedImages() async {
        let orphan = NoteImageID()
        let note = noteWithImage()
        let images = imagesStoring(imageID, orphan)
        let viewModel = makeViewModel(
            repository: FakeNoteRepository(notes: [note], finishesStreams: true),
            images: images
        )

        await viewModel.start()

        #expect(images.currentIDs == [imageID])
        #expect(images.deletedBatches == [[orphan]])
        #expect(viewModel.state.notes == [note])
    }

    @Test("given sample notes not seeded yet when starting then purge runs after seeding and before observing")
    func startPurgesAfterSeedingAndBeforeObserving() async {
        let repository = FakeNoteRepository(finishesStreams: true)
        let images = imagesStoring(imageID)
        images.holdStoredIDs()
        let viewModel = makeViewModel(
            repository: repository,
            images: images,
            settings: FakeSettingsRepository(hasSeededSampleNotes: false)
        )

        let start = Task { await viewModel.start() }
        await waitUntil { images.heldStoredIDsCount == 1 }

        #expect(!repository.notes.isEmpty)
        #expect(viewModel.state.isLoading)
        #expect(viewModel.state.notes.isEmpty)

        images.releaseStoredIDs()
        await start.value

        #expect(viewModel.state.isLoading == false)
        #expect(viewModel.state.notes.count == repository.notes.count)
        #expect(images.deletedBatches == [[imageID]])
    }

    @Test("given list already started when starting again then purge does not run a second time")
    func secondStartDoesNotPurge() async {
        let images = imagesStoring()
        let viewModel = makeViewModel(images: images)
        await viewModel.start()

        await viewModel.start()

        #expect(images.storedIDsCallCount == 1)
    }

    @Test("given an image orphaned after the first start when retrying then it is not purged")
    func retryDoesNotPurgeNewOrphans() async throws {
        let images = FakeNoteImageRepository(importResult: .fixture(id: imageID))
        let viewModel = makeViewModel(images: images)
        await viewModel.start()
        _ = try await images.importImage(.imageFixture)

        viewModel.send(.retryTapped)
        await viewModel.start()

        #expect(images.currentIDs == [imageID])
        #expect(images.deletedBatches.isEmpty)
    }

    @Test("given purge fails listing images when starting then notes load normally")
    func purgeListingFailureDoesNotChangeState() async {
        let note = Note.fixture(title: "Guardada")
        let images = FakeNoteImageRepository(images: [imageID: .imageFixture], storedIDsFailure: .storageUnavailable)
        let viewModel = makeViewModel(
            repository: FakeNoteRepository(notes: [note], finishesStreams: true),
            images: images
        )

        await viewModel.start()

        #expect(viewModel.state == NoteListState(isLoading: false, notes: [note]))
        #expect(images.currentIDs == [imageID])
    }

    @Test("given purge fails deleting images when starting then notes load normally")
    func purgeDeletionFailureDoesNotChangeState() async {
        let note = Note.fixture(title: "Guardada")
        let images = FakeNoteImageRepository(images: [imageID: .imageFixture], deleteFailure: .storageUnavailable)
        let viewModel = makeViewModel(
            repository: FakeNoteRepository(notes: [note], finishesStreams: true),
            images: images
        )

        await viewModel.start()

        #expect(viewModel.state == NoteListState(isLoading: false, notes: [note]))
        #expect(images.currentIDs == [imageID])
    }
}
