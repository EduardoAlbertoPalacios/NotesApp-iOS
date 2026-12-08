import SwiftUI
import UIKit

/// Vista invisible que es el primer respondedor mientras ningún campo tiene el cursor, para que
/// agitar, los tres dedos, ⌘Z y ⇧⌘Z funcionen también con el teclado oculto (spec 008, RF-6,
/// RF-11; plan D-10). No muestra teclado: no es un campo de texto.
struct NoteEditorUndoResponder: UIViewRepresentable {
    /// Ningún campo tiene el cursor.
    let isActive: Bool
    let undoManager: NoteEditorUndoManager
    /// Lo que debe responder el `UndoManager`; se aplica fuera de `body`, al actualizar la vista.
    let actions: NoteEditorUndoManager.Actions

    func makeUIView(context: Context) -> NoteEditorUndoResponderView {
        let view = NoteEditorUndoResponderView()
        view.editorUndoManager = undoManager
        view.isAccessibilityElement = false
        undoManager.actions = actions
        return view
    }

    func updateUIView(_ view: NoteEditorUndoResponderView, context: Context) {
        undoManager.actions = actions
        guard isActive, !view.isFirstResponder else { return }
        // En el siguiente ciclo, cuando el campo ya soltó el foco. Solo si nadie más lo tiene:
        // si no, le quitaría el foco a un campo recién tocado (Paso 1 del plan 008).
        Task { @MainActor [weak view] in
            guard let view, view.window != nil, FirstResponder.current() == nil else { return }
            view.becomeFirstResponder()
        }
    }
}

final class NoteEditorUndoResponderView: UIView {
    var editorUndoManager: NoteEditorUndoManager?

    override var undoManager: UndoManager? { editorUndoManager }
    override var canBecomeFirstResponder: Bool { true }

    /// Sin campo de texto, ⌘Z y ⇧⌘Z se declaran aquí (Paso 1 del plan 008).
    override var keyCommands: [UIKeyCommand]? {
        [
            UIKeyCommand(input: "z", modifierFlags: .command, action: #selector(undoCommand)),
            UIKeyCommand(input: "z", modifierFlags: [.command, .shift], action: #selector(redoCommand)),
        ]
    }

    @objc private func undoCommand() {
        editorUndoManager?.undo()
    }

    @objc private func redoCommand() {
        editorUndoManager?.redo()
    }
}
