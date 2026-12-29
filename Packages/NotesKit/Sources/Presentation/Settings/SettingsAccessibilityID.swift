import Domain

/// Identificadores para las pruebas de UI de "Ajustes" (spec 005). La hoja de color usa los de
/// `NoteColorSheetAccessibilityID`.
enum SettingsAccessibilityID {
    static let screen = "settings.screen"
    static let backButton = "settings.backButton"
    /// Fila "Color predeterminado": un solo elemento cuyo `value` es el nombre del color vigente (D-18).
    static let defaultColorRow = "settings.defaultColorRow"
    /// Texto del color vigente. Dentro del botón de la fila no es un elemento propio: en XCUITest se
    /// lee como `value` de `defaultColorRow`.
    static let defaultColorValue = "settings.defaultColorValue"
    /// Fila "Tema": un solo elemento cuyo `value` es el nombre del tema vigente (spec 011, RF-31).
    static let themeRow = "settings.themeRow"
    static let themeSheet = "settings.themeSheet"
    /// Opción de la hoja "Tema": `settings.themeOption.light` o `settings.themeOption.dark`.
    static func themeOption(_ mode: ThemeMode) -> String { "settings.themeOption.\(mode.rawValue)" }
    /// Fila "Vista de notas": un solo elemento cuyo `value` es el nombre de la vista vigente (spec 012, RF-47).
    static let notesViewRow = "settings.notesViewRow"
    static let notesViewSheet = "settings.notesViewSheet"
    /// Opción de la hoja "Vista de notas": `settings.notesViewOption.grid` o `settings.notesViewOption.list`.
    static func notesViewOption(_ mode: NotesViewMode) -> String { "settings.notesViewOption.\(mode.rawValue)" }
    static let autosaveRow = "settings.autosaveRow"
    static let exportRow = "settings.exportRow"
    /// Aviso "N notas exportadas" (spec 015, RF-32).
    static let exportBanner = "settings.exportBanner"
    static let trashRow = "settings.trashRow"
    static let helpRow = "settings.helpRow"
    static let versionLabel = "settings.versionLabel"
}
