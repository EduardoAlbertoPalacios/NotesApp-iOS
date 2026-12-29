import Domain
import Foundation
import Testing
import UIKit

@testable import Data

/// Texto con atributos del PDF, antes de dibujar (spec 015, RF-44 a RF-54, RF-57, RF-60, RF-61).
struct NotePDFTextTests {
    private func attributes(of text: String, in string: NSAttributedString) throws -> [NSAttributedString.Key: Any] {
        let range = (string.string as NSString).range(of: text)
        try #require(range.location != NSNotFound)
        return string.attributes(at: range.location, effectiveRange: nil)
    }

    private func font(of text: String, in string: NSAttributedString) throws -> UIFont {
        try #require(try attributes(of: text, in: string)[.font] as? UIFont)
    }

    private func isBold(_ font: UIFont) -> Bool {
        font.fontDescriptor.symbolicTraits.contains(.traitBold)
    }

    /// Los valores que se leen al enumerar `taskKey`, igual que hace el generador.
    private func tasks(in string: NSAttributedString) -> [NotePDFTask] {
        var result: [NotePDFTask] = []
        string.enumerateAttribute(NotePDFText.taskKey, in: NSRange(location: 0, length: string.length)) { value, _, _ in
            if let task = value as? NotePDFTask { result.append(task) }
        }
        return result
    }

    private func images(in string: NSAttributedString) -> [NoteImage] {
        var result: [NoteImage] = []
        string.enumerateAttribute(NotePDFText.imageKey, in: NSRange(location: 0, length: string.length)) {
            value, _, _ in
            if let image = value as? NoteImage { result.append(image) }
        }
        return result
    }

    // MARK: - Encabezado

    @Test("given title, details and blocks when composing then they follow that order, one per line")
    func order() {
        let string = NotePDFText.attributedString(
            for: .fixture(
                title: "Compra", details: "Trabajo · 12 nov 2026, 10:30",
                blocks: [.text("Uno"), .task(NoteTask(text: "Dos")), .text(""), .text("Tres")]))

        #expect(string.string == "Compra\nTrabajo · 12 nov 2026, 10:30\nUno\nDos\n\nTres\n")
    }

    @Test("given no title when composing then starts with the details (RF-45)")
    func withoutTitle() {
        let string = NotePDFText.attributedString(for: .fixture(title: nil, blocks: [.text("Uno")]))

        #expect(string.string == "12 nov 2026, 10:30\nUno\n")
    }

    @Test("given a note when composing then font sizes are fixed and only the title is bold (RF-60, D-10)")
    func fonts() throws {
        let string = NotePDFText.attributedString(
            for: .fixture(title: "Compra", blocks: [.text("Uno"), .task(NoteTask(text: "Dos"))]))

        let title = try font(of: "Compra", in: string)
        let details = try font(of: "12 nov", in: string)
        let text = try font(of: "Uno", in: string)
        let task = try font(of: "Dos", in: string)

        #expect([title, details, text, task].map(\.pointSize) == [22, 10, 12, 12])
        #expect([title, details, text, task].map(isBold) == [true, false, false, false])
    }

    @Test("given a note when composing then all its text is black (RF-57)")
    func blackText() {
        let string = NotePDFText.attributedString(
            for: .fixture(
                title: "Compra", blocks: [.text(.formattedFixture), .task(NoteTask(text: "Dos", isDone: true))]))

        string.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: string.length)) { value, _, _ in
            #expect(value as? UIColor == .black)
        }
    }

    // MARK: - Formato

    @Test("given styled runs when composing then each keeps only its bold, underline and strikethrough (RF-48)")
    func styles() throws {
        let string = NotePDFText.attributedString(for: .fixture(blocks: [.text(.formattedFixture)]))

        let bold = try attributes(of: "Reunión", in: string)
        let plain = try attributes(of: " con ", in: string)
        let lines = try attributes(of: "el equipo", in: string)

        #expect(isBold(try font(of: "Reunión", in: string)))
        #expect(bold[.underlineStyle] == nil && bold[.strikethroughStyle] == nil)
        #expect(!isBold(try font(of: " con ", in: string)))
        #expect(plain[.underlineStyle] == nil && plain[.strikethroughStyle] == nil)
        #expect(!isBold(try font(of: "el equipo", in: string)))
        #expect(lines[.underlineStyle] as? Int == NSUnderlineStyle.single.rawValue)
        #expect(lines[.strikethroughStyle] as? Int == NSUnderlineStyle.single.rawValue)
    }

    @Test("given a done task when composing then its whole text is struck through and keeps its styles (RF-50)")
    func doneTask() throws {
        let text = NoteText(runs: [NoteTextRun("Leche", styles: [.bold, .underline]), NoteTextRun(" entera")])
        let string = NotePDFText.attributedString(for: .fixture(blocks: [.task(NoteTask(text: text, isDone: true))]))

        let styled = try attributes(of: "Leche", in: string)
        let plain = try attributes(of: " entera", in: string)

        #expect(isBold(try font(of: "Leche", in: string)))
        #expect(styled[.underlineStyle] as? Int == NSUnderlineStyle.single.rawValue)
        #expect(styled[.strikethroughStyle] as? Int == NSUnderlineStyle.single.rawValue)
        #expect(plain[.strikethroughStyle] as? Int == NSUnderlineStyle.single.rawValue)
        #expect(plain[.underlineStyle] == nil)
    }

    @Test("given a pending task when composing then only its own strikethrough is kept")
    func pendingTask() throws {
        let text = NoteText(runs: [NoteTextRun("Leche"), NoteTextRun("Pan", styles: .strikethrough)])
        let string = NotePDFText.attributedString(for: .fixture(blocks: [.task(NoteTask(text: text))]))

        #expect(try attributes(of: "Leche", in: string)[.strikethroughStyle] == nil)
        #expect(try attributes(of: "Pan", in: string)[.strikethroughStyle] as? Int == NSUnderlineStyle.single.rawValue)
    }

    @Test("given a task and a text when composing then only the task is indented, in all its lines")
    func taskIndent() throws {
        let string = NotePDFText.attributedString(
            for: .fixture(blocks: [.task(NoteTask(text: "Leche")), .text("Fin")]))

        let task = try #require(try attributes(of: "Leche", in: string)[.paragraphStyle] as? NSParagraphStyle)
        let text = try #require(try attributes(of: "Fin", in: string)[.paragraphStyle] as? NSParagraphStyle)

        #expect(task.firstLineHeadIndent == NotePDFLayout.taskIndent)
        #expect(task.headIndent == NotePDFLayout.taskIndent)
        #expect(text.firstLineHeadIndent == 0)
        #expect(text.headIndent == 0)
    }

    // MARK: - Casillas

    @Test(
        "given consecutive tasks, some empty, when enumerating the task key then each one has its own (CL-10)",
        arguments: [
            [NoteTask(text: ""), NoteTask(text: "")],
            [NoteTask(text: ""), NoteTask(text: "Leche")],
            [NoteTask(text: "Leche"), NoteTask(text: "")],
            [NoteTask(text: "", isDone: true), NoteTask(text: "", isDone: true), NoteTask(text: "", isDone: true)],
            [NoteTask(text: "👨‍👩‍👧‍👦", isDone: true), NoteTask(text: "a")],
        ]
    )
    func consecutiveTasks(tasks: [NoteTask]) {
        let string = NotePDFText.attributedString(for: .fixture(blocks: tasks.map(NoteBlock.task)))

        let expected = tasks.enumerated().map { NotePDFTask(index: $0.offset, isDone: $0.element.isDone) }
        #expect(self.tasks(in: string) == expected)
    }

    @Test("given a task with several styles when enumerating the task key then it has only one checkbox")
    func styledTaskHasOneCheckbox() {
        let string = NotePDFText.attributedString(
            for: .fixture(blocks: [.text("Antes"), .task(NoteTask(text: .formattedFixture)), .text("Después")]))

        #expect(tasks(in: string) == [NotePDFTask(index: 1, isDone: false)])
    }

    // MARK: - Imágenes

    @Test("given images when composing then each has its own line, in its place (RF-51)")
    func imagesInPlace() {
        let first = NoteImage(pixelWidth: 40, pixelHeight: 20)
        let second = NoteImage(pixelWidth: 20, pixelHeight: 40)

        let string = NotePDFText.attributedString(
            for: .fixture(details: "D", blocks: [.text("Uno"), .image(first), .text("Dos"), .image(second)]))

        #expect(string.string == "D\nUno\n\u{FFFC}\nDos\n\u{FFFC}\n")
        #expect(images(in: string) == [first, second])
    }

    @Test("given an unreadable image when composing then it leaves no gap (RF-61)")
    func omitsUnreadable() {
        let missing = NoteImage(pixelWidth: 40, pixelHeight: 20)
        let kept = NoteImage(pixelWidth: 20, pixelHeight: 40)

        let string = NotePDFText.attributedString(
            for: .fixture(details: "D", blocks: [.image(missing), .text("Uno"), .image(kept)]), omitting: [missing.id])

        #expect(string.string == "D\nUno\n\u{FFFC}\n")
        #expect(images(in: string) == [kept])
    }

    // MARK: - Tamaño de las imágenes

    @Test("given a small image when measuring then has two pixels per point and is not enlarged (RF-54)")
    func smallImage() {
        #expect(
            NotePDFLayout.imageSize(NoteImage(pixelWidth: 40, pixelHeight: 20)) == CGSize(width: 20, height: 10))
    }

    @Test("given a wide image when measuring then is reduced to the content width with its proportions (RF-52)")
    func wideImage() {
        let size = NotePDFLayout.imageSize(NoteImage(pixelWidth: 4_000, pixelHeight: 1_000))

        #expect(abs(size.width - NotePDFLayout.content.width) < 0.01)
        #expect(abs(size.width / size.height - 4) < 0.01)
    }

    @Test("given a very tall image when measuring then fits in one page with its proportions (RF-53, CL-11)")
    func tallImage() {
        let size = NotePDFLayout.imageSize(NoteImage(pixelWidth: 1_000, pixelHeight: 20_000))

        #expect(size.height <= NotePDFLayout.content.height)
        #expect(size.height > NotePDFLayout.content.height - 2)
        #expect(abs(size.height / size.width - 20) < 0.01)
    }

    @Test("given an image without a valid size when measuring then the size is still positive")
    func invalidSize() {
        let size = NotePDFLayout.imageSize(NoteImage(pixelWidth: 0, pixelHeight: 0))

        #expect(size.width > 0)
        #expect(size.height > 0)
    }
}
