import Domain
import Testing
@testable import Presentation

/// `isEmpty` decide si "Mis notas" muestra el estado vacío (spec 003, RF-24); los derivados de búsqueda,
/// qué muestra la cuadrícula y el buscador (spec 004, RF-4, RF-18, RF-19, RF-32 a RF-36); los del filtro,
/// las notas de la categoría, sus mensajes y si los filtros se usan (spec 009, CL-1, CL-2, CL-9, CL-13).
struct NoteListStateTests {
    @Test("given still loading without notes when checking isEmpty then is false")
    func loadingIsNotEmpty() {
        let state = NoteListState(isLoading: true, notes: [], loadError: nil)

        #expect(state.isEmpty == false)
    }

    @Test("given load error without notes when checking isEmpty then is false")
    func loadErrorIsNotEmpty() {
        let state = NoteListState(isLoading: false, notes: [], loadError: .loadFailed)

        #expect(state.isEmpty == false)
    }

    @Test("given loaded notes when checking isEmpty then is false")
    func withNotesIsNotEmpty() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], loadError: nil)

        #expect(state.isEmpty == false)
    }

    @Test("given loaded without notes nor error when checking isEmpty then is true")
    func loadedWithoutNotesIsEmpty() {
        let state = NoteListState(isLoading: false, notes: [], loadError: nil)

        #expect(state.isEmpty)
    }

    @Test("given loaded without notes and a deleted banner when checking isEmpty then is still true")
    func emptyWithBannerIsEmpty() {
        let state = NoteListState(isLoading: false, notes: [], loadError: nil, banner: .deleted(.fixture()))

        #expect(state.isEmpty)
    }

    // MARK: - Búsqueda (spec 004)

    @Test("given empty search text when checking isSearching then is false")
    func emptyTextIsNotSearching() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], searchText: "")

        #expect(state.isSearching == false)
    }

    @Test("given search text with only spaces when checking isSearching then is false")
    func whitespaceTextIsNotSearching() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], searchText: "   ")

        #expect(state.isSearching == false)
    }

    @Test("given search text with words and outer spaces when checking isSearching then is true")
    func textWithWordsIsSearching() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], searchText: "  reu ")

        #expect(state.isSearching)
    }

    @Test("given not searching when reading visibleNotes then returns all notes")
    func visibleNotesWithoutSearchAreAllNotes() {
        let notes = [Note.fixture(title: "Una"), Note.fixture(title: "Otra")]
        let state = NoteListState(isLoading: false, notes: notes, searchText: "  ")

        #expect(state.visibleNotes == notes)
    }

    @Test("given searching when reading visibleNotes then returns the results")
    func visibleNotesWhileSearchingAreResults() {
        let match = Note.fixture(title: "Una")
        let state = NoteListState(isLoading: false, notes: [match, .fixture(title: "Otra")], searchText: "una", results: [match])

        #expect(state.visibleNotes == [match])
    }

    @Test("given searching without results when reading visibleNotes then is empty")
    func visibleNotesWithoutResultsIsEmpty() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], searchText: "xyz", results: [])

        #expect(state.visibleNotes.isEmpty)
    }

    @Test("given still loading even with notes when checking isSearchEnabled then is false")
    func loadingDisablesSearch() {
        let state = NoteListState(isLoading: true, notes: [.fixture()])

        #expect(state.isSearchEnabled == false)
    }

    @Test("given load error when checking isSearchEnabled then is false")
    func loadErrorDisablesSearch() {
        let state = NoteListState(isLoading: false, notes: [], loadError: .loadFailed)

        #expect(state.isSearchEnabled == false)
    }

    @Test("given loaded without notes when checking isSearchEnabled then is false")
    func noNotesDisablesSearch() {
        let state = NoteListState(isLoading: false, notes: [])

        #expect(state.isSearchEnabled == false)
    }

    @Test("given loaded with notes when checking isSearchEnabled then is true")
    func notesEnableSearch() {
        let state = NoteListState(isLoading: false, notes: [.fixture()])

        #expect(state.isSearchEnabled)
    }

    @Test("given searching with notes and no results when checking hasNoResults then is true and isEmpty is false")
    func searchWithoutMatchesHasNoResults() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], searchText: "xyz", results: [])

        #expect(state.hasNoResults)
        #expect(state.isEmpty == false)
    }

    @Test("given searching with results when checking hasNoResults then is false")
    func searchWithMatchesHasResults() {
        let match = Note.fixture()
        let state = NoteListState(isLoading: false, notes: [match], searchText: "tít", results: [match])

        #expect(state.hasNoResults == false)
    }

    @Test("given not searching when checking hasNoResults then is false")
    func noSearchHasNoNoResultsMessage() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], searchText: "  ", results: [])

        #expect(state.hasNoResults == false)
    }

    @Test("given searching without notes when checking hasNoResults then is false")
    func searchWithoutNotesHasNoNoResultsMessage() {
        let state = NoteListState(isLoading: false, notes: [], searchText: "xyz", results: [])

        #expect(state.hasNoResults == false)
    }

    @Test("given searching while loading when checking hasNoResults then is false")
    func searchWhileLoadingHasNoNoResultsMessage() {
        let state = NoteListState(isLoading: true, notes: [.fixture()], searchText: "xyz", results: [])

        #expect(state.hasNoResults == false)
    }

    @Test("given searching with load error when checking hasNoResults then is false")
    func searchWithLoadErrorHasNoNoResultsMessage() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], loadError: .loadFailed, searchText: "xyz", results: [])

        #expect(state.hasNoResults == false)
    }

    // MARK: - Filtro por categoría (spec 009)

    @Test("given all selected when reading notesInFilter and visibleNotes then returns all notes")
    func allFilterShowsAllNotes() {
        let notes = [Note.fixture(title: "Una", category: .work), Note.fixture(title: "Otra")]
        let state = NoteListState(isLoading: false, notes: notes, selectedCategory: nil, categoryNotes: [])

        #expect(state.notesInFilter == notes)
        #expect(state.visibleNotes == notes)
    }

    @Test("given a category selected without search when reading visible notes then returns the category notes")
    func categoryFilterShowsCategoryNotes() {
        let work = Note.fixture(title: "Una", category: .work)
        let state = NoteListState(
            isLoading: false,
            notes: [work, .fixture(title: "Otra")],
            selectedCategory: .work,
            categoryNotes: [work]
        )

        #expect(state.notesInFilter == [work])
        #expect(state.visibleNotes == [work])
    }

    @Test("given a category selected and searching when reading visibleNotes then returns the results")
    func categoryFilterWhileSearchingShowsResults() {
        let work = Note.fixture(title: "Una", category: .work)
        let other = Note.fixture(title: "Unas más", category: .work)
        let state = NoteListState(
            isLoading: false,
            notes: [work, other],
            searchText: "unas",
            results: [other],
            selectedCategory: .work,
            categoryNotes: [work, other]
        )

        #expect(state.visibleNotes == [other])
    }

    @Test("given still loading even with notes when checking areFiltersEnabled then is false")
    func loadingDisablesFilters() {
        let state = NoteListState(isLoading: true, notes: [.fixture()])

        #expect(state.areFiltersEnabled == false)
    }

    @Test("given load error when checking areFiltersEnabled then is false")
    func loadErrorDisablesFilters() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], loadError: .loadFailed)

        #expect(state.areFiltersEnabled == false)
    }

    @Test("given loaded without notes when checking areFiltersEnabled then is false")
    func noNotesDisablesFilters() {
        let state = NoteListState(isLoading: false, notes: [])

        #expect(state.areFiltersEnabled == false)
    }

    @Test("given loaded with one note when checking areFiltersEnabled then is true")
    func oneNoteEnablesFilters() {
        let state = NoteListState(isLoading: false, notes: [.fixture()])

        #expect(state.areFiltersEnabled)
    }

    @Test("given a category without notes and other notes when checking isCategoryEmpty then is true, isEmpty false")
    func emptyCategoryWithOtherNotes() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], selectedCategory: .personal, categoryNotes: [])

        #expect(state.isCategoryEmpty)
        #expect(state.isEmpty == false)
        #expect(state.hasNoResults == false)
    }

    @Test("given a category with notes when checking isCategoryEmpty then is false")
    func categoryWithNotesIsNotEmpty() {
        let work = Note.fixture(category: .work)
        let state = NoteListState(isLoading: false, notes: [work], selectedCategory: .work, categoryNotes: [work])

        #expect(state.isCategoryEmpty == false)
    }

    @Test("given all selected when checking isCategoryEmpty then is false")
    func allIsNeverCategoryEmpty() {
        let state = NoteListState(isLoading: false, notes: [.fixture()], selectedCategory: nil, categoryNotes: [])

        #expect(state.isCategoryEmpty == false)
    }

    @Test("given no notes with a category selected when checking messages then isEmpty wins over isCategoryEmpty")
    func emptyStateWinsOverEmptyCategory() {
        let state = NoteListState(isLoading: false, notes: [], selectedCategory: .work, categoryNotes: [])

        #expect(state.isEmpty)
        #expect(state.isCategoryEmpty == false)
    }

    @Test("given an empty category and a search without results when checking messages then hasNoResults wins")
    func noResultsWinsOverEmptyCategory() {
        let state = NoteListState(
            isLoading: false,
            notes: [.fixture()],
            searchText: "xyz",
            results: [],
            selectedCategory: .work,
            categoryNotes: []
        )

        #expect(state.hasNoResults)
        #expect(state.isCategoryEmpty == false)
    }

    @Test("given an empty category while loading when checking isCategoryEmpty then is false")
    func loadingIsNotCategoryEmpty() {
        let state = NoteListState(isLoading: true, notes: [.fixture()], selectedCategory: .work, categoryNotes: [])

        #expect(state.isCategoryEmpty == false)
    }

    @Test("given an empty category with load error when checking isCategoryEmpty then is false")
    func loadErrorIsNotCategoryEmpty() {
        let state = NoteListState(
            isLoading: false,
            notes: [.fixture()],
            loadError: .loadFailed,
            selectedCategory: .work,
            categoryNotes: []
        )

        #expect(state.isCategoryEmpty == false)
    }
}
