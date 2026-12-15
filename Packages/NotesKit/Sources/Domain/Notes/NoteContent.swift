import Foundation

/// Qué es cada línea del contenido (spec 007).
public enum NoteLineKind: Hashable, Sendable {
    case text
    case task(isDone: Bool)
    /// Una imagen: la línea solo contiene `NoteImages.marker` (spec 010, plan D-2).
    case image(NoteImage)

    public var isTask: Bool {
        if case .task = self { true } else { false }
    }

    public var isImage: Bool {
        if case .image = self { true } else { false }
    }
}

/// El contenido de una nota tal como se edita: todo el texto, con las líneas separadas por
/// `\n`, y el tipo de cada línea (plan 007, D-1).
///
/// Un solo `NoteText` hace que los offsets UTF-16 coincidan con los del campo de texto, y que
/// el formato de la spec 006 se aplique igual a una selección de varias líneas.
public struct NoteContent: Hashable, Sendable {
    public private(set) var text: NoteText
    /// Uno por línea de `text`, en orden.
    public private(set) var lineKinds: [NoteLineKind]

    /// Si faltan tipos, las líneas sin tipo son texto; si sobran, se descartan.
    public init(text: NoteText, lineKinds: [NoteLineKind]) {
        self.text = text
        let count = text.lines.count
        self.lineKinds = Array(
            (lineKinds + Array(repeating: .text, count: max(0, count - lineKinds.count))).prefix(count))
    }

    /// Contenido a partir de los bloques guardados (D-2): cada bloque de texto aporta sus líneas
    /// y cada tarea, una línea. Sin bloques, una línea de texto vacía.
    public init(blocks: [NoteBlock]) {
        var lines: [NoteText] = []
        var kinds: [NoteLineKind] = []
        for block in blocks {
            switch block {
            case .text(let text):
                let blockLines = text.lines
                lines += blockLines
                kinds += Array(repeating: .text, count: blockLines.count)
            case .task(let task):
                // Una tarea no debería tener saltos de línea; si los tiene, cada trozo es una tarea.
                let taskLines = task.text.lines
                lines += taskLines
                kinds += Array(repeating: .task(isDone: task.isDone), count: taskLines.count)
            case .image(let image):
                lines.append(NoteImages.markerText)
                kinds.append(.image(image))
            }
        }
        if lines.isEmpty {
            lines = [NoteText()]
            kinds = [.text]
        }
        self.init(text: .joined(lines: lines), lineKinds: kinds)
    }

    /// Los bloques que se guardan (D-2): las líneas de texto seguidas forman un bloque de texto
    /// y cada tarea es un bloque de tarea.
    public var blocks: [NoteBlock] {
        var blocks: [NoteBlock] = []
        var pendingText: [NoteText] = []
        func flushText() {
            guard !pendingText.isEmpty else { return }
            blocks.append(.text(.joined(lines: pendingText)))
            pendingText = []
        }
        for (line, kind) in zip(lines, lineKinds) {
            switch kind {
            case .text:
                pendingText.append(line)
            case .task(let isDone):
                flushText()
                blocks.append(.task(NoteTask(text: line, isDone: isDone)))
            case .image(let image):
                flushText()
                blocks.append(.image(image))
            }
        }
        flushText()
        return blocks
    }

    /// El texto de cada línea, con su formato y sin el `\n`.
    public var lines: [NoteText] { text.lines }

    /// Rango UTF-16 de cada línea, sin el `\n` final.
    public var lineRanges: [Range<Int>] {
        var result: [Range<Int>] = []
        var start = 0
        for (index, unit) in text.plainText.utf16.enumerated() where unit == NoteText.newline {
            result.append(start..<index)
            start = index + 1
        }
        result.append(start..<text.length)
        return result
    }

    /// Línea que contiene el offset; el offset de un `\n` pertenece a la línea que termina en él.
    public func line(at offset: Int) -> Int {
        let ranges = lineRanges
        return ranges.firstIndex { offset <= $0.upperBound } ?? ranges.count - 1
    }
}
