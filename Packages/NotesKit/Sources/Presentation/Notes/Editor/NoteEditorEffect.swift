import Domain

enum NoteEditorEffect: Equatable, Sendable {
    /// Volver a "Mis notas".
    case close
    /// Volver a "Mis notas" tras eliminar la nota; lleva la copia para "Deshacer" (spec 003, RF-5, RF-10).
    case deleted(Note)
    /// Anuncio de VoiceOver con el resultado de un guardado pedido por el usuario (spec 016, RF-48).
    case announce(NoteEditorAnnouncement)
}

enum NoteEditorAnnouncement: Equatable, Sendable {
    case saved
    case saveFailed
    /// Tras tocar volver, el editor espera a una imagen (spec 010, RF-63).
    case addingImage
}
