import Foundation

/// Reglas del formato de texto (spec 006). Sin estado: el ViewModel las usa directamente.
///
/// Los rangos y posiciones son offsets UTF-16 del texto plano, la unidad de las selecciones
/// en iOS. Un rango que se sale del texto se recorta al texto, y uno que corta un carácter
/// (por ejemplo, un emoji) se amplía hasta abarcarlo entero.
public enum NoteFormatting {
    /// Aplica `style` a todo el rango si algún carácter no lo tiene (RF-9), o lo quita de todo
    /// el rango si ya lo tienen todos (RF-10). Los demás formatos no cambian (RF-11).
    /// Un rango vacío deja el texto igual.
    public static func toggle(_ style: NoteTextStyles, in range: Range<Int>, of text: NoteText) -> NoteText {
        let range = clamped(range, to: text)
        guard !range.isEmpty else { return text }
        let removing = fullyApplied(in: range, of: text).isSuperset(of: style)
        var runs: [NoteTextRun] = []
        var offset = 0
        for run in text.runs {
            let length = run.text.utf16.count
            let runRange = offset..<(offset + length)
            offset += length
            let overlap = runRange.clamped(to: range)
            guard !overlap.isEmpty else {
                runs.append(run)
                continue
            }
            let local = { (bound: Int) in bound - runRange.lowerBound }
            // Con el rango ajustado a caracteres enteros los cortes siempre son válidos; si no lo
            // fueran, se deja el texto igual antes que perder parte de lo escrito.
            guard let before = NoteText.slice(run.text, 0..<local(overlap.lowerBound)),
                let inside = NoteText.slice(run.text, local(overlap.lowerBound)..<local(overlap.upperBound)),
                let after = NoteText.slice(run.text, local(overlap.upperBound)..<length)
            else { return text }
            var styles = run.styles
            if removing { styles.subtract(style) } else { styles.formUnion(style) }
            runs.append(NoteTextRun(before, styles: run.styles))
            runs.append(NoteTextRun(inside, styles: styles))
            runs.append(NoteTextRun(after, styles: run.styles))
        }
        return NoteText(runs: runs)
    }

    /// Formatos que tienen todos los caracteres del rango: los que el menú marca como activos
    /// con una selección (RF-7). Un rango vacío no tiene ninguno.
    ///
    /// Los saltos de línea no cuentan: no se ven, y entre las líneas del contenido nunca llevan
    /// formato (spec 007, plan D-1). Si no, una selección de varias líneas toda en negrita no
    /// marcaría "Negrita" y elegirla la aplicaría en lugar de quitarla.
    public static func fullyApplied(in range: Range<Int>, of text: NoteText) -> NoteTextStyles {
        let range = clamped(range, to: text)
        guard !range.isEmpty else { return [] }
        var result: NoteTextStyles = [.bold, .underline, .strikethrough]
        var hasVisibleText = false
        var offset = 0
        for run in text.runs {
            let length = run.text.utf16.count
            let overlap = (offset..<(offset + length)).clamped(to: range)
            if !overlap.isEmpty {
                let local = (overlap.lowerBound - offset)..<(overlap.upperBound - offset)
                let part = NoteText.slice(run.text, local) ?? run.text
                // Ni los saltos de línea ni el U+FFFC de una imagen son texto visible (spec 010, RF-42).
                if part.contains(where: { !$0.isNewline && $0 != NoteImages.marker }) {
                    result.formIntersection(run.styles)
                    hasVisibleText = true
                }
            }
            offset += length
        }
        return hasVisibleText ? result : []
    }

    /// Formatos activos al poner el cursor en `position`: los del carácter inmediatamente
    /// anterior (RF-16), o ninguno al inicio del texto (RF-17).
    static func typingStyles(at position: Int, of text: NoteText) -> NoteTextStyles {
        let position = min(max(position, 0), text.utf16Count)
        guard position > 0 else { return [] }
        var offset = 0
        for run in text.runs {
            offset += run.text.utf16.count
            if position <= offset { return run.styles }
        }
        return []
    }

    /// Formatos de lo que se escriba sobre una selección: los de su primer carácter (RF-38).
    /// Con un rango vacío, los del carácter anterior al cursor (RF-16, RF-17).
    public static func typingStyles(replacing range: Range<Int>, of text: NoteText) -> NoteTextStyles {
        let range = clamped(range, to: text)
        guard !range.isEmpty else { return typingStyles(at: range.lowerBound, of: text) }
        // El carácter anterior a `lowerBound + 1` es el primero de la selección: los tramos
        // siempre empiezan y acaban en caracteres enteros, así que basta con una unidad UTF-16.
        return typingStyles(at: range.lowerBound + 1, of: text)
    }

    /// Recorta el rango al texto y lo amplía a caracteres enteros: una selección nunca parte
    /// un emoji ni una letra con su tilde combinada.
    private static func clamped(_ range: Range<Int>, to text: NoteText) -> Range<Int> {
        let clamped = range.clamped(to: 0..<text.utf16Count)
        guard !clamped.isEmpty else { return clamped }
        let expanded = (text.plainText as NSString).rangeOfComposedCharacterSequences(
            for: NSRange(location: clamped.lowerBound, length: clamped.count)
        )
        return expanded.location..<(expanded.location + expanded.length)
    }
}
