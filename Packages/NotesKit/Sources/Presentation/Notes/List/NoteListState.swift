import Domain

struct NoteListState: Equatable, Sendable {
    var isLoading = true
    /// Todas las notas, ordenadas; con búsqueda, la cuadrícula muestra `results` (spec 004).
    var notes: [Note] = []
    var loadError: NoteListError?
    /// Aviso inferior tras eliminar una nota (spec 003, RF-10 y RF-30).
    var banner: NoteListBanner?
    /// Texto del buscador, tal como lo escribió el usuario (spec 004).
    var searchText = ""
    /// Notas del filtro que coinciden con `searchText`, en el orden de `notes` (spec 004, RF-1, RF-14; spec 009, RF-20).
    var results: [Note] = []
    /// Filtro seleccionado: `nil` es "Todas" (spec 009, D-1). Empieza en "Todas" y no se restaura (RF-37, RF-38).
    var selectedCategory: NoteCategory?
    /// Notas de `selectedCategory`, en el orden de `notes`. Solo se usa con una categoría seleccionada (spec 009, D-2).
    var categoryNotes: [Note] = []
    /// Cómo se ven las notas: no cambia cuáles ni su orden (spec 012, RF-33 a RF-38).
    var viewMode = NotesViewMode.grid
    /// Alerta "No se pudo guardar la vista" (spec 012, RF-44). Va en el estado y no como efecto
    /// para que no se pierda si la pantalla deja de estar visible.
    var isViewSaveErrorPresented = false

    /// Notas del filtro seleccionado: todas con "Todas" y las de la categoría si no (spec 009, RF-8 a RF-11).
    var notesInFilter: [Note] { selectedCategory == nil ? notes : categoryNotes }

    /// Sin notas que mostrar: estado vacío (spec 003, RF-24).
    var isEmpty: Bool { !isLoading && loadError == nil && notes.isEmpty }

    /// Hay palabras que buscar: vacío o solo espacios no cuenta como búsqueda (spec 004, RF-4).
    var isSearching: Bool { !NoteSearch.words(in: searchText).isEmpty }

    /// Lo que muestra la cuadrícula.
    var visibleNotes: [Note] { isSearching ? results : notesInFilter }

    /// El buscador solo se usa con las notas cargadas, sin error y con al menos una (RF-32, RF-35, RF-36).
    var isSearchEnabled: Bool { !isLoading && loadError == nil && !notes.isEmpty }

    /// Se busca, hay notas y ninguna coincide: mensaje de sin resultados (RF-18, RF-19).
    var hasNoResults: Bool { isSearching && !isLoading && loadError == nil && !notes.isEmpty && results.isEmpty }

    /// Los filtros se usan con las notas cargadas, sin error y con al menos una (spec 009, RF-39 a RF-41).
    var areFiltersEnabled: Bool { !isLoading && loadError == nil && !notes.isEmpty }

    /// Sin búsqueda, hay notas pero ninguna de la categoría seleccionada (spec 009, RF-17 a RF-19, RF-25).
    var isCategoryEmpty: Bool {
        selectedCategory != nil && !isSearching && !isLoading && loadError == nil && !notes.isEmpty
            && categoryNotes.isEmpty
    }
}

enum NoteListError: Equatable, Sendable {
    case loadFailed
}

enum NoteListBanner: Equatable, Sendable {
    /// "Nota eliminada" con "Deshacer"; contiene la copia para recuperarla.
    case deleted(Note)
    /// "No se pudo recuperar la nota".
    case restoreFailed
}
