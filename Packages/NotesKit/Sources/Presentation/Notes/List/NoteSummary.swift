import Domain
import Foundation

/// Resumen del contenido de una nota para su tarjeta de lista (spec 012, RF-18 a RF-22, RF-29;
/// plan D-10, D-11).
///
/// Solo decide qué piezas se muestran y dónde puede cortarse la línea: el límite de cuatro líneas
/// y los puntos suspensivos los pone el sistema al dibujar `pieces` en un solo `Text`
/// (`NoteSummaryText`).
struct NoteSummary: Equatable {
    enum Piece: Equatable {
        case checkbox(isDone: Bool)
        case text(NoteText)
        case task(NoteTask)
        /// Espacios normales entre dos tareas: el único sitio donde puede cortarse la línea (RF-20).
        case gap
        case lineBreak
    }

    private(set) var pieces: [Piece] = []

    /// Sin texto ni tareas: la tarjeta no reserva sitio para el resumen.
    var isEmpty: Bool { pieces.isEmpty }

    /// - Parameter fitsInLine: si la tarea, con su casilla, cabe entera en una línea de la tarjeta.
    init(blocks: [NoteBlock], fitsInLine: (NoteTask) -> Bool) {
        var previousIsTask = false
        for block in blocks {
            switch block {
            case .text(let text):
                if !pieces.isEmpty { pieces.append(.lineBreak) }
                pieces.append(.text(Self.markingBlankLines(text)))
                previousIsTask = false
            case .task(let task):
                let fits = fitsInLine(task)
                if !pieces.isEmpty {
                    // Una tarea más ancha que la línea nunca cabe en lo que queda de la anterior (RF-21).
                    pieces.append(previousIsTask && fits ? .gap : .lineBreak)
                }
                pieces.append(.checkbox(isDone: task.isDone))
                pieces.append(.task(fits ? Self.unbreakable(task) : task))
                previousIsTask = true
            case .image:
                // La primera se muestra arriba de la tarjeta (RF-27, RF-29). Separa las tareas que
                // tiene a los lados: en la nota no son consecutivas.
                previousIsTask = false
            }
        }
        if !blocks.contains(where: Self.hasVisibleContent) { pieces = [] }
    }

    private static func hasVisibleContent(_ block: NoteBlock) -> Bool {
        switch block {
        case .text(let text): !text.plainText.allSatisfy(\.isWhitespace)
        case .task: true
        case .image: false
        }
    }

    /// Una línea vacía lleva un carácter invisible: sin él no salen los puntos suspensivos si la
    /// cuarta línea está en blanco y hay más contenido debajo (RF-19).
    private static func markingBlankLines(_ text: NoteText) -> NoteText {
        var isLineStart = true
        var runs = text.runs.map { run in
            var marked = ""
            for character in run.text {
                if character.isNewline, isLineStart { marked.append(Character.zeroWidthSpace) }
                marked.append(character)
                isLineStart = character.isNewline
            }
            return NoteTextRun(marked, styles: run.styles)
        }
        if isLineStart { runs.append(NoteTextRun(String(Character.zeroWidthSpace))) }
        return NoteText(runs: runs)
    }

    /// La tarea solo puede pasar entera a la línea siguiente: sus espacios son de no separación y
    /// tras un guion o una barra va un carácter que impide el corte (RF-21).
    private static func unbreakable(_ task: NoteTask) -> NoteTask {
        var task = task
        task.text = NoteText(
            runs: task.text.runs.map { run in
                var joined = ""
                for character in run.text {
                    joined.append(character.isWhitespace ? Character.noBreakSpace : character)
                    if character == "-" || character == "/" || character == "–" || character == "—" {
                        joined.append(Character.wordJoiner)
                    }
                }
                return NoteTextRun(joined, styles: run.styles)
            })
        return task
    }
}

extension Character {
    static let zeroWidthSpace: Character = "\u{200B}"
    static let noBreakSpace: Character = "\u{00A0}"
    static let wordJoiner: Character = "\u{2060}"
}

extension Note {
    /// La que muestra la tarjeta de lista (spec 012, RF-27, RF-29).
    var firstImage: NoteImage? {
        for case .image(let image) in blocks { return image }
        return nil
    }
}
