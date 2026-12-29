import Foundation

/// Textos de "Ajustes" que se pasan ya localizados a otras vistas (la hoja de color recibe `String`).
enum SettingsStrings {
    /// Título de la hoja (RF-22).
    static var colorSheetTitle: String { String(localized: "Color predeterminado", bundle: .module) }
    /// Descripción de la hoja (RF-22).
    static var colorSheetDescription: String { String(localized: "Para tus nuevas notas", bundle: .module) }
    /// Título de la vista previa de la hoja (RF-24).
    static var colorSheetPreviewTitle: String { String(localized: "Nota nueva", bundle: .module) }
    /// Título de la fila y de la hoja "Tema" (spec 011, RF-3).
    static var themeTitle: String { String(localized: "Tema", bundle: .module) }
    /// Descripción de la fila "Tema".
    static var themeDescription: String { String(localized: "Un espacio cómodo para escribir", bundle: .module) }
    /// Título de la fila y de la hoja "Vista de notas" (spec 012, RF-6, RF-8).
    static var notesViewTitle: String { String(localized: "Vista de notas", bundle: .module) }
    /// Descripción de la fila "Vista de notas" (spec 012, RF-6).
    static var notesViewDescription: String { String(localized: "Organiza tu pantalla de inicio", bundle: .module) }
    /// Título y descripción de la fila "Guardado automático" (spec 016, RF-46).
    static var autosaveTitle: String { String(localized: "Guardado automático", bundle: .module) }
    static var autosaveDescription: String { String(localized: "Guarda mientras escribes", bundle: .module) }
    /// Título de la fila "Papelera" (spec 014, RF-16).
    static var trashTitle: String { String(localized: "Papelera", bundle: .module) }
    /// "8 notas", "1 nota" o "Vacía"; `nil` si no se sabe (spec 014, RF-17 a RF-19).
    static func trashDescription(_ count: Int?) -> String? {
        switch count {
        case nil: nil
        case 0: String(localized: "Vacía", bundle: .module)
        case let count?: TrashStrings.count(count)
        }
    }
}
