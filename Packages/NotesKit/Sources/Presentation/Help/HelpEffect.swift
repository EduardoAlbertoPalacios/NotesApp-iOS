/// Eventos de una sola vez de "Ayuda y comentarios" (spec 017).
enum HelpEffect: Equatable, Sendable {
    /// Volver a "Ajustes" (RF-3).
    case close
    /// Anunciar a VoiceOver el resultado de la búsqueda tras 1 s sin cambios (RF-33, RF-34).
    case announce(HelpAnnouncement)
}

enum HelpAnnouncement: Equatable, Sendable {
    /// "3 resultados" (RF-33).
    case results(Int)
    /// "No hay preguntas que coincidan con «texto»", con el texto sin espacios exteriores (RF-34).
    case noMatches(String)
}
