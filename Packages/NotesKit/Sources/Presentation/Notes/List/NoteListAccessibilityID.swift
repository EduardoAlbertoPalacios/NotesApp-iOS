import Domain

/// Identificadores para las pruebas de UI.
enum NoteListAccessibilityID {
    static let screen = "noteList.screen"
    static let counter = "noteList.counter"
    static let settingsButton = "noteList.settingsButton"
    static let searchField = "noteList.searchField"
    static let searchClearButton = "noteList.searchClearButton"
    static let noResults = "noteList.noResults"
    static let emptyCategory = "noteList.emptyCategory"
    static let filterAll = "noteList.filter.all"
    static let filterWork = "noteList.filter.work"
    static let filterPersonal = "noteList.filter.personal"
    /// Opción del selector de vista: `noteList.viewOption.grid` o `noteList.viewOption.list` (spec 012).
    static func viewOption(_ mode: NotesViewMode) -> String { "noteList.viewOption.\(mode.rawValue)" }
    static let sortButton = "noteList.sortButton"
    static let grid = "noteList.grid"
    static let card = "noteList.card"
    static let loading = "noteList.loading"
    static let error = "noteList.error"
    static let retryButton = "noteList.retryButton"
    static let newNoteButton = "noteList.newNoteButton"
    static let emptyState = "noteList.emptyState"
    static let undoBanner = "noteList.undoBanner"
    static let undoButton = "noteList.undoButton"
}
