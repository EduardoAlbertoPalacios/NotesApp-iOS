/// Eventos de una sola vez de "Exportar notas".
enum ExportEffect: Equatable, Sendable {
    /// Volver a "Ajustes" sin aviso (RF-3, RF-22).
    case close
    /// Volver a "Ajustes" con el aviso de la exportación (RF-31, RF-32).
    case finished(NoteExportSummary)
    /// Lo que se anuncia a VoiceOver (RF-66, RF-67).
    case announce(ExportAnnouncement)
}

enum ExportAnnouncement: Equatable, Sendable {
    case started
    case failed
}
