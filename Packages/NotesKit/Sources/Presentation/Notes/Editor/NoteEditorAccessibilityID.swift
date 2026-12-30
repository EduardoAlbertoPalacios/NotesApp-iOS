import Domain

/// Identificadores para las pruebas de UI del editor.
enum NoteEditorAccessibilityID {
    static let screen = "noteEditor.screen"
    static let backButton = "noteEditor.backButton"
    static let pinButton = "noteEditor.pinButton"
    static let shareButton = "noteEditor.shareButton"
    static let moreButton = "noteEditor.moreButton"
    static let deleteMenuItem = "noteEditor.menu.delete"
    static let headerCategory = "noteEditor.header.category"
    static let headerDate = "noteEditor.header.date"
    static let titleField = "noteEditor.titleField"
    static let saveStatus = "noteEditor.saveStatus"
    static let saveError = "noteEditor.saveError"
    /// Guardado manual (spec 016).
    static let saveButton = "noteEditor.saveButton"
    static let unsavedStatus = "noteEditor.unsavedStatus"
    static let leaveSave = "noteEditor.leave.save"
    static let leaveDiscard = "noteEditor.leave.discard"
    static let leaveCancel = "noteEditor.leave.cancel"
    static let formatButton = "noteEditor.toolbar.format"
    /// Texto de ayuda "Escribir nota…" superpuesto al contenido vacío (spec 006).
    static let contentPlaceholder = "noteEditor.contentPlaceholder"
    static let checklistButton = "noteEditor.toolbar.checklist"
    static let imageButton = "noteEditor.toolbar.image"
    static let undoButton = "noteEditor.toolbar.undo"
    static let colorButton = "noteEditor.toolbar.color"

    /// `noteEditor.category.work` / `noteEditor.category.personal`.
    static func category(_ category: NoteCategory) -> String { "noteEditor.category.\(category.rawValue)" }

    /// Campo del contenido, con sus líneas de texto y de tarea (spec 007).
    static let content = "noteEditor.content"

    /// Opción del menú de formato: `noteEditor.formatOption.bold`, `.underline`, `.strikethrough`.
    static func formatOption(_ option: NoteFormatOption) -> String { "noteEditor.formatOption.\(option.rawValue)" }

    /// Casilla de la tarea de la línea `line` del contenido (spec 007).
    static func taskCheckbox(_ line: Int) -> String { "noteEditor.taskCheckbox.\(line)" }
    /// Imagen de la línea `line` del contenido (spec 010).
    static func image(_ line: Int) -> String { "noteEditor.image.\(line)" }
    static let deleteImageMenuItem = "noteEditor.image.menu.delete"
    static let imageSourceLibrary = "noteEditor.imageSource.library"
    static let imageSourceCamera = "noteEditor.imageSource.camera"
    static let addingImage = "noteEditor.addingImage"
    static let leaveWithoutImage = "noteEditor.addingImage.leave"
    static let imageAlert = "noteEditor.imageAlert"
}
