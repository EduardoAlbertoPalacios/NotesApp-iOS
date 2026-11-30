import Domain

/// Identificadores para las pruebas de UI de la hoja de color (la usan el editor y Ajustes).
enum NoteColorSheetAccessibilityID {
    static let applyColorButton = "applyColorButton"
    static let closeColorSheetButton = "closeColorSheetButton"
    static let colorPreview = "colorPreview"

    /// `colorOption.plain`, `colorOption.aqua`, …
    static func colorOption(_ color: NoteColor) -> String { "colorOption.\(color.rawValue)" }
}
