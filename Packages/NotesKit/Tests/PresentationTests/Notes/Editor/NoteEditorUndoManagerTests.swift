import Testing
import UIKit

@testable import Presentation

/// `UndoManager` del editor: pregunta al estado y reenvía deshacer y rehacer, con títulos de
/// menú genéricos, e ignora lo que `UIKit` intenta registrar (spec 008, RF-9; plan D-9).
@MainActor
struct NoteEditorUndoManagerTests {
    /// Cuántas veces se llamó a cada acción.
    @MainActor
    private final class Calls {
        var undo = 0
        var redo = 0
    }

    private let calls = Calls()

    private func makeManager(canUndo: Bool = false, canRedo: Bool = false) -> NoteEditorUndoManager {
        let manager = NoteEditorUndoManager()
        let calls = calls
        manager.actions = NoteEditorUndoManager.Actions(
            canUndo: canUndo,
            canRedo: canRedo,
            undo: { calls.undo += 1 },
            redo: { calls.redo += 1 }
        )
        return manager
    }

    @Test("given a new manager when reading its state then there is nothing to undo or redo")
    func newManagerHasNothingToUndo() {
        let manager = NoteEditorUndoManager()

        #expect(manager.canUndo == false)
        #expect(manager.canRedo == false)
        #expect(manager.isUndoing == false)
        #expect(manager.isRedoing == false)
    }

    @Test(
        "given actions when reading canUndo and canRedo then they mirror the actions",
        arguments: [
            (false, false), (true, false), (false, true), (true, true),
        ])
    func canUndoAndRedoMirrorActions(canUndo: Bool, canRedo: Bool) {
        let manager = makeManager(canUndo: canUndo, canRedo: canRedo)

        #expect(manager.canUndo == canUndo)
        #expect(manager.canRedo == canRedo)
    }

    @Test("given actions that change when reading canUndo and canRedo then they follow the new actions")
    func canUndoAndRedoFollowChanges() {
        let manager = makeManager(canUndo: true, canRedo: false)

        manager.actions.canUndo = false
        manager.actions.canRedo = true

        #expect(manager.canUndo == false)
        #expect(manager.canRedo == true)
    }

    @Test("given actions when undoing then only the undo closure is called")
    func undoCallsUndoClosure() {
        let manager = makeManager(canUndo: true)

        manager.undo()

        #expect(calls.undo == 1)
        #expect(calls.redo == 0)
    }

    @Test("given actions when undoing a nested group then the undo closure is called")
    func undoNestedGroupCallsUndoClosure() {
        let manager = makeManager(canUndo: true)

        manager.undoNestedGroup()

        #expect(calls.undo == 1)
        #expect(calls.redo == 0)
    }

    @Test("given actions when redoing then only the redo closure is called")
    func redoCallsRedoClosure() {
        let manager = makeManager(canRedo: true)

        manager.redo()

        #expect(calls.redo == 1)
        #expect(calls.undo == 0)
    }

    @Test("given actions replaced when undoing and redoing then the new closures are called")
    func replacedActionsAreUsed() {
        let manager = makeManager()
        let replacement = Calls()

        manager.actions.undo = { replacement.undo += 1 }
        manager.actions.redo = { replacement.redo += 1 }
        manager.undo()
        manager.redo()

        #expect(replacement.undo == 1)
        #expect(replacement.redo == 1)
        #expect(calls.undo == 0)
        #expect(calls.redo == 0)
    }

    @Test("given a manager when reading the menu titles then they are Deshacer and Rehacer")
    func menuItemTitlesAreGeneric() {
        let manager = makeManager(canUndo: true, canRedo: true)

        #expect(manager.undoMenuItemTitle == "Deshacer")
        #expect(manager.redoMenuItemTitle == "Rehacer")
        #expect(manager.undoActionName.isEmpty)
        #expect(manager.redoActionName.isEmpty)
    }

    @Test(
        "given any action name when asking for the menu titles then they are Deshacer and Rehacer",
        arguments: [
            "", "Escritura", "Typing", "Pegar",
        ])
    func menuTitlesIgnoreActionName(actionName: String) {
        let manager = makeManager(canUndo: true, canRedo: true)

        #expect(manager.undoMenuTitle(forUndoActionName: actionName) == "Deshacer")
        #expect(manager.redoMenuTitle(forUndoActionName: actionName) == "Rehacer")
    }

    @Test("given an action name set when reading the titles then they stay generic")
    func setActionNameIsIgnored() {
        let manager = makeManager(canUndo: true)

        manager.setActionName("Escritura")

        #expect(manager.undoActionName.isEmpty)
        #expect(manager.undoMenuItemTitle == "Deshacer")
    }

    @Test("given a new manager when reading undo registration then it is disabled")
    func registrationIsDisabled() {
        #expect(NoteEditorUndoManager().isUndoRegistrationEnabled == false)
    }

    @Test(
        "given a selector registration when reading the state then it still follows the actions",
        arguments: [false, true])
    func selectorRegistrationIsIgnored(grouped: Bool) {
        let manager = makeManager()
        let target = UndoTarget()

        register(grouped: grouped, in: manager) {
            manager.registerUndo(withTarget: target, selector: #selector(UndoTarget.restore(_:)), object: "Compras")
        }

        expectIgnoredRegistration(in: manager, target: target)
    }

    @Test(
        "given a closure registration when reading the state then it still follows the actions",
        arguments: [false, true])
    func closureRegistrationIsIgnored(grouped: Bool) {
        let manager = makeManager()
        let target = UndoTarget()

        register(grouped: grouped, in: manager) {
            manager.registerUndo(withTarget: target) { $0.restore("Compras") }
        }

        expectIgnoredRegistration(in: manager, target: target)
    }

    @Test(
        "given a message sent to the invocation proxy when reading the state then it still follows the actions",
        arguments: [false, true])
    func invocationProxyMessageIsIgnored(grouped: Bool) {
        let manager = makeManager()
        let target = UndoTarget()

        register(grouped: grouped, in: manager) {
            let proxy = manager.prepare(withInvocationTarget: target) as AnyObject
            _ = proxy.perform(#selector(UndoTarget.restore(_:)), with: "Compras")
        }

        expectIgnoredRegistration(in: manager, target: target)
    }

    /// Con el registro desactivado, `UndoManager` no abre grupos: abrir y cerrar no cambia el
    /// nivel ni lanza la excepción de grupo sin abrir.
    @Test("given registration disabled when opening and closing an undo group then the level stays at zero")
    func groupingIsDiscardedWhileDisabled() {
        let manager = makeManager()

        manager.beginUndoGrouping()
        let openLevel = manager.groupingLevel
        manager.endUndoGrouping()

        #expect(openLevel == 0)
        #expect(manager.groupingLevel == 0)
    }

    @Test("given actions that allow undo when removing all actions then the state is unchanged")
    func removeAllActionsIsIgnored() {
        let manager = makeManager(canUndo: true, canRedo: true)

        manager.removeAllActions()
        manager.removeAllActions(withTarget: NSObject())

        #expect(manager.canUndo == true)
        #expect(manager.canRedo == true)
    }

    /// Registra como `UIKit`: dentro de un grupo propio o suelto.
    private func register(grouped: Bool, in manager: NoteEditorUndoManager, _ registration: () -> Void) {
        if grouped { manager.beginUndoGrouping() }
        registration()
        if grouped { manager.endUndoGrouping() }
    }

    /// Lo registrado no cuenta: el estado sigue a `actions`, no se llama a nada y deshacer no
    /// ejecuta lo registrado.
    private func expectIgnoredRegistration(in manager: NoteEditorUndoManager, target: UndoTarget) {
        #expect(manager.canUndo == false)
        #expect(manager.canRedo == false)
        #expect(manager.groupingLevel == 0)
        #expect(calls.undo == 0)
        #expect(calls.redo == 0)

        manager.actions.canUndo = true
        manager.undo()

        #expect(manager.canUndo == true)
        #expect(calls.undo == 1)
        #expect(target.restored == 0)
    }
}

/// Destino de registros como los que hace `UIKit`.
private final class UndoTarget: NSObject {
    var restored = 0

    @objc func restore(_ value: NSString) {
        restored += 1
    }
}
