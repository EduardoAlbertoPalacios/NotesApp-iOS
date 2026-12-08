import Domain

enum NoteEditorIntent: Equatable, Sendable {
    /// El usuario cambió el título: llega el texto, la selección que queda (si el campo la
    /// conoce) y si vino de pegar o cortar (spec 008, RF-18, RF-20).
    case titleChanged(String, selection: Range<Int>? = nil, origin: NoteEditOrigin = .keyboard)
    /// El cursor o la selección del título cambió sin cambiar el texto (spec 008, RF-32, RF-40).
    case titleSelectionChanged(Range<Int>)
    /// El usuario cambió el texto del contenido: llega el texto plano resultante, la selección
    /// (offsets UTF-16) que queda y si vino de pegar o cortar. El ViewModel deduce qué cambió y
    /// le da los formatos activos (spec 006, RF-15, RF-24; plan 007, D-6, D-7; spec 008, RF-20).
    case contentChanged(plainText: String, selection: Range<Int>, origin: NoteEditOrigin = .keyboard)
    /// El cursor o la selección del contenido cambió sin cambiar el texto (spec 006, RF-16).
    case selectionChanged(Range<Int>)
    /// Botón "Lista de tareas" (spec 007, RF-5 a RF-9).
    case checklistButtonTapped
    /// Casilla de la tarea de la línea `line` (spec 007, RF-23, RF-24).
    case taskCheckboxTapped(line: Int)
    /// Borrar con el cursor al inicio de la línea `line`, sin selección (spec 007, RF-17, RF-18).
    case deleteBackwardAtLineStart(line: Int)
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
    /// Botón "Deshacer", o deshacer con un gesto o atajo del sistema (spec 008, RF-1, RF-6).
    case undoRequested
    /// Rehacer con un gesto o atajo del sistema (spec 008, RF-11).
    case redoRequested
}
