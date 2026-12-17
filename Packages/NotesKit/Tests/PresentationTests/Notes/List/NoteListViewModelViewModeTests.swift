import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Vista "Cuadrícula" o "Lista" en "Mis notas" (spec 012, RF-3 a RF-5, RF-14, RF-33 a RF-44).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteListViewModelViewModeTests {
    private let pinned = Note.fixture(
        title: "Plan trimestral", blocks: [.text("Objetivos")], category: .work, isPinned: true,
        updatedAt: Date.fixture.addingTimeInterval(-300), sequence: 0)
    private let meeting = Note.fixture(
        title: "Reunión de equipo", blocks: [.text("Revisar objetivos")], category: .work, sequence: 1)
    private let groceries = Note.fixture(
        title: "La compra", blocks: [.text("Leche y pan")], updatedAt: Date.fixture.addingTimeInterval(-20),
        sequence: 2)

    private func makeSettings(_ mode: NotesViewMode? = .grid, fails: Bool = false) -> FakeSettingsRepository {
        FakeSettingsRepository(hasSeededSampleNotes: true, notesViewMode: mode, failsNotesViewWrites: fails)
    }

    private func makeViewModel(
        repository: FakeNoteRepository = FakeNoteRepository(finishesStreams: true),
        settings: FakeSettingsRepository
    ) -> NoteListViewModel {
        let images = FakeNoteImageRepository()
        return NoteListViewModel(
            observeNotes: ObserveNotesUseCase(repository: repository),
            seedSampleNotes: SeedSampleNotesUseCase(
                notes: repository,
                settings: settings,
                dateProvider: FixedDateProvider()
            ),
            restoreNote: RestoreNoteUseCase(repository: repository),
            deleteNoteImages: DeleteNoteImagesUseCase(repository: images),
            imagePurge: NoteImagePurge(
                purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase(notes: repository, images: images)),
            getNotesViewMode: GetNotesViewModeUseCase(settings: settings),
            setNotesViewMode: SetNotesViewModeUseCase(settings: settings),
            observeNotesViewMode: ObserveNotesViewModeUseCase(settings: settings),
            clock: ManualClock()
        )
    }

    // MARK: - Vista inicial (RF-40, RF-41)

    @Test("given a stored view when created then starts in it before loading", arguments: NotesViewMode.allCases)
    func startsInStoredView(mode: NotesViewMode) {
        let settings = makeSettings(mode)
        let viewModel = makeViewModel(settings: settings)

        #expect(viewModel.state == NoteListState(viewMode: mode))
        #expect(settings.setNotesViewModeCalls.isEmpty)
    }

    @Test("given no stored view when created then starts in grid without storing it")
    func startsInGridWithoutStoredView() {
        let settings = makeSettings(nil)
        let viewModel = makeViewModel(settings: settings)

        #expect(viewModel.state.viewMode == .grid)
        #expect(settings.setNotesViewModeCalls.isEmpty)
    }

    // MARK: - Cambiar (RF-3, RF-4, RF-39)

    @Test("given grid when list tapped then shows list and stores it once")
    func otherViewIsAppliedAndStored() {
        let settings = makeSettings()
        let viewModel = makeViewModel(settings: settings)

        viewModel.send(.viewModeTapped(.list))

        #expect(viewModel.state.viewMode == .list)
        #expect(viewModel.state.isViewSaveErrorPresented == false)
        #expect(settings.setNotesViewModeCalls == [.list])
        #expect(settings.notesViewMode == .list)
    }

    @Test("given a current view when the same one is tapped then nothing changes", arguments: NotesViewMode.allCases)
    func sameViewIsNotStored(mode: NotesViewMode) {
        let settings = makeSettings(mode)
        let viewModel = makeViewModel(settings: settings)
        let initial = viewModel.state

        viewModel.send(.viewModeTapped(mode))

        #expect(viewModel.state == initial)
        #expect(settings.setNotesViewModeCalls.isEmpty)
    }

    @Test("given several changes in a row while observing when they settle then the last one is current and stored")
    func lastChangeWins() async {
        let settings = makeSettings()
        let viewModel = makeViewModel(settings: settings)
        let observing = Task { await viewModel.observeViewMode() }
        await waitUntil { settings.notesViewModeSubscriberCount == 1 }

        viewModel.send(.viewModeTapped(.list))
        viewModel.send(.viewModeTapped(.grid))
        viewModel.send(.viewModeTapped(.list))
        await yieldMany()

        #expect(viewModel.state.viewMode == .list)
        #expect(settings.setNotesViewModeCalls == [.list, .grid, .list])
        observing.cancel()
        await observing.value
    }

    // MARK: - Lo que se conserva (RF-33 a RF-36, RF-38)

    @Test("given filter, search and undo banner when the view changes then only the view changes")
    func changingViewKeepsEverythingElse() async {
        let repository = FakeNoteRepository(notes: [groceries, meeting, pinned], finishesStreams: true)
        let viewModel = makeViewModel(repository: repository, settings: makeSettings())
        await viewModel.start()
        viewModel.send(.filterTapped(.work))
        viewModel.send(.searchTextChanged("objetivos"))
        viewModel.send(.noteDeleted(NoteDeletion(note: groceries)))
        let stored = repository.notes
        var expected = viewModel.state
        expected.viewMode = .list

        viewModel.send(.viewModeTapped(.list))

        #expect(viewModel.state == expected)
        #expect(viewModel.state.selectedCategory == .work)
        #expect(viewModel.state.searchText == "objetivos")
        #expect(viewModel.state.results == [pinned, meeting])
        #expect(viewModel.state.notes == [pinned, meeting, groceries])
        #expect(viewModel.state.banner == .deleted(groceries))
        #expect(repository.notes == stored)
        #expect(repository.saveCallCount == 0)
    }

    @Test("given the list view when searching then results show in the same order and the view stays")
    func searchingKeepsListView() async {
        let repository = FakeNoteRepository(notes: [groceries, meeting, pinned], finishesStreams: true)
        let viewModel = makeViewModel(repository: repository, settings: makeSettings(.list))
        await viewModel.start()

        viewModel.send(.searchTextChanged("objetivos"))

        #expect(viewModel.state.viewMode == .list)
        #expect(viewModel.state.visibleNotes == [pinned, meeting])
    }

    // MARK: - Siempre habilitado (RF-5)

    @Test("given notes still loading when list tapped then changes the view and keeps loading")
    func changesWhileLoading() {
        let settings = makeSettings()
        let viewModel = makeViewModel(settings: settings)

        viewModel.send(.viewModeTapped(.list))

        #expect(viewModel.state == NoteListState(isLoading: true, viewMode: .list))
        #expect(settings.setNotesViewModeCalls == [.list])
    }

    @Test("given a load error when list tapped then changes the view and keeps the error")
    func changesWithLoadError() async {
        let settings = makeSettings()
        let repository = FakeNoteRepository(readFailure: .storageUnavailable, finishesStreams: true)
        let viewModel = makeViewModel(repository: repository, settings: settings)
        await viewModel.start()

        viewModel.send(.viewModeTapped(.list))

        #expect(viewModel.state.viewMode == .list)
        #expect(viewModel.state.loadError == .loadFailed)
        #expect(settings.setNotesViewModeCalls == [.list])
    }

    @Test("given no notes when list tapped then changes the view and stays empty")
    func changesWithoutNotes() async {
        let settings = makeSettings()
        let viewModel = makeViewModel(settings: settings)
        await viewModel.start()

        viewModel.send(.viewModeTapped(.list))

        #expect(viewModel.state.viewMode == .list)
        #expect(viewModel.state.isEmpty)
        #expect(settings.setNotesViewModeCalls == [.list])
    }

    // MARK: - Fallo al guardar (RF-43, RF-44)

    @Test("given storing fails when list tapped then the view changes and the alert shows")
    func saveFailureKeepsViewAndShowsAlert() {
        let settings = makeSettings(fails: true)
        let viewModel = makeViewModel(settings: settings)

        viewModel.send(.viewModeTapped(.list))

        #expect(viewModel.state.viewMode == .list)
        #expect(viewModel.state.isViewSaveErrorPresented)
        #expect(settings.setNotesViewModeCalls == [.list])
    }

    @Test("given the save error alert when dismissed then hides it and keeps the chosen view")
    func saveErrorDismissedHidesAlert() {
        let viewModel = makeViewModel(settings: makeSettings(fails: true))
        viewModel.send(.viewModeTapped(.list))

        viewModel.send(.viewSaveErrorDismissed)

        #expect(viewModel.state.isViewSaveErrorPresented == false)
        #expect(viewModel.state.viewMode == .list)
    }

    // MARK: - Cambios desde "Ajustes" u otra ventana (RF-14)

    @Test("given the view observed when it changes elsewhere then the state follows without storing it again")
    func observingFollowsExternalChanges() async throws {
        let settings = makeSettings()
        let viewModel = makeViewModel(settings: settings)
        let observing = Task { await viewModel.observeViewMode() }
        await waitUntil { settings.notesViewModeSubscriberCount == 1 }

        try settings.setNotesViewMode(.list)
        await waitUntil { viewModel.state.viewMode == .list }

        #expect(viewModel.state.viewMode == .list)
        #expect(settings.setNotesViewModeCalls == [.list])
        observing.cancel()
        await observing.value
    }

    @Test("given the view changed while not observed when observing again then receives the current one")
    func observingAgainReceivesCurrentView() async throws {
        let settings = makeSettings()
        let viewModel = makeViewModel(settings: settings)
        let first = Task { await viewModel.observeViewMode() }
        await waitUntil { settings.notesViewModeSubscriberCount == 1 }
        first.cancel()
        await first.value
        await waitUntil { settings.notesViewModeSubscriberCount == 0 }
        try settings.setNotesViewMode(.list)
        await yieldMany()
        #expect(viewModel.state.viewMode == .grid)

        let second = Task { await viewModel.observeViewMode() }
        await waitUntil { viewModel.state.viewMode == .list }

        try settings.setNotesViewMode(.grid)
        await waitUntil { viewModel.state.viewMode == .grid }

        #expect(viewModel.state.viewMode == .grid)
        second.cancel()
        await second.value
    }
}
