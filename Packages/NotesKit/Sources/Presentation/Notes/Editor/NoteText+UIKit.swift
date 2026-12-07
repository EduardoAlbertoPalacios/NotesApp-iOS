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

    /// Colores del campo, en UIKit.
    struct Palette: Equatable {
        var text: UIColor
        /// Texto de las tareas completadas.
        var secondary: UIColor
        /// Borde de la casilla pendiente.
        var checkbox: UIColor
        /// Relleno de la casilla completada.
        var accent: UIColor
    }

    /// Sangría de las líneas de tarea: el texto empieza a 32 pt, como en el Figma `4:1656`
    /// (spec 007, plan D-8, D-9).
    static let taskIndent: CGFloat = 32

    /// Distancia entre dos tareas seguidas en el Figma `4:1656` (casilla de 20 pt y 16 pt de hueco).
    static let taskRowPitch: CGFloat = 36

    /// Atributos de una línea: los del formato y, en las tareas, la sangría y la separación del
    /// Figma. Una tarea completada se ve tachada y con el
    /// color secundario (spec 007, RF-29, RF-30); son atributos solo visuales.
    static func attributes(
        for styles: NoteTextStyles,
        kind: NoteLineKind,
        palette: Palette
    ) -> [NSAttributedString.Key: Any] {
        var styles = styles
        var color = palette.text
        if case .task(isDone: true) = kind {
            styles.insert(.strikethrough)
            color = palette.secondary
        }
        var attributes = attributes(for: styles, color: color)
        attributes[.paragraphStyle] = paragraphStyle(for: kind)
        return attributes
    }

    private static func paragraphStyle(for kind: NoteLineKind) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        guard kind.isTask else { return style }
        style.firstLineHeadIndent = taskIndent
        style.headIndent = taskIndent
        // Con el tamaño de texto por defecto, una tarea cada 36 pt; con tamaños mayores, sin hueco
        // extra. La zona táctil de la casilla mide 44 × 44 pt igualmente (RNF de tamaño táctil).
        style.paragraphSpacingBefore = max(0, taskRowPitch - baseFont.lineHeight)
        return style
    }

    /// Todo el contenido, línea a línea, con el `\n` de cada línea con los atributos de su línea.
    static func attributedString(for content: NoteContent, palette: Palette) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let lines = content.lines
        for (index, (line, kind)) in zip(lines, content.lineKinds).enumerated() {
            for run in line.runs {
                let runAttributes = attributes(for: run.styles, kind: kind, palette: palette)
                result.append(NSAttributedString(string: run.text, attributes: runAttributes))
            }
            // Una línea final vacía no tiene caracteres: su sangría la dan los `typingAttributes`.
            if index < lines.count - 1 {
                let newlineAttributes = attributes(for: [], kind: kind, palette: palette)
                result.append(NSAttributedString(string: "\n", attributes: newlineAttributes))
            }
        }
        return result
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
