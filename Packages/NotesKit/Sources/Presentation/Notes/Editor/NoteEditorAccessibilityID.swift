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
    /// Texto de ayuda "Título" superpuesto al título vacío (spec 008, plan D-8).
    static let titlePlaceholder = "noteEditor.titlePlaceholder"
    static let saveStatus = "noteEditor.saveStatus"
    static let saveError = "noteEditor.saveError"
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
}
