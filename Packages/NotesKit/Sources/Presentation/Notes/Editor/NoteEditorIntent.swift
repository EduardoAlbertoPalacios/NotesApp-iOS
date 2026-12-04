import Domain

enum NoteEditorIntent: Equatable, Sendable {
    case titleChanged(String)
    /// Cambio en el bloque de texto `index` de `NoteEditorState.blocks`, con su formato y la
    /// selección (offsets UTF-16) que queda tras el cambio. Lo escrito ya trae los formatos
    /// activos, así que este intent no los recalcula (spec 006, RF-15).
    case textBlockChanged(index: Int, text: NoteText, selection: Range<Int>? = nil)
    /// El cursor o la selección del bloque de texto `index` cambió sin cambiar el texto (spec 006, RF-16).
    case selectionChanged(index: Int, range: Range<Int>)
    /// Un campo recibió el cursor (spec 006, RF-1, RF-2).
    case fieldFocused(NoteEditorField)
    /// Un campo perdió el cursor. Solo cuenta si era el enfocado: al pasar de un campo a otro,
    /// UIKit y SwiftUI no garantizan en qué orden avisan (spec 006, RF-3).
    case fieldUnfocused(NoteEditorField)
    /// Botón "Formato de texto" ("Aa") (spec 006, RF-4).
    case formatButtonTapped
    /// Opción del menú de formato (spec 006, RF-5, RF-9 a RF-14).
    case formatOptionTapped(NoteTextStyles)
    /// Cierre del menú de formato sin elegir opción: tocar fuera (spec 006, RF-6).
    case formatMenuDismissed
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
