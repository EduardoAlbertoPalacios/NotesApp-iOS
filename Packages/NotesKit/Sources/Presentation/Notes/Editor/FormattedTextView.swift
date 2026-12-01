import Domain
import SwiftUI
import UIKit

/// Campo del contenido con formato (spec 006, plan D-6, D-7).
///
/// Es un `UITextView` con `allowsEditingTextAttributes = false`: así iOS no ofrece formato en el
/// menú de la selección (RF-21), ignora ⌘B/⌘I/⌘U (RF-22) y pega sin el formato de origen, con
/// los `typingAttributes` (RF-23, RF-24). La vista solo traduce: el texto, la selección y los
/// formatos activos viven en `NoteEditorState`.
struct FormattedTextView: UIViewRepresentable {
    let text: NoteText
    /// Selección del estado; `nil` si este bloque no tiene el cursor.
    let selection: Range<Int>?
    let typingStyles: NoteTextStyles
    let color: Color
    let accessibilityID: String
    let onTextChange: (NoteText, Range<Int>) -> Void
    let onSelectionChange: (Range<Int>) -> Void
    let onFocusChange: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> FormattedUITextView {
        let textView = FormattedUITextView()
        textView.allowsEditingTextAttributes = false
        textView.isScrollEnabled = false
        textView.backgroundColor = .clear
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.adjustsFontForContentSizeCategory = true
        textView.font = FormattedTextAttributes.baseFont
        // Sin esto, con el scroll desactivado se expande en horizontal (T-01).
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.accessibilityIdentifier = accessibilityID
        textView.accessibilityLabel = String(localized: "Contenido", bundle: .module)
        textView.delegate = context.coordinator
        context.coordinator.apply(self, to: textView)
        return textView
    }

    func updateUIView(_ textView: FormattedUITextView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.apply(self, to: textView)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: FormattedUITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? UIView.layoutFittingExpandedSize.width
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(size.height, FormattedTextAttributes.baseFont.lineHeight))
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: FormattedTextView
        /// Cambios hechos desde el estado: sus avisos de delegado no son del usuario.
        private var isApplyingState = false
        /// Entre `shouldChangeTextIn` y `textViewDidChange`: la selección viaja con el texto.
        private var isEditingText = false

        init(parent: FormattedTextView) {
            self.parent = parent
        }

        /// Lleva el estado al `UITextView`, tocándolo solo si difiere: reescribirlo en cada
        /// pulsación movería el cursor y rompería el texto en composición (dictado, teclados CJK).
        func apply(_ view: FormattedTextView, to textView: FormattedUITextView) {
            isApplyingState = true
            defer { isApplyingState = false }
            let color = UIColor(view.color)
            if NoteText(attributedString: textView.attributedText) != view.text, textView.markedTextRange == nil {
                let previous = textView.selectedRange
                textView.attributedText = view.text.attributedString(color: color)
                let length = textView.attributedText.length
                textView.selectedRange = NSRange(location: min(previous.location, length), length: 0)
            }
            textView.spokenText = NoteFormatOption.spokenText(of: view.text)
            if let selection = view.selection, textView.isFirstResponder,
                selection.upperBound <= textView.attributedText.length,
                textView.selectedRange != NSRange(selection)
            {
                // Tras aplicar formato a una selección, se mantiene la misma (RF-12).
                textView.selectedRange = NSRange(selection)
            }
            textView.typingAttributes = FormattedTextAttributes.attributes(for: view.typingStyles, color: color)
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
            parent.onTextChange(NoteText(attributedString: textView.attributedText), textView.selectedRange.intRange)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !isApplyingState, !isEditingText, textView.isFirstResponder else { return }
            let range = textView.selectedRange.intRange
            let previous = parent.selection
            parent.onSelectionChange(range)
            // UIKit recalcula los `typingAttributes` a su manera al mover la selección (T-01):
            // se vuelven a poner los del estado, con la misma regla que el ViewModel (RF-16, RF-38).
            let styles = previous == range
                ? parent.typingStyles
                : NoteFormatting.typingStyles(replacing: range, of: parent.text)
            textView.typingAttributes = FormattedTextAttributes.attributes(for: styles, color: UIColor(parent.color))
        }
    }
}

/// `UITextView` cuyo valor accesible antepone las palabras del formato a cada tramo (RF-34, D-12).
final class FormattedUITextView: UITextView {
    var spokenText = ""

    override var accessibilityValue: String? {
        get { spokenText }
        set { super.accessibilityValue = newValue }
    }
}
