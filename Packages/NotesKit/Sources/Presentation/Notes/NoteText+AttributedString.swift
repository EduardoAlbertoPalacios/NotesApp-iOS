import Domain
import SwiftUI

extension NoteText {
    /// El texto con su negrita, subrayado y tachado para un `Text` de SwiftUI (plan 006, D-11).
    ///
    /// La negrita va como intención de presentación, no como fuente: así respeta el estilo de
    /// texto y el tamaño de Dynamic Type de la vista. El subrayado y el tachado no llevan color
    /// propio, así que usan el del texto, que ya se lee sobre cada color de nota (spec 005).
    var attributedString: AttributedString {
        var result = AttributedString()
        for run in runs {
            var part = AttributedString(run.text)
            if run.styles.contains(.bold) {
                part.inlinePresentationIntent = .stronglyEmphasized
            }
            if run.styles.contains(.underline) {
                part.swiftUI.underlineStyle = .single
            }
            if run.styles.contains(.strikethrough) {
                part.swiftUI.strikethroughStyle = .single
            }
            result += part
        }
        return result
    }
}
