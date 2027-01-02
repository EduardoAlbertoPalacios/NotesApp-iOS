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
    /// "Aceptar" de la alerta de fallo al guardar (spec 005, RF-58; spec 011, RF-30).
    case saveErrorDismissed
    /// Fila "Tema" (spec 011, RF-3).
    case themeRowTapped
    /// Opción de la hoja "Tema": la aplica si es otra y siempre cierra la hoja (spec 011, RF-9 a RF-11).
    case themeOptionTapped(ThemeMode)
    /// Cierre de la hoja "Tema" sin elegir: deslizar o tocar fuera (spec 011, RF-12).
    case themeSheetDismissed
    /// Fila "Vista de notas" (spec 012, RF-8).
    case notesViewRowTapped
    /// Opción de la hoja "Vista de notas": la aplica si es otra y siempre cierra la hoja (spec 012, RF-11, RF-12).
    case notesViewOptionTapped(NotesViewMode)
    /// Cierre de la hoja "Vista de notas" sin elegir: deslizar o tocar fuera (spec 012, RF-13).
    case notesViewSheetDismissed
    /// Fila "Guardado automático" o su interruptor (spec 016, RF-3).
    case autosaveRowTapped
    /// Fila "Papelera" (spec 014, RF-20).
    case trashRowTapped
    /// Fila "Exportar notas" (spec 015, RF-2).
    case exportRowTapped
    /// Fila "Ayuda y comentarios" (spec 017, RF-2).
    case helpRowTapped
    /// Se volvió de "Exportar notas" con el archivo guardado (spec 015, RF-32).
    case exportFinished(NoteExportSummary)
}
