import Domain
import SwiftUI
import Testing
@testable import Presentation

struct NoteTextAttributedStringTests {
    /// Lo que se ve de un tramo del `AttributedString`: su texto y qué formatos lleva.
    private struct VisibleRun: Equatable {
        let text: String
        let isBold: Bool
        let isUnderlined: Bool
        let isStruckThrough: Bool

        init(_ text: String, bold: Bool = false, underline: Bool = false, strikethrough: Bool = false) {
            self.text = text
            isBold = bold
            isUnderlined = underline
            isStruckThrough = strikethrough
        }
    }

    private func visibleRuns(of attributed: AttributedString) -> [VisibleRun] {
        attributed.runs.map { run in
            VisibleRun(
                String(attributed[run.range].characters),
                bold: run.inlinePresentationIntent == .stronglyEmphasized,
                underline: run.swiftUI.underlineStyle != nil,
                strikethrough: run.swiftUI.strikethroughStyle != nil
            )
        }
    }

    private let mixed = NoteText(runs: [
        NoteTextRun("Lanzamiento: ", styles: .bold),
        NoteTextRun("viernes 12", styles: [.bold, .underline]),
        NoteTextRun("\nRevisar textos", styles: .strikethrough),
        NoteTextRun("\nPreparar prototipo"),
    ])

    @Test("given text with several runs when converting to attributed string then characters equal plain text")
    func charactersEqualPlainText() {
        let attributed = mixed.attributedString

        #expect(String(attributed.characters) == mixed.plainText)
    }

    @Test("given bold run when converting to attributed string then run is strongly emphasized only")
    func boldRun() {
        let text = NoteText(runs: [NoteTextRun("Urgente", styles: .bold)])

        let runs = visibleRuns(of: text.attributedString)

        #expect(runs == [VisibleRun("Urgente", bold: true)])
    }

    @Test("given underlined run when converting to attributed string then run has underline style only")
    func underlinedRun() {
        let text = NoteText(runs: [NoteTextRun("viernes 12", styles: .underline)])

        let runs = visibleRuns(of: text.attributedString)

        #expect(runs == [VisibleRun("viernes 12", underline: true)])
    }

    @Test("given struck through run when converting to attributed string then run has strikethrough style only")
    func struckThroughRun() {
        let text = NoteText(runs: [NoteTextRun("Revisar textos", styles: .strikethrough)])

        let runs = visibleRuns(of: text.attributedString)

        #expect(runs == [VisibleRun("Revisar textos", strikethrough: true)])
    }

    @Test("given plain text when converting to attributed string then run has no presentation intent, underline or strikethrough")
    func plainRun() {
        let text = NoteText("Un café y una libreta.")

        let attributed = text.attributedString

        #expect(visibleRuns(of: attributed) == [VisibleRun("Un café y una libreta.")])
        #expect(attributed.runs.allSatisfy { $0.inlinePresentationIntent == nil })
    }

    @Test("given run with bold, underline and strikethrough when converting to attributed string then run has all three")
    func allStylesCombined() {
        let text = NoteText(runs: [NoteTextRun("Todo", styles: [.bold, .underline, .strikethrough])])

        let runs = visibleRuns(of: text.attributedString)

        #expect(runs == [VisibleRun("Todo", bold: true, underline: true, strikethrough: true)])
    }

    @Test("given runs with different styles and line breaks when converting to attributed string then each run keeps its styles")
    func severalRunsWithLineBreaks() {
        let runs = visibleRuns(of: mixed.attributedString)

        #expect(
            runs == [
                VisibleRun("Lanzamiento: ", bold: true),
                VisibleRun("viernes 12", bold: true, underline: true),
                VisibleRun("\nRevisar textos", strikethrough: true),
                VisibleRun("\nPreparar prototipo"),
            ]
        )
    }

    @Test("given empty text when converting to attributed string then result is empty")
    func emptyText() {
        let attributed = NoteText().attributedString

        #expect(attributed.characters.isEmpty)
        #expect(visibleRuns(of: attributed).isEmpty)
    }

    // MARK: - Tareas (spec 007)

    private let formattedTask = NoteText.styled(("Leche", .bold), (" de avena ", []), ("entera", .underline))

    @Test(
        "given pending task with bold and underline runs when converting to attributed string then keeps each run's format without strikethrough (RF-45)"
    )
    func pendingTaskKeepsFormat() {
        let task = NoteTask(text: formattedTask, isDone: false)

        let runs = visibleRuns(of: task.attributedString)

        #expect(
            runs == [
                VisibleRun("Leche", bold: true),
                VisibleRun(" de avena "),
                VisibleRun("entera", underline: true),
            ]
        )
    }

    @Test(
        "given pending task struck through by the user when converting to attributed string then only that run is struck through (RF-31)"
    )
    func pendingTaskKeepsUserStrikethrough() {
        let task = NoteTask(text: .styled(("Pan", .strikethrough), (" integral", .bold)), isDone: false)

        let runs = visibleRuns(of: task.attributedString)

        #expect(runs == [VisibleRun("Pan", strikethrough: true), VisibleRun(" integral", bold: true)])
    }

    @Test(
        "given completed task with bold and underline runs when converting to attributed string then every run is struck through and keeps its format (RF-44, RF-45)"
    )
    func completedTaskIsStruckThrough() {
        let task = NoteTask(text: formattedTask, isDone: true)

        let runs = visibleRuns(of: task.attributedString)

        #expect(
            runs == [
                VisibleRun("Leche", bold: true, strikethrough: true),
                VisibleRun(" de avena ", strikethrough: true),
                VisibleRun("entera", underline: true, strikethrough: true),
            ]
        )
        #expect(String(task.attributedString.characters) == formattedTask.plainText)
    }

    @Test(
        "given completed task when converting to attributed string then its stored text keeps its own format without the done strikethrough (RF-31)"
    )
    func completedTaskTextIsUnchanged() {
        let task = NoteTask(text: formattedTask, isDone: true)

        _ = task.attributedString

        #expect(task.text == formattedTask)
        #expect(
            visibleRuns(of: task.text.attributedString) == [
                VisibleRun("Leche", bold: true),
                VisibleRun(" de avena "),
                VisibleRun("entera", underline: true),
            ]
        )
    }

    @Test("given empty completed task when converting to attributed string then result is empty")
    func emptyCompletedTask() {
        let attributed = NoteTask(text: "", isDone: true).attributedString

        #expect(attributed.characters.isEmpty)
    }
}
