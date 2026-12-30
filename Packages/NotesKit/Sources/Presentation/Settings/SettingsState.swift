import Domain

/// Estado de "Ajustes" (spec 005, D-11 a D-14).
struct SettingsState: Equatable, Sendable {
    /// Color predeterminado vigente, el que muestra la fila "Color predeterminado" (RF-16).
    var defaultColor: NoteColor
    /// Hoja "Color predeterminado" abierta, con la opción marcada sin aplicar; `nil` es hoja cerrada (D-9).
    var colorSheet: NoteColorSheetState?
    /// Tema vigente de la app, el que muestra la fila "Tema" (spec 011, RF-2).
    var theme: ThemeMode
    /// Hoja "Tema" abierta (spec 011, RF-3, RF-10, RF-12).
    var isThemeSheetPresented = false
    /// Vista de "Mis notas" vigente, la que muestra la fila "Vista de notas" (spec 012, RF-7).
    var notesViewMode: NotesViewMode
    /// Hoja "Vista de notas" abierta (spec 012, RF-8, RF-12, RF-13).
    var isNotesViewSheetPresented = false
    /// Interruptor de la fila "Guardado automático" (spec 016, RF-2).
    var isAutosaveEnabled = true
    /// Notas de la papelera, sin las vencidas, para la fila "Papelera" (spec 014, RF-17, RF-18);
    /// `nil` mientras no se sabe cuántas hay (RF-19).
    var trashCount: Int?
    /// Aviso inferior tras exportar notas (spec 015, RF-32); `nil` es sin aviso.
    var exportBanner: NoteExportSummary?
    /// Alerta de fallo al guardar (spec 005, RF-58; spec 011, RF-30); `nil` es sin alerta. Va en el
    /// estado y no como efecto para que no se pierda si la pantalla deja de estar visible.
    var saveError: SettingsSaveError?
    /// Versión instalada de la app, para el pie "Notas · Versión …" (RF-8, D-14).
    var appVersion: String
}

/// Qué ajuste no se pudo guardar: decide el texto de la alerta (spec 011, plan D-8).
enum SettingsSaveError: Equatable, Sendable {
    /// "No se pudo guardar el color predeterminado" (spec 005, RF-58).
    case defaultColor
    /// "No se pudo guardar el tema" (spec 011, RF-30).
    case theme
    /// "No se pudo guardar la vista" (spec 012, RF-44).
    case notesView
    /// "No se pudo guardar el ajuste de guardado automático" (spec 016, RF-8).
    case autosave
}
