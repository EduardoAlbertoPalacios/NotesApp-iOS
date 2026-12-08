import Domain
import Testing
import UIKit

@testable import Presentation

/// `UITextView` del título y del contenido: comparten el `undoManager` del editor y marcan los
/// cambios que vienen de pegar o cortar (spec 008, RF-20; plan D-8, D-9).
@MainActor
struct EditorUITextViewTests {
    /// Guarda el origen que tenía la vista al avisar de cada cambio.
    @MainActor
    private final class OriginRecorder: NSObject, UITextViewDelegate {
        var origins: [NoteEditOrigin] = []

        func textViewDidChange(_ textView: UITextView) {
            if let textView = textView as? EditorUITextView {
                origins.append(textView.pendingOrigin)
            }
        }
    }

    @Test("given a shared manager when reading undoManager then the title view returns it")
    func titleViewReturnsSharedManager() {
        let manager = NoteEditorUndoManager()
        let textView = EditorUITextView()

        textView.editorUndoManager = manager

        #expect(textView.undoManager === manager)
    }

    @Test("given a shared manager when reading undoManager then the content view returns it")
    func contentViewReturnsSharedManager() {
        let manager = NoteEditorUndoManager()
        let textView = FormattedUITextView()

        textView.editorUndoManager = manager

        #expect(textView.undoManager === manager)
    }

    @Test("given no shared manager when reading undoManager then it is not an editor manager")
    func withoutSharedManagerUsesDefault() {
        let textView = EditorUITextView()

        #expect(textView.editorUndoManager == nil)
        #expect(!(textView.undoManager is NoteEditorUndoManager))
    }

    @Test("given a new text view when reading the origin then it is the keyboard")
    func originDefaultsToKeyboard() {
        #expect(EditorUITextView().pendingOrigin == .keyboard)
        #expect(FormattedUITextView().pendingOrigin == .keyboard)
    }

    @Test("given selected text when cutting then the change comes from the pasteboard and the origin resets")
    func cutMarksPasteboardOrigin() {
        let recorder = OriginRecorder()
        let textView = EditorUITextView()
        textView.text = "Compras"
        textView.delegate = recorder
        textView.selectedRange = NSRange(location: 0, length: 3)

        textView.cut(nil)

        #expect(textView.text == "pras")
        #expect(recorder.origins == [.pasteboard])
        #expect(textView.pendingOrigin == .keyboard)
    }

    @Test("given a typed change when the text view reports it then the origin is the keyboard")
    func typingKeepsKeyboardOrigin() {
        let recorder = OriginRecorder()
        let textView = EditorUITextView()
        textView.delegate = recorder

        textView.insertText("a")

        #expect(recorder.origins == [.keyboard])
    }
}
