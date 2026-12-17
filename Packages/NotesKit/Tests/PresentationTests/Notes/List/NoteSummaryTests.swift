import Domain
import SwiftUI
import Testing

@testable import Presentation

/// Resumen de la tarjeta de lista (spec 012, RF-18 a RF-22, RF-29; plan D-10, D-11).
struct NoteSummaryTests {
    private let milk = NoteTask(text: "Leche")
    private let bread = NoteTask(text: "Pan", isDone: true)
    private let long = NoteTask(text: "Llamar a la oficina - planta 2/3")

    /// Todas las tareas caben salvo `long`.
    private func summary(_ blocks: [NoteBlock]) -> NoteSummary {
        NoteSummary(blocks: blocks, fitsInLine: { $0 != long })
    }

    // MARK: - Uniones entre bloques (RF-20 a RF-22)

    @Test("given two texts when summarizing then a line break separates them")
    func textThenText() {
        #expect(summary([.text("Uno"), .text("Dos")]).pieces == [.text("Uno"), .lineBreak, .text("Dos")])
    }

    @Test("given a text and a task when summarizing then the task starts on a new line")
    func textThenTask() {
        #expect(
            summary([.text("Uno"), .task(milk)]).pieces
                == [.text("Uno"), .lineBreak, .checkbox(isDone: false), .task(milk)])
    }

    @Test("given a task and a text when summarizing then the text starts on a new line")
    func taskThenText() {
        #expect(
            summary([.task(bread), .text("Uno")]).pieces
                == [.checkbox(isDone: true), .task(bread), .lineBreak, .text("Uno")])
    }

    @Test("given consecutive tasks that fit when summarizing then a gap separates them")
    func taskThenFittingTask() {
        #expect(
            summary([.task(milk), .task(bread)]).pieces
                == [.checkbox(isDone: false), .task(milk), .gap, .checkbox(isDone: true), .task(bread)])
    }

    @Test("given a task wider than the line after another when summarizing then starts a new line and keeps its spaces")
    func taskThenWideTask() {
        #expect(
            summary([.task(milk), .task(long)]).pieces
                == [.checkbox(isDone: false), .task(milk), .lineBreak, .checkbox(isDone: false), .task(long)])
    }

    @Test("given a task that fits after a wide one when summarizing then a gap separates them")
    func wideTaskThenFittingTask() {
        #expect(
            summary([.task(long), .task(milk)]).pieces
                == [.checkbox(isDone: false), .task(long), .gap, .checkbox(isDone: false), .task(milk)])
    }

    @Test("given tasks when summarizing then asks whether the original task fits")
    func measuresOriginalTask() {
        var measured: [NoteTask] = []

        _ = NoteSummary(blocks: [.text("Uno"), .task(long), .task(bread)]) { task in
            measured.append(task)
            return true
        }

        #expect(measured == [long, bread])
    }

    // MARK: - Tarea que cabe (RF-21, RF-31)

    @Test(
        "given a task that fits when summarizing then it can not be broken inside",
        arguments: [
            ("Pan de molde", "Pan\u{00A0}de\u{00A0}molde"),
            ("correo-e", "correo\u{2060}-\u{2060}e"),
            ("y/o", "y\u{2060}/\u{2060}o"),
            ("9–10", "9\u{2060}–\u{2060}10"),
            ("sí—no", "sí\u{2060}—\u{2060}no"),
            ("a - b", "a\u{00A0}-\u{00A0}b"),
            ("¿Pan?", "¿\u{2060}Pan\u{2060}?"),
            ("Pan?Sí", "Pan\u{2060}?\u{2060}Sí"),
            ("a|b", "a\u{2060}|\u{2060}b"),
            ("Pan…y", "Pan\u{2060}…\u{2060}y"),
            ("😀🎉🍞", "😀\u{2060}🎉\u{2060}🍞"),
            ("Pan🍞ya", "Pan\u{2060}🍞\u{2060}ya"),
            ("Pan 🍞", "Pan\u{00A0}🍞"),
            ("牛乳を買う", "牛\u{2060}乳\u{2060}を\u{2060}買\u{2060}う"),
        ])
    func fittingTaskIsUnbreakable(text: String, expected: String) {
        let summary = summary([.task(NoteTask(text: NoteText(text)))])

        #expect(summary.pieces == [.checkbox(isDone: false), .task(NoteTask(text: NoteText(expected)))])
    }

    @Test(
        "given a task with only letters and digits when summarizing then it has no extra characters",
        arguments: ["Camión", "Cami\u{006F}\u{0301}n", "pingüino", "Ñandú25", "Молоко"])
    func wordIsUnchanged(text: String) {
        let task = NoteTask(text: NoteText(text))

        #expect(summary([.task(task)]).pieces == [.checkbox(isDone: false), .task(task)])
    }

    @Test(
        "given an emoji made of several scalars when summarizing then it is joined only on the outside",
        arguments: [
            // Familia: tres emojis unidos con U+200D.
            "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}",
            // Bandera: dos indicadores regionales.
            "\u{1F1EA}\u{1F1F8}",
        ])
    func composedEmojiStaysWhole(emoji: String) {
        let expected = NoteTask(text: NoteText("a\u{2060}\(emoji)\u{2060}\(emoji)\u{2060}b"))

        #expect(
            summary([.task(NoteTask(text: NoteText("a\(emoji)\(emoji)b")))]).pieces
                == [.checkbox(isDone: false), .task(expected)])
    }

    @Test("given runs with different styles when summarizing then their boundary can not be broken either")
    func runBoundaryIsUnbreakable() {
        let task = NoteTask(text: .styled(("Pan", .bold), ("🍞", []), ("🎉", .underline), ("ya", []), ("mismo", .bold)))

        let expected = NoteTask(
            text: .styled(
                ("Pan", .bold), ("\u{2060}🍞", []), ("\u{2060}🎉", .underline), ("\u{2060}ya", []), ("mismo", .bold)))
        #expect(summary([.task(task)]).pieces == [.checkbox(isDone: false), .task(expected)])
    }

    @Test("given a task wider than the line when summarizing then it is left unchanged")
    func wideTaskIsUnchanged() {
        let task = NoteTask(
            text: .styled(("¿Pan de molde y/o ", .bold), ("bollo?…🍞🎉 ", []), ("牛乳|a-b", .underline)), isDone: true)

        let summary = NoteSummary(blocks: [.task(task)], fitsInLine: { _ in false })

        #expect(summary.pieces == [.checkbox(isDone: true), .task(task)])
    }

    @Test("given a formatted done task that fits when summarizing then keeps its styles, checkbox and status")
    func fittingTaskKeepsStylesAndStatus() {
        let task = NoteTask(
            text: .styled(("Pan de ", .bold), ("molde y/o ", [.underline, .strikethrough]), ("bollo", [])),
            isDone: true)

        let expected = NoteTask(
            text: .styled(
                ("Pan\u{00A0}de\u{00A0}", .bold),
                ("molde\u{00A0}y\u{2060}/\u{2060}o\u{00A0}", [.underline, .strikethrough]),
                ("bollo", [])),
            isDone: true)
        #expect(summary([.task(task)]).pieces == [.checkbox(isDone: true), .task(expected)])
    }

    // MARK: - Líneas vacías (RF-19, RF-22)

    @Test(
        "given blank lines in a text when summarizing then each one carries an invisible character",
        arguments: [
            ("\nUno", "\u{200B}\nUno"),
            ("Uno\n\nDos", "Uno\n\u{200B}\nDos"),
            ("Uno\n\n\nDos", "Uno\n\u{200B}\n\u{200B}\nDos"),
            ("Uno\n", "Uno\n\u{200B}"),
            ("Uno\nDos", "Uno\nDos"),
        ])
    func blankLinesAreMarked(text: String, expected: String) {
        #expect(summary([.text(NoteText(text))]).pieces == [.text(NoteText(expected))])
    }

    @Test("given an empty block between texts when summarizing then it stays as a blank line")
    func emptyBlockIsBlankLine() {
        #expect(
            summary([.text("Uno"), .text(""), .text("Dos")]).pieces
                == [.text("Uno"), .lineBreak, .text("\u{200B}"), .lineBreak, .text("Dos")])
    }

    @Test("given a blank line across formatted runs when summarizing then marks it once and keeps the styles")
    func blankLineAcrossRunsKeepsStyles() {
        let text = NoteText.styled(("Uno\n", .bold), ("\nDos", .underline))

        #expect(
            summary([.text(text)]).pieces
                == [.text(.styled(("Uno\n", .bold), ("\u{200B}\nDos", .underline)))])
    }

    // MARK: - Imágenes (RF-29)

    @Test("given images around texts when summarizing then they are left out")
    func imagesAreLeftOut() {
        #expect(
            summary([.image(.fixture()), .text("Uno"), .image(.fixture()), .text("Dos"), .image(.fixture())]).pieces
                == [.text("Uno"), .lineBreak, .text("Dos")])
    }

    @Test("given an image between two tasks when summarizing then a line break separates the tasks")
    func imageSeparatesTasks() {
        #expect(
            summary([.task(milk), .image(.fixture()), .task(bread)]).pieces
                == [.checkbox(isDone: false), .task(milk), .lineBreak, .checkbox(isDone: true), .task(bread)])
    }

    // MARK: - Sin nada visible

    @Test(
        "given nothing visible when summarizing then it is empty",
        arguments: [
            [],
            [.image(.fixture())],
            [.image(.fixture()), .image(.fixture())],
            [.text("")],
            [.text("  \n\t ")],
            [.text(" "), .image(.fixture()), .text("\n")],
        ] as [[NoteBlock]])
    func nothingVisibleIsEmpty(blocks: [NoteBlock]) {
        let summary = summary(blocks)

        #expect(summary.isEmpty)
        #expect(summary.pieces.isEmpty)
    }

    @Test("given some visible content when summarizing then it is not empty")
    func visibleContentIsNotEmpty() {
        #expect(summary([.text(" "), .task(milk)]).isEmpty == false)
    }
}

/// Ancho de una tarea con su casilla (spec 012, RF-21).
struct NoteTaskMeasureTests {
    private func width(_ text: NoteText, size: DynamicTypeSize = .large) -> CGFloat {
        NoteTaskMeasure(dynamicTypeSize: size).width(of: NoteTask(text: text))
    }

    @Test("given a longer task when measuring then it is wider, and even an empty one counts its checkbox")
    func longerTextIsWider() {
        #expect(width("") > 0)
        #expect(width("Pan") > width(""))
        #expect(width("Pan integral") > width("Pan"))
    }

    @Test("given a larger text size when measuring then the task is wider")
    func largerTypeIsWider() {
        #expect(width("Pan integral", size: .xxxLarge) > width("Pan integral", size: .large))
        #expect(width("Pan integral", size: .accessibility5) > width("Pan integral", size: .xxxLarge))
    }

    @Test("given a bold task when measuring then it is not narrower than the plain one")
    func boldIsNotNarrower() {
        #expect(width(.styled(("Pan integral", .bold))) >= width("Pan integral"))
    }
}

/// Imagen que muestra la tarjeta de lista (spec 012, RF-27, RF-29).
struct NoteFirstImageTests {
    private let first = NoteImage.fixture()
    private let second = NoteImage.fixture()

    @Test("given a note without images when reading the first image then there is none")
    func withoutImages() {
        #expect(Note.fixture(blocks: [.text("Uno"), .task(NoteTask(text: "Dos"))]).firstImage == nil)
        #expect(Note.fixture(blocks: []).firstImage == nil)
    }

    @Test("given a note with one image when reading the first image then returns it")
    func oneImage() {
        #expect(Note.fixture(blocks: [.image(first), .text("Uno")]).firstImage == first)
    }

    @Test("given a note with several images when reading the first image then returns the first in the content")
    func severalImages() {
        #expect(Note.fixture(blocks: [.image(first), .text("Uno"), .image(second)]).firstImage == first)
    }

    @Test("given an image in the middle of the content when reading the first image then returns it")
    func imageInTheMiddle() {
        let note = Note.fixture(blocks: [.text("Uno"), .task(NoteTask(text: "Dos")), .image(second), .text("Tres")])

        #expect(note.firstImage == second)
    }
}
