import Domain

enum NoteListEffect: Equatable, Sendable {
    /// Abrir otra pantalla; `NoteListRoute` lo entrega a quien gestiona la navegación.
    case open(NotesDestination)
    /// Anunciar a VoiceOver el resultado de la búsqueda tras 1 s sin cambios (spec 004, RF-42, RF-43)
    /// o, enseguida, lo que queda visible al cambiar de filtro (spec 009, RF-48 a RF-50).
    case announce(NoteListAnnouncement)
}

/// Qué anunciar a VoiceOver al terminar de escribir en el buscador (spec 004) o al cambiar de filtro (spec 009).
enum NoteListAnnouncement: Equatable, Sendable {
    /// "3 notas", al cambiar de filtro sin búsqueda (spec 009, RF-48).
    case notes(Int)
    /// "No tienes notas de Trabajo", al cambiar a una categoría vacía (spec 009, RF-50).
    case emptyCategory(NoteCategory)
    /// "3 resultados" (RF-42).
    case results(Int)
    /// "No hay notas que coincidan con «texto»", con el texto sin espacios exteriores (RF-43).
    case noMatches(String)
}
