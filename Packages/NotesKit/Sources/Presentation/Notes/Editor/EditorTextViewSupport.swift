import Domain
import UIKit

/// `UITextView` del título y del contenido: comparten el `undoManager` del editor (spec 008,
/// plan D-9) y avisan de si un cambio vino de pegar o cortar (RF-20).
class EditorUITextView: UITextView {
    /// `nil` hasta que la vista lo asigne; entonces sustituye al de `UIKit`.
    var editorUndoManager: NoteEditorUndoManager?
    /// Origen del cambio en curso: `.pasteboard` solo mientras se pega o se corta.
    private(set) var pendingOrigin: NoteEditOrigin = .keyboard

    override var undoManager: UndoManager? { editorUndoManager ?? super.undoManager }

    override func paste(_ sender: Any?) {
        // Solo una imagen en el portapapeles: en el título no se pega nada (spec 010, RF-14, CL-18).
        // El contenido la intercepta antes, en `FormattedUITextView`.
        let pasteboard = UIPasteboard.general
        if pasteboard.hasImages, !pasteboard.hasStrings { return }
        pendingOrigin = .pasteboard
        defer { pendingOrigin = .keyboard }
        super.paste(sender)
    }

    override func cut(_ sender: Any?) {
        pendingOrigin = .pasteboard
        defer { pendingOrigin = .keyboard }
        super.cut(sender)
    }

    /// Tras deshacer o rehacer: pone el cursor en `range`, toma el foco (y con él el teclado) y
    /// desplaza el editor hasta el cursor (RF-40, RF-41, RF-43, RF-44; plan D-10).
    func focusAndReveal(_ range: Range<Int>) {
        let length = (text as NSString).length
        let lower = min(max(range.lowerBound, 0), length)
        let upper = min(max(range.upperBound, lower), length)
        let selection = NSRange(location: lower, length: upper - lower)
        selectedRange = selection
        if !isFirstResponder {
            becomeFirstResponder()
            selectedRange = selection
        }
        // Tras el siguiente pase de diseño: el teclado recién mostrado cambia el área visible.
        Task { @MainActor [weak self] in
            self?.revealSelection()
        }
    }

    private func revealSelection() {
        guard let end = selectedTextRange?.end else { return }
        let caret = caretRect(for: end).insetBy(dx: 0, dy: -24)
        var ancestor = superview
        while let view = ancestor, !(view is UIScrollView) {
            ancestor = view.superview
        }
        guard let scrollView = ancestor as? UIScrollView else { return }
        scrollView.scrollRectToVisible(convert(caret, to: scrollView), animated: true)
    }
}

/// Primer respondedor de la app, si lo hay.
@MainActor
enum FirstResponder {
    private static weak var found: UIResponder?

    static func current() -> UIResponder? {
        found = nil
        let action = #selector(UIResponder.noteEditorCaptureFirstResponder)
        UIApplication.shared.sendAction(action, to: nil, from: nil, for: nil)
        return found
    }

    fileprivate static func capture(_ responder: UIResponder) {
        found = responder
    }
}

extension UIResponder {
    /// Con destino `nil`, `UIKit` envía la acción al primer respondedor.
    @objc func noteEditorCaptureFirstResponder() {
        FirstResponder.capture(self)
    }
}

extension UITextView {
    /// Teclado del tema de la app (spec 011, RF-18, plan D-14). En una nota con color el contenido
    /// se dibuja con el esquema claro, así que sin esto el teclado saldría claro con el tema oscuro.
    /// Si el teclado ya está abierto, se recarga para que cambie al momento.
    func applyKeyboardAppearance(_ appearance: UIKeyboardAppearance) {
        guard keyboardAppearance != appearance else { return }
        keyboardAppearance = appearance
        if isFirstResponder {
            reloadInputViews()
        }
    }
}
