import Domain

/// Qué abre el editor: una nota nueva o una existente. Es independiente de `NotesDestination`
/// para que el editor no tenga que tratar destinos que nunca recibe, como Ajustes (spec 005).
/// `NotesApp` convierte cada destino de navegación en el `NoteEditorTarget` correspondiente.
public enum NoteEditorTarget: Hashable, Sendable {
    /// Nota nueva, desde "Nueva nota".
    case newNote
    /// Nota existente, desde su tarjeta.
    case note(Note)
}
