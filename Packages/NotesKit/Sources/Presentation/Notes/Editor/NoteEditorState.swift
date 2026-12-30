import Domain
import Foundation

struct NoteEditorState: Equatable, Sendable {
    var title: String
    /// Contenido editable: todo el texto y el tipo de cada línea (spec 007, plan D-1, D-10).
    var content: NoteContent
    var category: NoteCategory?
    var color: NoteColor
    var isPinned: Bool
    /// Fecha de la cabecera: la última edición guardada o, si la nota nunca se guardó, la apertura del editor.
    var headerDate: Date
    var saveStatus: NoteEditorSaveStatus
    var isDiscardDialogPresented = false
    /// Guardado automático desactivado al abrir la nota: solo se guarda cuando lo pide el usuario
    /// (spec 016, RF-9, RF-12). No cambia mientras el editor está abierto.
    var isManualSave = false
    /// Habilita "Guardar": hay cambios, la nota no está vacía y no se está guardando (spec 016, RF-15, RF-16).
    var canSave = false
    /// Diálogo "¿Guardar los cambios?" al salir (spec 016, RF-23).
    var isLeaveDialogPresented = false
    /// El diálogo ofrece "Guardar"; no, si la nota está vacía (spec 016, RF-24, RF-25). Se fija al
    /// abrirlo, para que sus botones no cambien mientras se cierra.
    var leaveDialogOffersSave = false
    /// La eliminación falló: alerta en el editor (spec 003, RF-27 a RF-29).
    var isDeleteErrorPresented = false
    /// Hoja "Color de la nota": `nil` si está cerrada; si no, la opción marcada aún sin aplicar (spec 005, D-9).
    var colorSheet: NoteColorSheetState?
    /// Campo con el cursor; `nil` si ninguno (spec 006, RF-1 a RF-3).
    var focusedField: NoteEditorField?
    /// Selección del contenido, en offsets UTF-16; vacía si solo hay cursor. `nil` sin cursor en el contenido.
    var selection: Range<Int>?
    /// Formatos que tendrá lo que se escriba a continuación (spec 006, RF-13 a RF-17).
    var typingStyles: NoteTextStyles = []
    var isFormatMenuPresented = false
    /// Selección del título, en offsets UTF-16. `nil` sin cursor en el título (spec 008, RF-40).
    var titleSelection: Range<Int>?
    /// Hay pasos que deshacer: habilita "Deshacer" (spec 008, RF-2, RF-3).
    var canUndo = false
    /// Hay pasos que rehacer con los gestos del sistema (spec 008, RF-11, RF-16).
    var canRedo = false
    /// Tras deshacer o rehacer, dónde debe quedar el cursor: el campo lo toma, muestra el
    /// teclado y se desplaza hasta él (spec 008, RF-40, RF-41, RF-43, RF-44; plan D-10).
    var cursorRequest: NoteEditorCursorRequest?
    /// Diálogo "Fototeca" / "Cámara" abierto (spec 010, RF-1).
    var isImageSourceDialogPresented = false
    /// Fototeca o cámara abierta; `nil` si ninguna (spec 010, RF-4, RF-8).
    var imagePicker: NoteImageSource?
    /// Se está cargando o guardando alguna imagen elegida o pegada (spec 010, RF-62).
    var isAddingImage = false
    /// El usuario tocó volver y el editor espera a esa imagen para cerrarse (spec 010, RF-63, RF-64).
    var isWaitingForImageToLeave = false
    /// Error de imagen que se muestra en una alerta; `nil` si no hay (spec 010, RF-11, RF-53, RF-55).
    var imageAlert: NoteImageMessage?
    /// Menú de compartir abierto con lo que se comparte; `nil` si está cerrado (spec 013, plan D-6).
    var share: NoteSharePayload?
    /// Aviso de compartir; `nil` si no hay (spec 013, RF-25, RF-27).
    var shareAlert: NoteShareMessage?

    /// "Aa" solo funciona con el cursor en el contenido, también en una tarea (spec 006,
    /// RF-1 a RF-3; spec 007, RF-33).
    var isFormatButtonEnabled: Bool { focusedField == .content }

    /// Compartir: con título, contenido o alguna imagen, guardados o no (spec 013, RF-2, RF-3).
    var canShare: Bool { NoteSharing.canShare(title: title, content: content) }

    /// "Lista de tareas", con la misma regla que "Aa" (spec 007, RF-2 a RF-4).
    var isChecklistButtonEnabled: Bool { focusedField == .content }

    /// Opciones marcadas en el menú: las que tiene toda la selección o, sin selección, las
    /// activas para lo que se escriba (spec 006, RF-7, RF-8). Solo cuenta el formato guardado:
    /// el tachado de una tarea completada no marca "Tachado" (spec 007, RF-32).
    var formatMenuActiveStyles: NoteTextStyles {
        guard focusedField == .content, let selection, !selection.isEmpty else { return typingStyles }
        return NoteFormatting.fullyApplied(in: selection, of: content.text)
    }

    /// Muestra el texto de ayuda "Título" (RF-8).
    var isTitleEmpty: Bool { title.isEmpty }

    /// Muestra el texto de ayuda "Escribir nota…" (RF-9): no hay tareas ni texto escrito.
    var isContentEmpty: Bool {
        content.text.plainText.isEmpty && !content.lineKinds.contains(where: \.isTask)
    }
}

/// Petición de colocar el cursor. `id` cambia en cada petición, aunque el cursor sea el mismo.
struct NoteEditorCursorRequest: Equatable, Sendable {
    let id: Int
    let cursor: NoteEditCursor
}

/// Campo del editor que puede tener el cursor.
enum NoteEditorField: Hashable, Sendable {
    case title
    /// El contenido, que se edita en un solo campo (spec 007, plan D-10).
    case content
}

enum NoteEditorSaveStatus: Equatable, Sendable {
    /// Nada que indicar: hay cambios pendientes o la nota aún no se ha guardado.
    case idle
    /// Hay cambios que se guardarán cuando lo pida el usuario (spec 016, RF-17).
    case unsaved
    /// Todos los cambios están guardados (RF-24).
    case saved
    /// El último intento de guardar falló (RF-38 a RF-41).
    case failed
}

extension NoteEditorState {
    /// Estado inicial del editor para un destino. `now` es la fecha de cabecera y `defaultColor`
    /// el color de una nota nueva (spec 005, D-7); una nota existente conserva el suyo.
    static func initial(for destination: NoteEditorTarget, now: Date, defaultColor: NoteColor) -> NoteEditorState {
        switch destination {
        case .newNote(let category):
            return NoteEditorState(
                title: "",
                content: NoteContent(blocks: [.text("")]),
                category: category,
                color: defaultColor,
                isPinned: false,
                headerDate: now,
                saveStatus: .idle
            )
        case .note(let note):
            return NoteEditorState(
                title: note.title,
                content: NoteContent(blocks: withTrailingTextBlock(note.blocks)),
                category: note.category,
                color: note.color,
                isPinned: note.isPinned,
                headerDate: note.updatedAt,
                saveStatus: .saved
            )
        case .recovered(let recovered):
            let draft = recovered.draft
            return NoteEditorState(
                title: draft.title,
                content: NoteContent(blocks: withTrailingTextBlock(draft.blocks)),
                category: draft.category,
                color: draft.color,
                isPinned: draft.isPinned,
                headerDate: recovered.saved?.updatedAt ?? now,
                saveStatus: .unsaved
            )
        }
    }

    /// Añade un bloque de texto vacío al final si el último no es de texto, para que siempre
    /// se pueda escribir (por ejemplo, después de una lista de tareas). `SaveNoteUseCase` lo descarta si sigue vacío.
    static func withTrailingTextBlock(_ blocks: [NoteBlock]) -> [NoteBlock] {
        guard case .text = blocks.last else { return blocks + [.text("")] }
        return blocks
    }
}
