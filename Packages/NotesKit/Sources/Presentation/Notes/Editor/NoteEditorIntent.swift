import Domain
import Foundation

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
    /// Botón "Guardar", con el guardado automático desactivado (spec 016, RF-18).
    case saveTapped
    /// "Guardar" en el diálogo de salida (spec 016, RF-26).
    case leaveSaveTapped
    /// "Descartar" en el diálogo de salida (spec 016, RF-28).
    case leaveDiscardTapped
    /// "Cancelar" en el diálogo de salida (spec 016, RF-31).
    case leaveCancelled
    /// La app deja de estar activa: puede cerrarse sin avisar (spec 016, RF-42).
    case appDeactivated
    /// La app vuelve a estar activa.
    case appActivated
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
    /// Botón "Imagen": ofrece "Fototeca" y "Cámara" (spec 010, RF-1).
    case imageButtonTapped
    /// Cierre del diálogo de origen sin elegir (RF-3).
    case imageSourceDialogDismissed
    /// "Fototeca" o "Cámara" en el diálogo (RF-4, RF-8).
    case imageSourceChosen(NoteImageSource)
    /// Cierre de la fototeca o de la cámara sin imagen (RF-7, RF-10).
    case imagePickerDismissed
    /// Foto elegida en la fototeca: la tarea entrega sus bytes, que si está en iCloud pueden tardar,
    /// o vacíos si no se pudieron leer (RF-6, RF-62).
    case imageLoadStarted(Task<Data, Never>)
    /// Bytes de la foto hecha con la cámara (RF-9).
    case imagePicked(Data)
    /// Bytes de la imagen pegada en el contenido (RF-13).
    case imagePasted(Data)
    /// "Salir sin la imagen", mientras el editor espera a que se añada (RF-64).
    case leaveWithoutImageTapped
    /// "Eliminar imagen" en el menú de la imagen o en VoiceOver (RF-33, RF-60).
    case deleteImageTapped(NoteImageID)
    /// Cierre de la alerta de error de imagen (RF-53, RF-55, RF-11).
    case imageAlertDismissed
    /// Botón Compartir (spec 013, RF-4).
    case shareTapped
    /// Cierre del menú de compartir, se haya elegido una app o no (spec 013, RF-10).
    case shareDismissed
    /// Cierre del aviso de compartir (spec 013, RF-25, RF-27).
    case shareAlertDismissed
}
