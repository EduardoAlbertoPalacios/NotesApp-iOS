import Testing
import UIKit

@testable import Presentation

/// Respondedor invisible del editor: con el teclado oculto ofrece el mismo `undoManager` y los
/// atajos ⌘Z y ⇧⌘Z (spec 008, RF-6, RF-11; plan D-10).
@MainActor
struct NoteEditorUndoResponderViewTests {
    @MainActor
    private final class Calls {
        var undo = 0
        var redo = 0
    }

    private let calls = Calls()

    private func makeView() -> (NoteEditorUndoResponderView, NoteEditorUndoManager) {
        let manager = NoteEditorUndoManager()
        let calls = calls
        manager.actions = NoteEditorUndoManager.Actions(
            canUndo: true,
            canRedo: true,
            undo: { calls.undo += 1 },
            redo: { calls.redo += 1 }
        )
        let view = NoteEditorUndoResponderView()
        view.editorUndoManager = manager
        return (view, manager)
    }

    private func command(
        _ modifiers: UIKeyModifierFlags, in view: NoteEditorUndoResponderView
    ) throws -> UIKeyCommand {
        try #require(view.keyCommands?.first { $0.input == "z" && $0.modifierFlags == modifiers })
    }

    @Test("given a shared manager when reading undoManager then the responder returns it")
    func returnsSharedManager() {
        let (view, manager) = makeView()

        #expect(view.undoManager === manager)
    }

    @Test("given a responder when asking if it can become first responder then it can")
    func canBecomeFirstResponder() {
        #expect(NoteEditorUndoResponderView().canBecomeFirstResponder)
    }

    @Test("given a responder when reading its key commands then it offers command Z and shift command Z")
    func declaresUndoAndRedoKeyCommands() {
        let (view, _) = makeView()

        let shortcuts = (view.keyCommands ?? []).map { "\($0.input ?? "")-\($0.modifierFlags.rawValue)" }

        #expect(shortcuts.count == 2)
        #expect(shortcuts.contains("z-\(UIKeyModifierFlags.command.rawValue)"))
        #expect(shortcuts.contains("z-\(UIKeyModifierFlags([.command, .shift]).rawValue)"))
    }

    @Test("given command Z when its action runs then the manager undoes")
    func commandZUndoes() throws {
        let (view, _) = makeView()
        let undo = try command(.command, in: view)

        let action = try #require(undo.action)
        view.perform(action)

        #expect(calls.undo == 1)
        #expect(calls.redo == 0)
    }

    @Test("given shift command Z when its action runs then the manager redoes")
    func shiftCommandZRedoes() throws {
        let (view, _) = makeView()
        let redo = try command([.command, .shift], in: view)

        let action = try #require(redo.action)
        view.perform(action)

        #expect(calls.redo == 1)
        #expect(calls.undo == 0)
    }
}
