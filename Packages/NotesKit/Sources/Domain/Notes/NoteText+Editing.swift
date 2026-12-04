import Foundation

/// Operaciones de edición sobre `NoteText` con offsets UTF-16 (plan 007, D-1, D-6).
extension NoteText {
    /// Longitud en unidades UTF-16, la unidad de las selecciones de texto en iOS.
    public var length: Int { utf16Count }

    /// El fragmento del rango, con su formato. El rango se recorta al texto.
    public func subtext(_ range: Range<Int>) -> NoteText {
        let range = range.clamped(to: 0..<utf16Count)
        guard !range.isEmpty else { return NoteText() }
        var result: [NoteTextRun] = []
        var offset = 0
        for run in runs {
            let length = run.text.utf16.count
            let overlap = (offset..<(offset + length)).clamped(to: range)
            if !overlap.isEmpty {
                let local = (overlap.lowerBound - offset)..<(overlap.upperBound - offset)
                result.append(NoteTextRun(Self.utf16Slice(run.text, local), styles: run.styles))
            }
            offset += length
        }
        return NoteText(runs: result)
    }

    /// Sustituye el rango por `replacement`, que conserva su propio formato.
    public func replacing(_ range: Range<Int>, with replacement: NoteText) -> NoteText {
        let range = range.clamped(to: 0..<utf16Count)
        return subtext(0..<range.lowerBound) + replacement + subtext(range.upperBound..<utf16Count)
    }

    public static func + (lhs: NoteText, rhs: NoteText) -> NoteText {
        NoteText(runs: lhs.runs + rhs.runs)
    }

    /// Las líneas del texto, separadas por `\n` (sin incluirlo), cada una con su formato.
    /// Un texto vacío tiene una línea vacía.
    public var lines: [NoteText] {
        var result: [NoteText] = []
        var start = 0
        for (index, unit) in plainText.utf16.enumerated() where unit == Self.newline {
            result.append(subtext(start..<index))
            start = index + 1
        }
        result.append(subtext(start..<utf16Count))
        return result
    }

    /// Une líneas con `\n` sin formato entre ellas.
    public static func joined(lines: [NoteText]) -> NoteText {
        var runs: [NoteTextRun] = []
        for (index, line) in lines.enumerated() {
            if index > 0 { runs.append(NoteTextRun("\n")) }
            runs += line.runs
        }
        return NoteText(runs: runs)
    }

    static let newline = "\n".utf16.first ?? 10

    /// Corta por offsets UTF-16. Si un extremo cae dentro de un carácter (no debería: los
    /// rangos vienen de selecciones de iOS), se decodifica igualmente sin perder el resto.
    private static func utf16Slice(_ text: String, _ range: Range<Int>) -> String {
        if let slice = slice(text, range) { return slice }
        let units = Array(text.utf16)[range]
        return String(decoding: units, as: UTF16.self)
    }
}
