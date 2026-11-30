import Domain

enum NoteEditorIntent: Equatable, Sendable {
    case titleChanged(String)
    /// Cambio en el bloque de texto `index` de `NoteEditorState.blocks`.
    case textBlockChanged(index: Int, text: String)
    case categoryTapped(NoteCategory)
    case pinTapped
    case backTapped
    case discardConfirmed
    case keepEditingTapped
    /// Opción "Eliminar nota" del menú ⋯ (spec 003, RF-4).
    case deleteTapped
    /// Cierre de la alerta de error al eliminar (spec 003, RF-28).
    case deleteErrorDismissed
    /// Botón de color de la barra inferior: abre la hoja "Color de la nota" (spec 005, RF-28).
    case colorButtonTapped
    /// Opción de la hoja: solo la marca, no la aplica (spec 005, RF-37, RF-38).
    case colorOptionTapped(NoteColor)
    /// "Aplicar color" en la hoja (spec 005, RF-43).
    case applyColorTapped
    /// Cierre de la hoja sin aplicar: la X, deslizar o tocar fuera (spec 005, RF-39, RF-40).
    case colorSheetDismissed
}
