import Domain

/// Acciones del usuario en "Ayuda y comentarios" (spec 017).
enum HelpIntent: Equatable, Sendable {
    /// Botón de volver (RF-3).
    case backTapped
    /// Cada cambio en el buscador (RF-16).
    case searchTextChanged(String)
    /// La "x" del buscador (RF-23).
    case clearSearchTapped
    /// Abre la pregunta si está cerrada y la cierra si está abierta (RF-11, RF-12).
    case questionTapped(HelpQuestion.ID)
}
