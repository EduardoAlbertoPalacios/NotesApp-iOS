import Domain

enum NoteListIntent: Equatable, Sendable {
    case retryTapped
    /// Botón "Nueva nota" (spec 002, RF-1).
    case newNoteTapped
    /// Tarjeta de una nota (spec 002, RF-4).
    case noteTapped(Note)
    /// Se eliminó una nota en el editor (spec 003, RF-10).
    case noteDeleted(NoteDeletion)
    /// Botón "Deshacer" del aviso (spec 003, RF-15, RF-16).
    case undoTapped
    /// VoiceOver se activó o desactivó; con VoiceOver el aviso no caduca (spec 003, RF-12, RF-13).
    case voiceOverChanged(Bool)
    /// La app pasó a segundo plano (spec 003, RF-22).
    case movedToBackground
    /// El texto del buscador cambió, por el usuario o al restaurarlo (spec 004, RF-1, RF-3, RF-30).
    case searchTextChanged(String)
    /// Botón de borrar del buscador (spec 004, RF-21, RF-22).
    case clearSearchTapped
    /// Uno de los filtros "Todas" (`nil`), "Trabajo" o "Personal" (spec 009, RF-3 a RF-5).
    case filterTapped(NoteCategory?)
    /// Botón de ajustes (spec 005, RF-1). No toca la búsqueda, que sigue al volver (RF-3).
    case settingsTapped
    /// Opción del selector de vista (spec 012, RF-3, RF-4).
    case viewModeTapped(NotesViewMode)
    /// "Aceptar" de la alerta de fallo al guardar la vista (spec 012, RF-44).
    case viewSaveErrorDismissed
}
