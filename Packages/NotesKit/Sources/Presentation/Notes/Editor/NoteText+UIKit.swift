import Domain
import UIKit

/// Traducción entre `NoteText` y el texto con atributos de UIKit que edita `FormattedTextView`
/// (plan 006, D-6, D-11).
enum FormattedTextAttributes {
    /// Fuente del contenido: la misma que el `.body` de SwiftUI, con Dynamic Type.
    static var baseFont: UIFont { UIFont.preferredFont(forTextStyle: .body) }

    static func attributes(for styles: NoteTextStyles, color: UIColor) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font(bold: styles.contains(.bold)),
            .foregroundColor: color,
        ]
        // Sin color propio: el subrayado y el tachado usan el del texto (RNF de apariencia).
        if styles.contains(.underline) {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        if styles.contains(.strikethrough) {
            attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        }
        return attributes
    }

    static func styles(in attributes: [NSAttributedString.Key: Any]) -> NoteTextStyles {
        var styles: NoteTextStyles = []
        if let font = attributes[.font] as? UIFont, font.fontDescriptor.symbolicTraits.contains(.traitBold) {
            styles.insert(.bold)
        }
        if let value = attributes[.underlineStyle] as? Int, value != 0 {
            styles.insert(.underline)
        }
        if let value = attributes[.strikethroughStyle] as? Int, value != 0 {
            styles.insert(.strikethrough)
        }
        return styles
    }

    /// La negrita sale del descriptor de la fuente base, así conserva su estilo de texto y escala.
    private static func font(bold: Bool) -> UIFont {
        let base = baseFont
        guard bold, let descriptor = base.fontDescriptor.withSymbolicTraits(.traitBold) else { return base }
        return UIFont(descriptor: descriptor, size: 0)
    }
}

extension NoteText {
    func attributedString(color: UIColor) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for run in runs {
            result.append(
                NSAttributedString(
                    string: run.text,
                    attributes: FormattedTextAttributes.attributes(for: run.styles, color: color)
                )
            )
        }
        return result
    }

    /// Lee el formato del texto del `UITextView`. Lo que no es negrita, subrayado o tachado
    /// (por ejemplo, la fuente o el color) no cuenta: la spec solo admite esos tres (RF-18).
    init(attributedString: NSAttributedString) {
        var runs: [NoteTextRun] = []
        let string = attributedString.string as NSString
        attributedString.enumerateAttributes(
            in: NSRange(location: 0, length: attributedString.length)
        ) { attributes, range, _ in
            runs.append(NoteTextRun(string.substring(with: range), styles: FormattedTextAttributes.styles(in: attributes)))
        }
        self.init(runs: runs)
    }
}

extension NSRange {
    init(_ range: Range<Int>) {
        self.init(location: range.lowerBound, length: range.count)
    }

    var intRange: Range<Int> { location..<(location + length) }
}
