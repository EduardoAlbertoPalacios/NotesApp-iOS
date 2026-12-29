import Common
import Domain
import Foundation
import Testing
@testable import Presentation

/// Las imágenes de una nota eliminada siguen guardadas mientras está en la papelera (spec 014, RF-7, RF-11)
/// y limpieza al arrancar (spec 010, plan D-24).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteListViewModelImageTests {
    /// Lo que oculta el aviso sin tocar "Deshacer".
    enum BannerHiding: CaseIterable {
        case expiry, noteTapped, newNoteTapped, settingsTapped, movedToBackground, anotherDeletion
    }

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
            imagePurge: NoteImagePurge(purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase(notes: repository, images: images, drafts: FakeNoteDraftRepository())),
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

    // MARK: - Ocultar el aviso (spec 014, RF-7, RF-11)

    @Test(
        "given deleted note with images when the banner is hidden then the note stays in the trash with its images",
        arguments: BannerHiding.allCases
    )
    func hidingBannerKeepsNoteAndImages(hiding: BannerHiding) async {
        let second = NoteImageID()
        let trashed = TrashedNote.fixture(
            .fixture(blocks: [.image(.fixture(id: imageID)), .text(""), .image(.fixture(id: second))]))
        let another = Note.fixture(title: "Otra")
        let repository = FakeNoteRepository(finishesStreams: true, trash: [trashed])
        let images = imagesStoring(imageID, second)
        let viewModel = makeViewModel(repository: repository, images: images)
        await showDeletedBanner(of: trashed.note, in: viewModel)

        switch hiding {
        case .expiry: clock.advance(by: NoteListViewModel.bannerDuration)
        case .noteTapped: viewModel.send(.noteTapped(another))
        case .newNoteTapped: viewModel.send(.newNoteTapped)
        case .settingsTapped: viewModel.send(.settingsTapped)
        case .movedToBackground: viewModel.send(.movedToBackground)
        case .anotherDeletion: viewModel.send(.noteDeleted(NoteDeletion(note: another)))
        }
        await waitUntil { viewModel.state.banner != .deleted(trashed.note) }
        await yieldMany()

        #expect(viewModel.state.banner == (hiding == .anotherDeletion ? .deleted(another) : nil))
        #expect(repository.trash == [trashed])
        #expect(repository.operations.isEmpty)
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs == [imageID, second])
    }

    // MARK: - "Deshacer" (spec 010, RF-47; spec 014, RF-13, RF-14)

    @Test("given deleted note with an image when undo tapped then keeps its image files and restores the note")
    func undoKeepsImages() async {
        let note = noteWithImage()
        let repository = FakeNoteRepository(finishesStreams: true, trash: [.fixture(note)])
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(repository: repository, images: images)
        await showDeletedBanner(of: note, in: viewModel)

        viewModel.send(.undoTapped)
        await waitUntil { !repository.operations.isEmpty }
        viewModel.send(.newNoteTapped)
        viewModel.send(.movedToBackground)
        await yieldMany()

        #expect(repository.notes == [note])
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs == [imageID])
    }

    @Test("given undo fails when the restore failed banner is hidden then the note stays in the trash with its images")
    func failedUndoKeepsImages() async {
        let trashed = TrashedNote.fixture(noteWithImage())
        let repository = FakeNoteRepository(
            finishesStreams: true, trash: [trashed], restoreFailure: .storageUnavailable)
        let images = imagesStoring(imageID)
        let viewModel = makeViewModel(repository: repository, images: images)
        await showDeletedBanner(of: trashed.note, in: viewModel)
        viewModel.send(.undoTapped)
        await waitUntil { viewModel.state.banner == .restoreFailed }

        viewModel.send(.movedToBackground)
        await yieldMany()

        #expect(viewModel.state.banner == nil)
        #expect(repository.trash == [trashed])
        #expect(images.deletedBatches.isEmpty)
        #expect(images.currentIDs == [imageID])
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

    @Test("given images used only by a note in the trash when starting then purge keeps them")
    func startKeepsImagesOfTrash() async {
        let orphan = NoteImageID()
        let images = imagesStoring(imageID, orphan)
        let viewModel = makeViewModel(
            repository: FakeNoteRepository(finishesStreams: true, trash: [.fixture(noteWithImage())]),
            images: images
        )

        await viewModel.start()

        #expect(images.currentIDs == [imageID])
        #expect(images.deletedBatches == [[orphan]])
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
