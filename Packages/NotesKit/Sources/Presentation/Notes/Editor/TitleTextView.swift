import Domain
import SwiftUI
import UIKit

/// Título de la nota: un `UITextView` multilínea en texto plano (spec 006, RF-19). Sustituye al
/// `TextField` de SwiftUI porque el historial de deshacer necesita compartir `undoManager`,
/// saber si un cambio vino de pegar o cortar y leer y poner el cursor (spec 008, plan D-8).
struct TitleTextView: UIViewRepresentable {
    let text: String
    let cursorRequest: NoteEditorCursorRequest?
    let textColor: Color
    /// Teclado del tema de la app (spec 011, RF-18).
    let keyboardAppearance: UIKeyboardAppearance
    let undoManager: NoteEditorUndoManager
    let onTextChange: (String, Range<Int>, NoteEditOrigin) -> Void
    let onSelectionChange: (Range<Int>) -> Void
    let onFocusChange: (Bool) -> Void

    /// `largeTitle` en negrita, como el `TextField` al que sustituye.
    static var font: UIFont {
        let base = UIFont.preferredFont(forTextStyle: .largeTitle)
        let descriptor = base.fontDescriptor.withSymbolicTraits(.traitBold) ?? base.fontDescriptor
        return UIFontMetrics(forTextStyle: .largeTitle).scaledFont(
            for: UIFont(descriptor: descriptor, size: descriptor.pointSize))
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> EditorUITextView {
        let textView = EditorUITextView()
        textView.editorUndoManager = undoManager
        textView.allowsEditingTextAttributes = false
        textView.isScrollEnabled = false
        textView.backgroundColor = .clear
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.adjustsFontForContentSizeCategory = true
        textView.font = Self.font
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.accessibilityIdentifier = NoteEditorAccessibilityID.titleField
        textView.accessibilityLabel = String(localized: "Título", bundle: .module)
        textView.delegate = context.coordinator
        context.coordinator.apply(self, to: textView)
        return textView
    }

    func updateUIView(_ textView: EditorUITextView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.apply(self, to: textView)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: EditorUITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? UIView.layoutFittingExpandedSize.width
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(size.height, Self.font.lineHeight))
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: TitleTextView
        private var isApplyingState = false
        /// Entre `shouldChangeTextIn` y `textViewDidChange`: la selección viaja con el texto.
        private var isEditingText = false
        private var appliedCursorRequestID: Int?

        init(parent: TitleTextView) {
            self.parent = parent
        }

        func apply(_ view: TitleTextView, to textView: EditorUITextView) {
            isApplyingState = true
            defer { isApplyingState = false }
            textView.textColor = UIColor(view.textColor)
            textView.applyKeyboardAppearance(view.keyboardAppearance)
            // Reescribir el texto en cada pulsación movería el cursor y rompería la composición.
            if textView.markedTextRange == nil, textView.text != view.text {
                textView.text = view.text
            }
            if let request = view.cursorRequest, request.id != appliedCursorRequestID {
                appliedCursorRequestID = request.id
                if case .title(let range) = request.cursor {
                    textView.focusAndReveal(range)
                }
            }
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            parent.onFocusChange(true)
            parent.onSelectionChange(textView.selectedRange.intRange)
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            parent.onFocusChange(false)
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            isEditingText = true
            return true
        }

        func textViewDidChange(_ textView: UITextView) {
            isEditingText = false
            guard !isApplyingState else { return }
            let origin = (textView as? EditorUITextView)?.pendingOrigin ?? .keyboard
            parent.onTextChange(textView.text, textView.selectedRange.intRange, origin)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !isApplyingState, !isEditingText, textView.isFirstResponder else { return }
            parent.onSelectionChange(textView.selectedRange.intRange)
        }
    }
}
