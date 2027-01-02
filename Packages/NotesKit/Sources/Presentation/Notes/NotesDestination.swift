import Domain

/// Pantallas a las que se navega desde "Mis notas" y "Ajustes" (specs 002, 005 y 014). `NotesApp` las mantiene
/// en el `path` de su `NavigationStack` y crea la vista de cada una.
public enum NotesDestination: Hashable, Sendable {
    /// Editor de una nota nueva, desde "Nueva nota", con la categoría del filtro seleccionado
    /// (`nil` con "Todas"; spec 009, RF-26 a RF-28).
    case newNote(category: NoteCategory?)
    /// Editor de una nota existente, desde su tarjeta.
    case note(Note)
    /// Editor con los cambios sin guardar con los que se cerró la app (spec 016, RF-42).
    case recoveredNote(RecoveredNoteDraft)
    /// Pantalla "Ajustes", desde el botón de ajustes (spec 005, RF-1).
    case settings
    /// Pantalla "Papelera", desde "Ajustes" (spec 014, RF-20).
    case trash
    /// Pantalla "Exportar notas", desde "Ajustes" (spec 015, RF-2).
    case export
    /// Pantalla "Ayuda y comentarios", desde "Ajustes" (spec 017, RF-2).
    case help
}
