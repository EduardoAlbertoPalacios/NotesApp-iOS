/// Eventos de una sola vez de "Ajustes".
enum SettingsEffect: Equatable, Sendable {
    /// Volver a "Mis notas" (RF-2).
    case close
    /// Abrir la papelera (spec 014, RF-20).
    case openTrash
}
