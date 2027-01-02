/// Eventos de una sola vez de "Ajustes".
enum SettingsEffect: Equatable, Sendable {
    /// Volver a "Mis notas" (RF-2).
    case close
    /// Abrir la papelera (spec 014, RF-20).
    case openTrash
    /// Abrir "Exportar notas" (spec 015, RF-2).
    case openExport
    /// Abrir "Ayuda y comentarios" (spec 017, RF-2).
    case openHelp
}
