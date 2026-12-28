import Domain
import UIKit

/// Medidas del PDF (spec 015, plan D-10). En puntos: 72 por pulgada.
enum NotePDFLayout {
    /// A4 vertical, 210 × 297 mm (RF-58).
    static let page = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)
    /// Márgenes de 20 mm.
    static let content = page.insetBy(dx: 56.69, dy: 56.69)
    static let taskIndent: CGFloat = 20
    static let checkboxSide: CGFloat = 10
    static let imageSpacing: CGFloat = 8
    /// Píxeles por punto de una imagen a su tamaño (RF-54, plan D-12).
    static let imagePixelsPerPoint: CGFloat = 2

    /// Tamaño de la imagen en la página: el suyo, reducido con sus proporciones si no cabe (RF-52 a RF-54).
    static func imageSize(_ image: NoteImage) -> CGSize {
        let width = CGFloat(max(image.pixelWidth, 1)) / imagePixelsPerPoint
        let height = CGFloat(max(image.pixelHeight, 1)) / imagePixelsPerPoint
        // Un punto menos de alto: con el alto exacto, el redondeo podría dejarla fuera de la página.
        let scale = min(1, content.width / width, (content.height - 1) / height)
        return CGSize(width: width * scale, height: height * scale)
    }
}

/// Una tarea del PDF. Lleva su posición para que dos tareas vacías seguidas no sean iguales: los
/// atributos iguales y contiguos se leen como uno solo y compartirían la casilla.
struct NotePDFTask: Hashable, Sendable {
    let index: Int
    let isDone: Bool
}

/// Texto con atributos del PDF de una nota (spec 015, RF-44 a RF-51, RF-57, RF-60). Las fuentes tienen
/// tamaño fijo: no dependen del tamaño de texto del sistema.
enum NotePDFText {
    /// En el primer carácter de una tarea: su `NotePDFTask`. Con él se dibuja la casilla (RF-49).
    static let taskKey = NSAttributedString.Key("noteExport.task")
    /// En el hueco de una imagen: su `NoteImage`.
    static let imageKey = NSAttributedString.Key("noteExport.image")

    /// - Parameter omitting: imágenes que no se pueden leer; no dejan hueco (RF-61).
    static func attributedString(
        for document: NoteExportDocument, omitting unreadable: Set<NoteImageID> = []
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        if let title = document.title {
            result.append(line(title, attributes(size: 22, bold: true, spacingAfter: 4)))
        }
        result.append(line(document.details, attributes(size: 10, spacingAfter: 14)))
        for (index, block) in document.blocks.enumerated() {
            switch block {
            case .text(let text):
                append(text, to: result, isTask: false, strikethrough: false)
            case .task(let task):
                let start = result.length
                append(task.text, to: result, isTask: true, strikethrough: task.isDone)
                result.addAttribute(
                    taskKey, value: NotePDFTask(index: index, isDone: task.isDone),
                    range: (result.string as NSString).rangeOfComposedCharacterSequence(at: start))
            case .image(let image) where !unreadable.contains(image.id):
                result.append(placeholder(for: image))
            case .image:
                break
            }
        }
        return result
    }

    // MARK: - Privado

    private static func append(
        _ text: NoteText, to result: NSMutableAttributedString, isTask: Bool, strikethrough: Bool
    ) {
        for run in text.runs {
            var styles = run.styles
            // Solo visual, como en el editor (RF-50).
            if strikethrough { styles.insert(.strikethrough) }
            result.append(NSAttributedString(string: run.text, attributes: attributes(for: styles, isTask: isTask)))
        }
        // El salto cierra el párrafo aunque no haya texto: una tarea vacía también tiene línea (CL-10).
        result.append(NSAttributedString(string: "\n", attributes: attributes(for: [], isTask: isTask)))
    }

    private static func attributes(for styles: NoteTextStyles, isTask: Bool) -> [NSAttributedString.Key: Any] {
        var result = attributes(
            size: 12, bold: styles.contains(.bold), indent: isTask ? NotePDFLayout.taskIndent : 0, spacingAfter: 4)
        if styles.contains(.underline) {
            result[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        if styles.contains(.strikethrough) {
            result[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        }
        return result
    }

    private static func attributes(
        size: CGFloat, bold: Bool = false, indent: CGFloat = 0, spacingAfter: CGFloat
    ) -> [NSAttributedString.Key: Any] {
        let style = NSMutableParagraphStyle()
        style.firstLineHeadIndent = indent
        style.headIndent = indent
        style.lineSpacing = 2
        style.paragraphSpacing = spacingAfter
        return [
            .font: UIFont.systemFont(ofSize: size, weight: bold ? .bold : .regular),
            // Negro puro, no el color de texto del tema (RF-57).
            .foregroundColor: UIColor.black,
            .paragraphStyle: style,
        ]
    }

    private static func line(_ text: String, _ attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
        NSAttributedString(string: text + "\n", attributes: attributes)
    }

    /// Reserva el hueco de la imagen en su propia línea; los píxeles se dibujan aparte (plan D-13).
    private static func placeholder(for image: NoteImage) -> NSAttributedString {
        let attachment = NSTextAttachment()
        // Una imagen vacía: sin ella, UIKit dibuja un icono de documento.
        attachment.image = UIImage()
        attachment.bounds = CGRect(origin: .zero, size: NotePDFLayout.imageSize(image))
        let style = NSMutableParagraphStyle()
        style.paragraphSpacing = NotePDFLayout.imageSpacing
        let result = NSMutableAttributedString(attachment: attachment)
        result.append(NSAttributedString(string: "\n"))
        result.addAttributes(
            [.paragraphStyle: style, .font: UIFont.systemFont(ofSize: 12)],
            range: NSRange(location: 0, length: result.length))
        result.addAttribute(imageKey, value: image, range: NSRange(location: 0, length: 1))
        return result
    }
}
