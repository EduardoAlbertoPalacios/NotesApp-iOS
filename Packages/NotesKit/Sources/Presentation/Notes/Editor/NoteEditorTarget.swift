import Domain

/// Qué abre el editor: una nota nueva o una existente. Es independiente de `NotesDestination`
/// para que el editor no tenga que tratar destinos que nunca recibe, como Ajustes (spec 005).
/// `NotesApp` convierte cada destino de navegación en el `NoteEditorTarget` correspondiente.
public enum NoteEditorTarget: Hashable, Sendable {
    /// Nota nueva, desde "Nueva nota", con su categoría inicial (`nil`: sin categoría; spec 009, RF-26 a RF-28).
    case newNote(category: NoteCategory?)
    /// Nota existente, desde su tarjeta.
    case note(Note)
    /// Cambios sin guardar recuperados al abrir la app (spec 016, RF-42, RF-43).
    case recovered(RecoveredNoteDraft)
}
