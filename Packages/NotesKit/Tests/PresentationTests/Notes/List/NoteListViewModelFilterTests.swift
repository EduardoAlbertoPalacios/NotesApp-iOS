import Common
import Domain
import Foundation
import Testing
@testable import Presentation

/// Filtro por categoría en "Mis notas" y su anuncio a VoiceOver (spec 009, RF-3 a RF-28, RF-32 a RF-43,
/// RF-48 a RF-50 y RF-52).
/// Para comprobar que no hay anuncio se envía "Nueva nota": si su efecto es el siguiente, no había nada antes.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteListViewModelFilterTests {
    private let clock = ManualClock()

    private let workPinned = Note.fixture(
        title: "Plan trimestral",
        blocks: [.text("Objetivos")],
        category: .work,
        isPinned: true,
        updatedAt: Date.fixture.addingTimeInterval(-300),
        sequence: 0
    )
    private let workMeeting = Note.fixture(
        title: "Reunión de equipo",
        blocks: [.text("Revisar objetivos")],
        category: .work,
        updatedAt: .fixture,
        sequence: 1
    )
    private let personalMeeting = Note.fixture(
        title: "Reunión de vecinos",
        blocks: [.text("Portal")],
        category: .personal,
        updatedAt: Date.fixture.addingTimeInterval(-10),
        sequence: 2
    )
    private let groceries = Note.fixture(
        title: "La compra",
        blocks: [.text("Leche y pan")],
        category: nil,
        updatedAt: Date.fixture.addingTimeInterval(-20),
        sequence: 3
    )

    /// En el orden de "Mis notas": fijadas primero y después de la última editada a la más antigua.
    private var allNotes: [Note] { [workPinned, workMeeting, personalMeeting, groceries] }

    /// Las mismas notas desordenadas, como podrían llegar del repositorio.
    private var unsortedNotes: [Note] { [groceries, workMeeting, personalMeeting, workPinned] }

    private func makeViewModel(
        repository: FakeNoteRepository,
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
            imagePurge: NoteImagePurge(purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase(notes: repository, images: FakeNoteImageRepository(), drafts: FakeNoteDraftRepository())),
            getNotesViewMode: GetNotesViewModeUseCase(settings: settings),
            setNotesViewMode: SetNotesViewModeUseCase(settings: settings),
            observeNotesViewMode: ObserveNotesViewModeUseCase(settings: settings),
            clock: clock
        )
    }

    /// View model con `notes` ya cargadas y un stream que termina.
    private func makeLoadedViewModel(notes: [Note]? = nil) async -> NoteListViewModel {
        let repository = FakeNoteRepository(notes: notes ?? unsortedNotes, finishesStreams: true)
        let viewModel = makeViewModel(repository: repository)
        await viewModel.start()
        return viewModel
    }

    /// Arranca la observación con un stream que sigue abierto; hay que cancelar la tarea al terminar.
    private func startObserving(_ viewModel: NoteListViewModel) async -> Task<Void, Never> {
        let observation = Task { await viewModel.start() }
        await waitUntil { !viewModel.state.isLoading }
        return observation
    }

    private func stop(_ observation: Task<Void, Never>) async {
        observation.cancel()
        await observation.value
    }

    private func waitForSleepers(_ count: Int = 1) async {
        await waitUntil { clock.sleeperCount == count }
    }

    // MARK: - Estado inicial (RF-37)

    @Test("given a new view model when reading the state then all is selected and filters are disabled")
    func initialStateSelectsAll() {
        let viewModel = makeViewModel(repository: FakeNoteRepository(notes: allNotes))

        #expect(viewModel.state.selectedCategory == nil)
        #expect(viewModel.state.categoryNotes.isEmpty)
        #expect(viewModel.state.areFiltersEnabled == false)
    }

    // MARK: - Notas de cada filtro (RF-8 a RF-12, CL-12)

    @Test("given loaded notes when all is selected then every note is visible, with or without category, in order")
    func allShowsEveryNote() async {
        let viewModel = await makeLoadedViewModel()

        #expect(viewModel.state.selectedCategory == nil)
        #expect(viewModel.state.notesInFilter == allNotes)
        #expect(viewModel.state.visibleNotes == allNotes)
    }

    @Test("given loaded notes when work tapped then only work notes are visible with the pinned one first")
    func workShowsOnlyWorkNotesPinnedFirst() async {
        let viewModel = await makeLoadedViewModel()

        viewModel.send(.filterTapped(.work))

        #expect(viewModel.state.selectedCategory == .work)
        #expect(viewModel.state.categoryNotes == [workPinned, workMeeting])
        #expect(viewModel.state.visibleNotes == [workPinned, workMeeting])
    }

    @Test("given loaded notes when personal tapped then only personal notes are visible")
    func personalShowsOnlyPersonalNotes() async {
        let viewModel = await makeLoadedViewModel()

        viewModel.send(.filterTapped(.personal))

        #expect(viewModel.state.selectedCategory == .personal)
        #expect(viewModel.state.visibleNotes == [personalMeeting])
    }

    @Test("given a category selected when all tapped then every note is visible again in order")
    func backToAllShowsEveryNote() async {
        let viewModel = await makeLoadedViewModel()
        viewModel.send(.filterTapped(.work))

        viewModel.send(.filterTapped(nil))

        #expect(viewModel.state.selectedCategory == nil)
        #expect(viewModel.state.visibleNotes == allNotes)
    }

    @Test("given notes without category when a category is selected then they are not visible")
    func uncategorizedNotesOnlyInAll() async {
        let viewModel = await makeLoadedViewModel()

        viewModel.send(.filterTapped(.work))
        let inWork = viewModel.state.visibleNotes
        viewModel.send(.filterTapped(.personal))
        let inPersonal = viewModel.state.visibleNotes

        #expect(inWork.contains(groceries) == false)
        #expect(inPersonal.contains(groceries) == false)
    }

    // MARK: - Contador (RF-13 a RF-16)

    @Test("given a category with notes when selected then notesInFilter counts only its notes")
    func counterCountsCategoryNotes() async {
        let viewModel = await makeLoadedViewModel()

        viewModel.send(.filterTapped(.work))

        #expect(viewModel.state.notesInFilter.count == 2)
    }

    @Test("given a category without notes when selected then notesInFilter count is zero")
    func counterIsZeroForEmptyCategory() async {
        let viewModel = await makeLoadedViewModel(notes: [workMeeting, groceries])

        viewModel.send(.filterTapped(.personal))

        #expect(viewModel.state.notesInFilter.count == 0)
    }

    // MARK: - Categoría sin notas (RF-17 a RF-19, CL-1, CL-2)

    @Test("given notes but none of the category when it is selected then shows empty category, not the empty state")
    func emptyCategoryWithOtherNotes() async {
        let viewModel = await makeLoadedViewModel(notes: [workMeeting, groceries])

        viewModel.send(.filterTapped(.personal))

        #expect(viewModel.state.isCategoryEmpty)
        #expect(viewModel.state.isEmpty == false)
        #expect(viewModel.state.hasNoResults == false)
        #expect(viewModel.state.visibleNotes.isEmpty)
    }

    @Test("given only the uncategorized sample notes when work tapped then shows empty category with zero notes")
    func sampleNotesLeaveCategoriesEmpty() async {
        let repository = FakeNoteRepository(finishesStreams: true)
        let viewModel = makeViewModel(repository: repository, settings: FakeSettingsRepository())
        await viewModel.start()
        #expect(viewModel.state.notes.isEmpty == false)

        viewModel.send(.filterTapped(.work))

        #expect(viewModel.state.selectedCategory == .work)
        #expect(viewModel.state.isCategoryEmpty)
        #expect(viewModel.state.notesInFilter.count == 0)
    }

    @Test("given no notes at all when loaded then shows the empty state and never the empty category state")
    func noNotesShowsEmptyState() async {
        let viewModel = await makeLoadedViewModel(notes: [])

        viewModel.send(.filterTapped(.work))

        #expect(viewModel.state.isEmpty)
        #expect(viewModel.state.isCategoryEmpty == false)
        #expect(viewModel.state.selectedCategory == nil)
    }

    // MARK: - Combinación con la búsqueda (RF-20 a RF-25, CL-8 a CL-10)

    @Test("given a category selected when typing a search then results are the category notes that match")
    func searchWithinCategory() async {
        let viewModel = await makeLoadedViewModel()
        viewModel.send(.filterTapped(.work))

        viewModel.send(.searchTextChanged("reu"))

        #expect(viewModel.state.results == [workMeeting])
        #expect(viewModel.state.visibleNotes == [workMeeting])
    }

    @Test("given an active search when changing filters several times then text is kept and results follow the last")
    func changingFilterKeepsTextAndRecomputes() async {
        let viewModel = await makeLoadedViewModel()
        viewModel.send(.searchTextChanged("reu"))
        #expect(viewModel.state.results == [workMeeting, personalMeeting])

        viewModel.send(.filterTapped(.work))
        #expect(viewModel.state.results == [workMeeting])

        viewModel.send(.filterTapped(.personal))
        #expect(viewModel.state.results == [personalMeeting])

        viewModel.send(.filterTapped(nil))
        #expect(viewModel.state.results == [workMeeting, personalMeeting])
        #expect(viewModel.state.searchText == "reu")
    }

    @Test("given a category and a search matching only another category then shows no results, not empty category")
    func searchWithoutMatchesInCategory() async {
        let viewModel = await makeLoadedViewModel()
        viewModel.send(.filterTapped(.personal))

        viewModel.send(.searchTextChanged("plan"))

        #expect(viewModel.state.results.isEmpty)
        #expect(viewModel.state.hasNoResults)
        #expect(viewModel.state.isCategoryEmpty == false)
    }

    @Test("given an empty category and an active search when checking messages then the search message wins")
    func searchMessageWinsOverEmptyCategory() async {
        let viewModel = await makeLoadedViewModel(notes: [workMeeting, groceries])
        viewModel.send(.filterTapped(.personal))

        viewModel.send(.searchTextChanged("reu"))

        #expect(viewModel.state.hasNoResults)
        #expect(viewModel.state.isCategoryEmpty == false)
        #expect(viewModel.state.isEmpty == false)
    }

    @Test("given a category and an active search when clear search tapped then the filter is kept with all its notes")
    func clearingSearchKeepsFilter() async {
        let viewModel = await makeLoadedViewModel()
        viewModel.send(.filterTapped(.work))
        viewModel.send(.searchTextChanged("reu"))

        viewModel.send(.clearSearchTapped)

        #expect(viewModel.state.selectedCategory == .work)
        #expect(viewModel.state.results.isEmpty)
        #expect(viewModel.state.visibleNotes == [workPinned, workMeeting])
    }

    @Test("given a category and an active search when text is emptied then the filter is kept")
    func emptyingTextKeepsFilter() async {
        let viewModel = await makeLoadedViewModel()
        viewModel.send(.filterTapped(.personal))
        viewModel.send(.searchTextChanged("reu"))

        viewModel.send(.searchTextChanged(""))

        #expect(viewModel.state.selectedCategory == .personal)
        #expect(viewModel.state.visibleNotes == [personalMeeting])
    }

    // MARK: - Filtro seleccionado o deshabilitado (RF-5, RF-42, CL-15)

    @Test("given all selected when all tapped again then nothing changes and nothing is announced")
    func tappingSelectedAllDoesNothing() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        let before = viewModel.state

        viewModel.send(.filterTapped(nil))

        #expect(viewModel.state == before)
        viewModel.send(.newNoteTapped)
        #expect(await effects.next() == .open(.newNote(category: nil)))
    }

    @Test("given work selected when work tapped again then nothing changes and nothing is announced")
    func tappingSelectedCategoryDoesNothing() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.filterTapped(.work))
        #expect(await effects.next() == .announce(.notes(2)))
        let before = viewModel.state

        viewModel.send(.filterTapped(.work))

        #expect(viewModel.state == before)
        viewModel.send(.newNoteTapped)
        #expect(await effects.next() == .open(.newNote(category: .work)))
    }

    @Test("given a pending search announcement when the selected filter is tapped then it still arrives")
    func tappingSelectedFilterKeepsPendingAnnouncement() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.searchTextChanged("reu"))
        await waitForSleepers()

        viewModel.send(.filterTapped(nil))
        clock.advance(by: NoteListViewModel.announcementDelay)

        #expect(await effects.next() == .announce(.results(2)))
    }

    @Test("given notes still loading when a filter is tapped then nothing changes and nothing is announced")
    func tappingFilterWhileLoadingDoesNothing() async {
        let viewModel = makeViewModel(repository: FakeNoteRepository(notes: allNotes, finishesStreams: true))
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.filterTapped(.work))

        #expect(viewModel.state.selectedCategory == nil)
        viewModel.send(.newNoteTapped)
        #expect(await effects.next() == .open(.newNote(category: nil)))
        await viewModel.start()
        #expect(viewModel.state.selectedCategory == nil)
        #expect(viewModel.state.visibleNotes == allNotes)
    }

    @Test("given load failed when a filter is tapped then nothing changes and nothing is announced")
    func tappingFilterWithLoadErrorDoesNothing() async {
        let repository = FakeNoteRepository(notes: allNotes, readFailure: .storageUnavailable, finishesStreams: true)
        let viewModel = makeViewModel(repository: repository)
        await viewModel.start()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.filterTapped(.personal))

        #expect(viewModel.state.selectedCategory == nil)
        #expect(viewModel.state.categoryNotes.isEmpty)
        viewModel.send(.newNoteTapped)
        #expect(await effects.next() == .open(.newNote(category: nil)))
    }

    @Test("given no notes when a filter is tapped then nothing changes and nothing is announced")
    func tappingFilterWithoutNotesDoesNothing() async {
        let viewModel = await makeLoadedViewModel(notes: [])
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.filterTapped(.work))

        #expect(viewModel.state.selectedCategory == nil)
        viewModel.send(.newNoteTapped)
        #expect(await effects.next() == .open(.newNote(category: nil)))
    }

    // MARK: - Filtros habilitados (RF-39 a RF-41, RF-43, CL-13)

    @Test("given notes still loading when checking areFiltersEnabled then is false")
    func filtersDisabledWhileLoading() {
        let viewModel = makeViewModel(repository: FakeNoteRepository(notes: allNotes))

        #expect(viewModel.state.isLoading)
        #expect(viewModel.state.areFiltersEnabled == false)
    }

    @Test("given load failed when retry succeeds then filters go from disabled to enabled with all selected")
    func filtersEnabledAfterSuccessfulRetry() async {
        let repository = FakeNoteRepository(notes: allNotes, readFailure: .storageUnavailable, finishesStreams: true)
        let viewModel = makeViewModel(repository: repository)
        await viewModel.start()
        #expect(viewModel.state.areFiltersEnabled == false)

        repository.failReads(with: nil)
        viewModel.send(.retryTapped)
        await viewModel.start()

        #expect(viewModel.state.areFiltersEnabled)
        #expect(viewModel.state.selectedCategory == nil)
    }

    @Test("given no notes when the first note arrives then filters become enabled")
    func filtersEnabledWhenFirstNoteArrives() async throws {
        let repository = FakeNoteRepository()
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        #expect(viewModel.state.areFiltersEnabled == false)

        try await repository.save([workMeeting])
        await waitUntil { viewModel.state.notes.count == 1 }

        #expect(viewModel.state.areFiltersEnabled)
        await stop(observation)
    }

    // MARK: - Recalcular con las notas nuevas del stream (RF-33 a RF-36, CL-3, CL-4, CL-6)

    @Test("given work selected when a work note is edited to personal then it leaves the work notes")
    func editedCategoryLeavesFilter() async throws {
        let repository = FakeNoteRepository(notes: allNotes)
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.work))
        var edited = workMeeting
        edited.category = .personal

        try await repository.save([edited])
        await waitUntil { viewModel.state.notes.contains(edited) }

        #expect(viewModel.state.selectedCategory == .work)
        #expect(viewModel.state.visibleNotes == [workPinned])
        #expect(viewModel.state.notesInFilter.count == 1)
        await stop(observation)
    }

    @Test("given work selected when a work note is created then it joins the work notes in order")
    func createdWorkNoteJoinsFilter() async throws {
        let repository = FakeNoteRepository(notes: allNotes)
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.work))
        let created = Note.fixture(
            title: "Informe",
            blocks: [],
            category: .work,
            updatedAt: Date.fixture.addingTimeInterval(60),
            sequence: 4
        )

        try await repository.save([created])
        await waitUntil { viewModel.state.notes.count == 5 }

        #expect(viewModel.state.visibleNotes == [workPinned, created, workMeeting])
        await stop(observation)
    }

    @Test("given work selected when a personal note is created then work notes are unchanged")
    func createdPersonalNoteStaysOut() async throws {
        let repository = FakeNoteRepository(notes: allNotes)
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.work))
        let created = Note.fixture(title: "Cumpleaños", blocks: [], category: .personal, sequence: 4)

        try await repository.save([created])
        await waitUntil { viewModel.state.notes.count == 5 }

        #expect(viewModel.state.visibleNotes == [workPinned, workMeeting])
        await stop(observation)
    }

    @Test("given personal selected when its only note is deleted then shows the empty category and keeps the filter")
    func deletingLastCategoryNoteShowsEmptyCategory() async throws {
        let repository = FakeNoteRepository(notes: allNotes)
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.personal))

        try await repository.moveToTrash(personalMeeting, at: .fixture)
        await waitUntil { viewModel.state.notes.count == 3 }

        #expect(viewModel.state.selectedCategory == .personal)
        #expect(viewModel.state.isCategoryEmpty)
        #expect(viewModel.state.notesInFilter.count == 0)
        await stop(observation)
    }

    @Test("given personal selected and its only note deleted when undo tapped then the note returns to the filter")
    func undoRestoresNoteIntoFilter() async throws {
        let repository = FakeNoteRepository(notes: allNotes)
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.personal))
        try await repository.moveToTrash(personalMeeting, at: .fixture)
        await waitUntil { viewModel.state.notes.count == 3 }
        viewModel.send(.noteDeleted(NoteDeletion(note: personalMeeting)))

        viewModel.send(.undoTapped)
        await waitUntil { viewModel.state.notes.count == 4 }

        #expect(viewModel.state.visibleNotes == [personalMeeting])
        #expect(viewModel.state.isCategoryEmpty == false)
        await stop(observation)
    }

    @Test("given work selected and a deleted personal note when undo tapped then work notes are unchanged")
    func undoRestoresNoteOutsideFilter() async throws {
        let repository = FakeNoteRepository(notes: allNotes)
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.work))
        try await repository.moveToTrash(personalMeeting, at: .fixture)
        await waitUntil { viewModel.state.notes.count == 3 }
        viewModel.send(.noteDeleted(NoteDeletion(note: personalMeeting)))

        viewModel.send(.undoTapped)
        await waitUntil { viewModel.state.notes.count == 4 }

        #expect(viewModel.state.visibleNotes == [workPinned, workMeeting])
        await stop(observation)
    }

    @Test("given work selected and an active search when a matching work note arrives then it joins the results")
    func newNoteRecomputesSearchWithinFilter() async throws {
        let repository = FakeNoteRepository(notes: allNotes)
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.work))
        viewModel.send(.searchTextChanged("reu"))
        let workReview = Note.fixture(title: "Reunión de cierre", blocks: [], category: .work, sequence: 4)
        let personalReview = Note.fixture(title: "Reunión de padres", blocks: [], category: .personal, sequence: 5)

        try await repository.save([workReview, personalReview])
        await waitUntil { viewModel.state.notes.count == 6 }

        #expect(viewModel.state.results == [workMeeting, workReview])
        await stop(observation)
    }

    // MARK: - Quedarse sin notas (RF-52, CL-7)

    @Test("given work selected when the last note is deleted then the filter returns to all and filters are disabled")
    func deletingLastNoteResetsFilter() async throws {
        let repository = FakeNoteRepository(notes: [workMeeting])
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.work))

        try await repository.moveToTrash(workMeeting, at: .fixture)
        await waitUntil { viewModel.state.notes.isEmpty }

        #expect(viewModel.state.selectedCategory == nil)
        #expect(viewModel.state.categoryNotes.isEmpty)
        #expect(viewModel.state.areFiltersEnabled == false)
        #expect(viewModel.state.isEmpty)
        #expect(viewModel.state.isCategoryEmpty == false)
        await stop(observation)
    }

    @Test("given the last note deleted with work selected when undo tapped then filters are enabled with all selected")
    func undoAfterLastNoteKeepsAll() async throws {
        let repository = FakeNoteRepository(notes: [workMeeting])
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        viewModel.send(.filterTapped(.work))
        try await repository.moveToTrash(workMeeting, at: .fixture)
        await waitUntil { viewModel.state.notes.isEmpty }
        viewModel.send(.noteDeleted(NoteDeletion(note: workMeeting)))

        viewModel.send(.undoTapped)
        await waitUntil { viewModel.state.notes.count == 1 }

        #expect(viewModel.state.areFiltersEnabled)
        #expect(viewModel.state.selectedCategory == nil)
        #expect(viewModel.state.visibleNotes == [workMeeting])
        await stop(observation)
    }

    @Test("given the last note deleted with work selected when new note tapped then the editor opens without category")
    func newNoteAfterLastNoteHasNoCategory() async throws {
        let repository = FakeNoteRepository(notes: [workMeeting])
        let viewModel = makeViewModel(repository: repository)
        let observation = await startObserving(viewModel)
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.filterTapped(.work))
        #expect(await effects.next() == .announce(.notes(1)))
        try await repository.moveToTrash(workMeeting, at: .fixture)
        await waitUntil { viewModel.state.notes.isEmpty }

        viewModel.send(.newNoteTapped)

        #expect(await effects.next() == .open(.newNote(category: nil)))
        await stop(observation)
    }

    // MARK: - Nueva nota (RF-26 a RF-28)

    @Test("given all selected when new note tapped then the editor opens without category")
    func newNoteWithAll() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.newNoteTapped)

        #expect(await effects.next() == .open(.newNote(category: nil)))
    }

    @Test(
        "given a category selected when new note tapped then the editor opens with that category",
        arguments: [NoteCategory.work, NoteCategory.personal]
    )
    func newNoteWithCategory(_ category: NoteCategory) async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.filterTapped(category))
        _ = await effects.next()

        viewModel.send(.newNoteTapped)

        #expect(await effects.next() == .open(.newNote(category: category)))
    }

    @Test("given a category selected and back to all when new note tapped then the editor opens without category")
    func newNoteAfterReturningToAll() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.filterTapped(.work))
        viewModel.send(.filterTapped(nil))
        _ = await effects.next()
        _ = await effects.next()

        viewModel.send(.newNoteTapped)

        #expect(await effects.next() == .open(.newNote(category: nil)))
    }

    // MARK: - Anuncio a VoiceOver (RF-48 a RF-50)

    @Test("given an empty search when changing filters then each change announces the visible notes count at once")
    func announcesNotesCount() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.filterTapped(.work))
        #expect(await effects.next() == .announce(.notes(2)))

        viewModel.send(.filterTapped(.personal))
        #expect(await effects.next() == .announce(.notes(1)))

        viewModel.send(.filterTapped(nil))
        #expect(await effects.next() == .announce(.notes(4)))
    }

    @Test("given an empty search when changing to a category without notes then announces the empty category message")
    func announcesEmptyCategory() async {
        let viewModel = await makeLoadedViewModel(notes: [workMeeting, groceries])
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.filterTapped(.personal))

        #expect(await effects.next() == .announce(.emptyCategory(.personal)))
    }

    @Test("given an active search with matches when changing filter then announces the results count at once")
    func announcesResultsCount() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.searchTextChanged("reu"))
        await waitForSleepers()
        clock.advance(by: NoteListViewModel.announcementDelay)
        #expect(await effects.next() == .announce(.results(2)))

        viewModel.send(.filterTapped(.work))

        #expect(await effects.next() == .announce(.results(1)))
    }

    @Test("given a search without matches in the new filter when changing filter then announces no matches trimmed")
    func announcesNoMatches() async {
        let viewModel = await makeLoadedViewModel(notes: [workMeeting, groceries])
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.searchTextChanged("  reu "))
        await waitForSleepers()
        clock.advance(by: NoteListViewModel.announcementDelay)
        #expect(await effects.next() == .announce(.results(1)))

        viewModel.send(.filterTapped(.personal))

        #expect(await effects.next() == .announce(.noMatches("reu")))
    }

    @Test("given a pending search announcement when the filter changes before 1 s then only the filter one is emitted")
    func filterChangeCancelsPendingSearchAnnouncement() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.searchTextChanged("reu"))
        await waitForSleepers()
        clock.advance(by: .milliseconds(500))

        viewModel.send(.filterTapped(.work))

        #expect(await effects.next() == .announce(.results(1)))
        await waitForSleepers(0)
        clock.advance(by: NoteListViewModel.announcementDelay)
        await yieldMany()
        viewModel.send(.newNoteTapped)
        #expect(await effects.next() == .open(.newNote(category: .work)))
    }

    @Test("given a filter selected when typing a search then after 1 s announces only the filter results")
    func searchAnnouncementWithinFilter() async {
        let viewModel = await makeLoadedViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.filterTapped(.personal))
        #expect(await effects.next() == .announce(.notes(1)))

        viewModel.send(.searchTextChanged("reu"))
        await waitForSleepers()
        clock.advance(by: NoteListViewModel.announcementDelay)

        #expect(await effects.next() == .announce(.results(1)))
    }

    // MARK: - Re-suscripción a efectos

    @Test("given first effects subscription cancelled when resubscribing then new stream gets the filter announcement")
    func filterAnnouncementSurvivesResubscription() async {
        let viewModel = await makeLoadedViewModel()
        let firstStream = viewModel.effects()
        let firstConsumer = Task {
            var effects = firstStream.makeAsyncIterator()
            return await effects.next()
        }
        firstConsumer.cancel()
        #expect(await firstConsumer.value == nil)
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.filterTapped(.work))

        #expect(await effects.next() == .announce(.notes(2)))
    }
}
