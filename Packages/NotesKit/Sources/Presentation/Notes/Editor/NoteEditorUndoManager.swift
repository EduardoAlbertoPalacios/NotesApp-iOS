import UIKit

/// `UndoManager` del editor (spec 008, plan D-9). No guarda nada: pregunta al estado si hay
/// algo que deshacer o rehacer y reenvía la orden al ViewModel. Lo devuelven como `undoManager`
/// el título, el contenido y el respondedor invisible, así que agitar, los tres dedos, ⌘Z y ⇧⌘Z
/// usan el mismo historial que el botón "Deshacer" (RF-6, RF-7, RF-11).
///
/// Lo que `UIKit` intenta registrar al escribir se ignora (registro desactivado): el único
/// historial es el de `NoteUndo`. Solo se usa en el hilo principal (lo llaman `UIKit` y las
/// vistas del editor).
///
/// No se marca la clase entera `@MainActor`: sus métodos sobrescriben los de `UndoManager`, que
/// no están aislados, y Swift 6 no permite cambiar ese aislamiento al sobrescribir. Solo
/// `actions` es `@MainActor`, y los métodos que la leen usan `MainActor.assumeIsolated`: es
/// seguro porque solo los llaman `UIKit` y las vistas, siempre en el hilo principal (si no,
/// la app se detiene en lugar de leer `actions` con una carrera de datos).
final class NoteEditorUndoManager: UndoManager {
    /// Lo que el editor sabe hacer ahora. Lo actualizan las vistas en cada pintado.
    struct Actions {
        var canUndo = false
        var canRedo = false
        var undo: @MainActor () -> Void = {}
        var redo: @MainActor () -> Void = {}
    }

    @MainActor var actions = Actions()

    override var canUndo: Bool { MainActor.assumeIsolated { actions.canUndo } }
    override var canRedo: Bool { MainActor.assumeIsolated { actions.canRedo } }
    override var isUndoing: Bool { false }
    override var isRedoing: Bool { false }

    override func undo() {
        MainActor.assumeIsolated { actions.undo() }
    }

    override func undoNestedGroup() {
        undo()
    }

    override func redo() {
        MainActor.assumeIsolated { actions.redo() }
    }

    // MARK: - Nombres genéricos (RF-9)

    override var undoActionName: String { "" }
    override var redoActionName: String { "" }
    override var undoMenuItemTitle: String { Self.undoTitle }
    override var redoMenuItemTitle: String { Self.redoTitle }
    override func undoMenuTitle(forUndoActionName actionName: String) -> String { Self.undoTitle }
    override func redoMenuTitle(forUndoActionName actionName: String) -> String { Self.redoTitle }
    override func setActionName(_ actionName: String) {}

    private static var undoTitle: String { String(localized: "Deshacer", bundle: .module) }
    private static var redoTitle: String { String(localized: "Rehacer", bundle: .module) }

    // MARK: - Registros de UIKit, ignorados

    /// El registro queda desactivado desde el principio: así `UndoManager` descarta cualquier
    /// forma de registrar de `UIKit` (selector, bloque o `prepare(withInvocationTarget:)`) sin
    /// romper su estado interno. Sobrescribir esos métodos uno a uno dejaba variantes que
    /// lanzaban una excepción (Paso 4 del plan 008).
    override init() {
        super.init()
        disableUndoRegistration()
    }
}
