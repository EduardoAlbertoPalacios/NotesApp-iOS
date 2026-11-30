import Domain

enum SettingsIntent: Equatable, Sendable {
    /// Botón ← (RF-2).
    case backTapped
    /// Fila "Color predeterminado" (RF-22, RF-23).
    case defaultColorRowTapped
    /// Opción de la hoja; solo la marca, sin aplicarla (RF-33, RF-34, RF-37).
    case colorOptionTapped(NoteColor)
    /// "Aplicar color" (RF-38, RF-41).
    case applyColorTapped
    /// Cualquier cierre de la hoja sin aplicar: X, deslizar o tocar fuera (RF-39, RF-40).
    case colorSheetDismissed
    /// "Aceptar" de la alerta de fallo al guardar (RF-58).
    case saveErrorDismissed
}
