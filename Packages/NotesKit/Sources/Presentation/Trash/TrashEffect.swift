/// Eventos de una sola vez de la papelera.
enum TrashEffect: Equatable, Sendable {
    /// Volver a "Ajustes" (RF-21).
    case close
    /// Leer el aviso con VoiceOver al aparecer (RF-67). Es un efecto y no un cambio de estado para que
    /// dos avisos iguales seguidos se lean los dos.
    case announce(TrashBanner)
}
