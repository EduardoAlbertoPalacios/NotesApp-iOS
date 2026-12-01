import Foundation

/// Formatos que se pueden aplicar al contenido de una nota (spec 006).
public struct NoteTextStyles: OptionSet, Hashable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let bold = NoteTextStyles(rawValue: 1 << 0)
    public static let underline = NoteTextStyles(rawValue: 1 << 1)
    public static let strikethrough = NoteTextStyles(rawValue: 1 << 2)

    /// Los formatos en el orden del menú (spec 006, RF-4).
    public static let allStyles: [NoteTextStyles] = [.bold, .underline, .strikethrough]
}

/// Un tramo de texto con los mismos formatos.
public struct NoteTextRun: Hashable, Sendable {
    public var text: String
    public var styles: NoteTextStyles

    public init(_ text: String, styles: NoteTextStyles = []) {
        self.text = text
        self.styles = styles
    }
}

/// Texto del contenido de una nota, con su formato (spec 006, D-1).
///
/// Siempre está normalizado (D-2): sin tramos vacíos y sin dos tramos seguidos con los mismos
/// formatos. Así dos textos que se ven igual son iguales con `==`, y `SaveNoteUseCase` no ve
/// cambios cuando solo se activó un formato sin escribir (RF-27).
public struct NoteText: Hashable, Sendable {
    public private(set) var runs: [NoteTextRun]

    /// Texto sin formato.
    public init(_ plainText: String = "") {
        self.init(runs: [NoteTextRun(plainText)])
    }

    public init(runs: [NoteTextRun]) {
        self.runs = Self.normalized(runs)
    }

    /// El texto sin formato: lo que se busca, se lee en la tarjeta y decide si la nota está vacía.
    public var plainText: String {
        runs.map(\.text).joined()
    }

    /// `true` si ningún tramo tiene formato.
    public var isPlain: Bool {
        runs.allSatisfy { $0.styles.isEmpty }
    }

    private static func normalized(_ runs: [NoteTextRun]) -> [NoteTextRun] {
        var result: [NoteTextRun] = []
        for run in runs where !run.text.isEmpty {
            if let last = result.last, last.styles == run.styles {
                result[result.count - 1].text += run.text
            } else {
                result.append(run)
            }
        }
        return result
    }
}

extension NoteText: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self.init(value)
    }
}

// MARK: - Rangos UTF-16

/// Un tramo con formato expresado como rango de offsets UTF-16 del texto plano (plan 006, D-3).
public struct NoteTextStyledRange: Hashable, Sendable {
    public var range: Range<Int>
    public var styles: NoteTextStyles

    public init(range: Range<Int>, styles: NoteTextStyles) {
        self.range = range
        self.styles = styles
    }
}

extension NoteText {
    /// Longitud en unidades UTF-16, la unidad de las selecciones de texto en iOS.
    public var utf16Count: Int {
        runs.reduce(0) { $0 + $1.text.utf16.count }
    }

    /// Los tramos con formato, en orden y sin solaparse. Los tramos sin formato no aparecen.
    public var styledRanges: [NoteTextStyledRange] {
        var result: [NoteTextStyledRange] = []
        var offset = 0
        for run in runs {
            let length = run.text.utf16.count
            if !run.styles.isEmpty {
                result.append(NoteTextStyledRange(range: offset..<(offset + length), styles: run.styles))
            }
            offset += length
        }
        return result
    }

    /// Reconstruye un texto a partir de su texto plano y sus tramos con formato.
    /// Devuelve `nil` si un tramo está vacío, se sale del texto, se solapa con otro, no va en
    /// orden o corta un carácter por la mitad: son datos que no pudo producir `styledRanges`.
    public init?(plainText: String, styledRanges: [NoteTextStyledRange]) {
        let utf16 = plainText.utf16
        var runs: [NoteTextRun] = []
        var cursor = 0
        for styled in styledRanges {
            let range = styled.range
            guard !range.isEmpty, range.lowerBound >= cursor, range.upperBound <= utf16.count,
                let plain = Self.slice(plainText, cursor..<range.lowerBound),
                let formatted = Self.slice(plainText, range)
            else { return nil }
            runs.append(NoteTextRun(plain))
            runs.append(NoteTextRun(formatted, styles: styled.styles))
            cursor = range.upperBound
        }
        guard let rest = Self.slice(plainText, cursor..<utf16.count) else { return nil }
        runs.append(NoteTextRun(rest))
        self.init(runs: runs)
    }

    /// El fragmento entre dos offsets UTF-16, o `nil` si alguno cae dentro de un carácter.
    static func slice(_ text: String, _ range: Range<Int>) -> String? {
        let utf16 = text.utf16
        let lower = utf16.index(utf16.startIndex, offsetBy: range.lowerBound)
        let upper = utf16.index(utf16.startIndex, offsetBy: range.upperBound)
        guard let start = lower.samePosition(in: text.unicodeScalars),
            let end = upper.samePosition(in: text.unicodeScalars)
        else { return nil }
        return String(text.unicodeScalars[start..<end])
    }
}
