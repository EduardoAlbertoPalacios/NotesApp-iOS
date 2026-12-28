import Domain
import Foundation
import PDFKit
import Testing

@testable import Data

/// El PDF ya generado, abierto con PDFKit y dibujado en un mapa de bits (spec 015, RF-44 a RF-61).
@Suite(.timeLimit(.minutes(1)))
final class NotePDFRendererTests {
    private let directory = URL.temporaryDirectory.appending(
        path: "NotePDFRendererTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private let content = NotePDFLayout.content

    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    deinit {
        // `try?` justificado: es limpieza de un directorio temporal único de esta prueba.
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Ayudas

    private struct Rendered {
        let pdf: PDFDocument
        let hasMissingImages: Bool

        /// El texto de cada página.
        var texts: [String] {
            (0..<pdf.pageCount).map { pdf.page(at: $0)?.string ?? "" }
        }

        func bitmap(page index: Int = 0) throws -> PageBitmap {
            let page = try #require(pdf.page(at: index)?.pageRef)
            return try #require(PageBitmap(page))
        }

        /// Dónde está un texto que aparece una sola vez, en puntos desde arriba.
        func frame(of text: String) throws -> (page: Int, rect: CGRect) {
            let found = pdf.findString(text)
            try #require(found.count == 1)
            let page = try #require(found[0].pages.first)
            let bounds = found[0].bounds(for: page)
            let height = page.bounds(for: .mediaBox).height
            return (
                pdf.index(for: page),
                CGRect(x: bounds.minX, y: height - bounds.maxY, width: bounds.width, height: bounds.height)
            )
        }
    }

    private func render(
        _ document: NoteExportDocument, images: FakeNoteImageRepository = FakeNoteImageRepository()
    ) async throws -> Rendered {
        let url = directory.appending(path: "\(UUID().uuidString).pdf")
        let hasMissingImages = try #require(try await NotePDFRenderer(images: images).render(document, to: url))
        return Rendered(pdf: try #require(PDFDocument(url: url)), hasMissingImages: hasMissingImages)
    }

    private func isClose(_ first: CGFloat, _ second: CGFloat, tolerance: CGFloat = 1) -> Bool {
        abs(first - second) <= tolerance
    }

    /// Las casillas de la primera página: el lado izquierdo de cada una.
    private func checkboxes(in rendered: Rendered) throws -> [ClosedRange<CGFloat>] {
        let details = try rendered.frame(of: "12 nov 2026, 10:30")
        return try rendered.bitmap().darkRuns(x: content.minX + 0.5, below: details.rect.maxY + 2, minLength: 8)
    }

    // MARK: - Página y texto

    @Test("given a note when rendering then the page is a vertical A4 (RF-58)")
    func pageIsA4() async throws {
        let rendered = try await render(.fixture(title: "Compra", blocks: [.text("Leche")]))

        #expect(rendered.pdf.pageCount == 1)
        let page = try #require(rendered.pdf.page(at: 0))
        let size = page.bounds(for: .mediaBox).size
        // 210 × 297 mm en puntos.
        #expect(isClose(size.width, 210 / 25.4 * 72, tolerance: 0.1))
        #expect(isClose(size.height, 297 / 25.4 * 72, tolerance: 0.1))
        #expect(page.rotation == 0)
    }

    @Test("given title, category, date and content when rendering then the text can be found in that order (RF-59)")
    func textInOrder() async throws {
        let rendered = try await render(
            .fixture(
                title: "Canción", details: "Trabajo · 12 nov 2026, 10:30",
                blocks: [.text(.formattedFixture), .task(NoteTask(text: "Leche", isDone: true)), .text("Final")]))

        let tops = try ["Canción", "Trabajo", "Reunión con el equipo mañana", "Leche", "Final"].map {
            try rendered.frame(of: $0).rect.minY
        }
        #expect(tops == tops.sorted())
        #expect(Set(tops).count == 5)
        #expect(try rendered.frame(of: "Trabajo").rect.minY == rendered.frame(of: "12 nov 2026, 10:30").rect.minY)
    }

    @Test("given no title and no category when rendering then the PDF starts with the date (RF-45)")
    func withoutHeading() async throws {
        let rendered = try await render(.fixture(title: nil, blocks: [.text("Leche")]))

        #expect(rendered.texts[0].hasPrefix("12 nov 2026, 10:30"))
        #expect(isClose(try rendered.frame(of: "12 nov 2026, 10:30").rect.minY, content.minY, tolerance: 3))
    }

    @Test(
        "given a note with only a title when rendering then has the heading and the date (CL-3)",
        arguments: [[], [NoteBlock.text("")]]
    )
    func onlyTitle(blocks: [NoteBlock]) async throws {
        let rendered = try await render(.fixture(title: "Compra", blocks: blocks))

        #expect(rendered.pdf.pageCount == 1)
        #expect(rendered.texts[0].split(whereSeparator: \.isNewline) == ["Compra", "12 nov 2026, 10:30"])
        #expect(!rendered.hasMissingImages)
    }

    @Test("given a note when rendering then the text is black and background and margins are white (RF-57)")
    func colors() async throws {
        let rendered = try await render(
            .fixture(
                title: String(repeating: "Título ", count: 30),
                blocks: [.text(NoteText(String(repeating: "texto ", count: 1_500))), .task(NoteTask(text: "Leche"))]))

        #expect(rendered.pdf.pageCount > 1)
        for index in 0..<rendered.pdf.pageCount {
            let bitmap = try rendered.bitmap(page: index)
            #expect(bitmap.bounds { !$0.isGray } == nil)
            #expect(bitmap.bounds { $0.isDark } != nil)
            let ink = try #require(bitmap.bounds { !$0.isWhite })
            #expect(content.insetBy(dx: -1, dy: -1).contains(ink))
        }
    }

    // MARK: - Varias páginas

    @Test("given hundreds of lines when rendering then all are kept once, in order, across the pages (RF-56)")
    func manyLines() async throws {
        let lines = (1...300).map { "Línea \($0 + 1_000)." }

        let rendered = try await render(.fixture(title: "Larga", blocks: lines.map { .text(NoteText($0)) }))

        #expect(rendered.pdf.pageCount > 2)
        let found = rendered.texts.joined(separator: "\n").matches(of: /Línea \d{4}\./).map { String($0.output) }
        #expect(found == lines)
    }

    @Test("given one paragraph longer than a page when rendering then no word is lost or repeated (RF-56)")
    func longParagraph() async throws {
        let words = (1...3_000).map { "p\($0 + 10_000)" }

        let rendered = try await render(.fixture(blocks: [.text(NoteText(words.joined(separator: " ")))]))

        #expect(rendered.pdf.pageCount > 2)
        let found = rendered.texts.joined(separator: "\n").matches(of: /p\d{5}/).map { String($0.output) }
        #expect(found == words)
    }

    // MARK: - Tareas

    @Test("given tasks, some empty, when rendering then each has its checkbox and a done one is checked (RF-49)")
    func taskCheckboxes() async throws {
        let rendered = try await render(
            .fixture(blocks: [
                .task(NoteTask(text: "")), .task(NoteTask(text: "")), .task(NoteTask(text: "", isDone: true)),
                .text("Texto"), .task(NoteTask(text: "Leche")),
            ]))

        let boxes = try checkboxes(in: rendered)
        #expect(boxes.count == 4)
        // La casilla está a la altura de su texto.
        let milk = try rendered.frame(of: "Leche").rect
        #expect(try #require(boxes.last).contains(milk.midY))
        #expect(milk.minX >= content.minX + NotePDFLayout.checkboxSide)

        let bitmap = try rendered.bitmap()
        let isChecked = boxes.map { box in
            // El interior de la casilla, sin su contorno.
            stride(from: box.lowerBound + 2, to: box.upperBound - 2, by: 0.5).contains { y in
                stride(from: content.minX + 2, to: content.minX + 9, by: 0.5).contains { x in
                    bitmap.pixel(x: x, y: y).isDark
                }
            }
        }
        #expect(isChecked == [false, false, true, false])
    }

    @Test("given a task longer than a line when rendering then has only one checkbox")
    func longTaskHasOneCheckbox() async throws {
        let rendered = try await render(
            .fixture(blocks: [.task(NoteTask(text: NoteText(String(repeating: "leche ", count: 100))))]))

        #expect(try checkboxes(in: rendered).count == 1)
    }

    // MARK: - Imágenes

    @Test("given a small image between texts when rendering then is there, upright and at its size (RF-51, RF-54)")
    func imageInPlace() async throws {
        let image = NoteImage(pixelWidth: 80, pixelHeight: 60)
        let data = try #require(TestImages.twoTonePNG(width: 80, height: 60))

        let rendered = try await render(
            .fixture(blocks: [.text("Antes"), .image(image), .text("Después")]),
            images: FakeNoteImageRepository(images: [image.id: data]))

        let bitmap = try rendered.bitmap()
        let red = try #require(bitmap.bounds { $0.isRed })
        let blue = try #require(bitmap.bounds { $0.isBlue })
        #expect(isClose(red.minX, content.minX))
        #expect(isClose(red.width, 40))
        #expect(isClose(blue.width, 40))
        #expect(isClose(blue.maxY - red.minY, 30))
        #expect(red.maxY <= blue.minY + 1)
        let before = try rendered.frame(of: "Antes").rect
        let after = try rendered.frame(of: "Después").rect
        #expect(before.maxY <= red.minY + 1 && red.minY - before.maxY < 20)
        #expect(blue.maxY <= after.minY + 1 && after.minY - blue.maxY < 20)
        // A su derecha no hay nada.
        #expect(bitmap.pixel(x: red.maxX + 5, y: red.midY).isWhite)
        #expect(!rendered.hasMissingImages)
    }

    @Test("given a photo rotated by its EXIF orientation when rendering then is drawn upright")
    func rotatedPhoto() async throws {
        // Guardada 60 × 40 y girada 90° a la derecha: se ve 40 × 60, con lo de arriba a la derecha.
        let image = NoteImage(pixelWidth: 40, pixelHeight: 60)
        let data = try #require(TestImages.twoToneJPEG(width: 60, height: 40, orientation: 6))

        let rendered = try await render(
            .fixture(blocks: [.image(image)]), images: FakeNoteImageRepository(images: [image.id: data]))

        let bitmap = try rendered.bitmap()
        let red = try #require(bitmap.bounds { $0.isRed })
        let blue = try #require(bitmap.bounds { $0.isBlue })
        #expect(blue.maxX <= red.minX + 1)
        #expect(isClose(red.height, 30))
        #expect(isClose(blue.height, 30))
    }

    @Test("given a wide image when rendering then fills the content width and leaves the margins white (RF-52)")
    func wideImage() async throws {
        let image = NoteImage(pixelWidth: 4_000, pixelHeight: 1_000)
        let data = try #require(TestImages.png(width: 200, height: 50))

        let rendered = try await render(
            .fixture(blocks: [.image(image)]), images: FakeNoteImageRepository(images: [image.id: data]))

        let red = try #require(try rendered.bitmap().bounds { $0.isRed })
        #expect(isClose(red.minX, content.minX))
        #expect(isClose(red.width, content.width))
        #expect(isClose(red.height, content.width / 4))
        let ink = try #require(try rendered.bitmap().bounds { !$0.isWhite })
        #expect(content.insetBy(dx: -1, dy: -1).contains(ink))
    }

    @Test("given a very tall image when rendering then is whole on one page, within the margins (RF-53, RF-55)")
    func tallImage() async throws {
        let image = NoteImage(pixelWidth: 1_000, pixelHeight: 10_000)
        let data = try #require(TestImages.twoTonePNG(width: 20, height: 200))

        let rendered = try await render(
            .fixture(blocks: [.text("Antes"), .image(image), .text("Después")]),
            images: FakeNoteImageRepository(images: [image.id: data]))

        #expect(rendered.pdf.pageCount == 3)
        #expect(try rendered.frame(of: "Antes").page == 0)
        #expect(try rendered.frame(of: "Después").page == 2)
        let bitmap = try rendered.bitmap(page: 1)
        let red = try #require(bitmap.bounds { $0.isRed })
        let blue = try #require(bitmap.bounds { $0.isBlue })
        let expected = NotePDFLayout.imageSize(image)
        #expect(isClose(blue.maxY - red.minY, expected.height))
        #expect(isClose(red.width, expected.width))
        let ink = try #require(bitmap.bounds { !$0.isWhite })
        #expect(content.insetBy(dx: -1, dy: -1).contains(ink))
    }

    @Test("given images that do not fit together when rendering then each moves whole to the next page (RF-55)")
    func imagesMoveWhole() async throws {
        let images = (0..<3).map { _ in NoteImage(pixelWidth: 100, pixelHeight: 900) }
        let data = try #require(TestImages.png(width: 10, height: 90))

        let rendered = try await render(
            .fixture(blocks: images.map(NoteBlock.image)),
            images: FakeNoteImageRepository(images: Dictionary(uniqueKeysWithValues: images.map { ($0.id, data) })))

        #expect(rendered.pdf.pageCount == 3)
        for index in 0..<rendered.pdf.pageCount {
            let red = try #require(try rendered.bitmap(page: index).bounds { $0.isRed })
            #expect(isClose(red.height, 450))
        }
    }

    @Test("given an image with transparency when rendering then its transparent part is white")
    func transparentImage() async throws {
        let image = NoteImage(pixelWidth: 80, pixelHeight: 80)
        let data = try #require(TestImages.halfTransparentPNG(width: 80, height: 80))

        let rendered = try await render(
            .fixture(blocks: [.image(image)]), images: FakeNoteImageRepository(images: [image.id: data]))

        let bitmap = try rendered.bitmap()
        let red = try #require(bitmap.bounds { $0.isRed })
        #expect(isClose(red.height, 20))
        #expect(bitmap.pixel(x: red.midX, y: red.maxY + 10).isWhite)
    }

    // MARK: - Imágenes ilegibles

    @Test("given a missing and a corrupt image when rendering then they leave no gap and are reported (RF-61)")
    func unreadableImages() async throws {
        let missing = NoteImage(pixelWidth: 400, pixelHeight: 400)
        let corrupt = NoteImage(pixelWidth: 400, pixelHeight: 400)
        let repository = FakeNoteImageRepository(images: [corrupt.id: Data("no soy una imagen".utf8)])

        let rendered = try await render(
            .fixture(blocks: [.text("Antes"), .image(missing), .image(corrupt), .text("Después")]), images: repository)
        let reference = try await render(.fixture(blocks: [.text("Antes"), .text("Después")]))

        #expect(rendered.hasMissingImages)
        #expect(!reference.hasMissingImages)
        #expect(rendered.texts == reference.texts)
        #expect(try rendered.frame(of: "Después").rect == reference.frame(of: "Después").rect)
    }

    @Test("given one readable and one missing image when rendering then the readable one is drawn")
    func keepsReadableImage() async throws {
        let missing = NoteImage(pixelWidth: 40, pixelHeight: 40)
        let kept = NoteImage(pixelWidth: 40, pixelHeight: 40)
        let data = try #require(TestImages.png(width: 40, height: 40))

        let rendered = try await render(
            .fixture(blocks: [.image(missing), .image(kept)]), images: FakeNoteImageRepository(images: [kept.id: data]))

        #expect(rendered.hasMissingImages)
        #expect(isClose(try #require(try rendered.bitmap().bounds { $0.isRed }).height, 20))
    }

    @Test("given a note that is only an unreadable image when rendering then has only the date (CL-13)")
    func onlyUnreadableImage() async throws {
        let rendered = try await render(.fixture(blocks: [.image(NoteImage(pixelWidth: 40, pixelHeight: 40))]))

        #expect(rendered.hasMissingImages)
        #expect(rendered.pdf.pageCount == 1)
        #expect(rendered.texts[0].split(whereSeparator: \.isNewline) == ["12 nov 2026, 10:30"])
    }

    @Test("given an image that stops being readable before drawing when rendering then is reported")
    func failsWhenDrawing() async throws {
        let image = NoteImage(pixelWidth: 40, pixelHeight: 40)
        let data = try #require(TestImages.png(width: 40, height: 40))

        let rendered = try await render(
            .fixture(blocks: [.image(image)]),
            images: FakeNoteImageRepository(images: [image.id: data], failsFromRead: 2))

        #expect(rendered.hasMissingImages)
        #expect(try rendered.bitmap().bounds { $0.isRed } == nil)
    }

    // MARK: - Fallos

    @Test("given a folder that does not exist when rendering then throws failed")
    func missingFolder() async {
        let url = directory.appending(path: "no-existe/Nota.pdf")

        await #expect(throws: NoteExportError.failed) {
            try await NotePDFRenderer(images: FakeNoteImageRepository()).render(.fixture(), to: url)
        }
    }

    // MARK: - PDF incompleto (D-15)

    /// Un PDF correcto de una página.
    private func makePDF() async throws -> URL {
        let url = directory.appending(path: "Completo.pdf")
        _ = try await NotePDFRenderer(images: FakeNoteImageRepository()).render(
            .fixture(title: "Compra", blocks: [.text("Leche")]), to: url)
        return url
    }

    @Test("given a whole PDF when checking then is complete only with its number of pages")
    func completePDF() async throws {
        let url = try await makePDF()

        #expect(NotePDFRenderer.isComplete(url, pageCount: 1))
        #expect(!NotePDFRenderer.isComplete(url, pageCount: 2))
    }

    @Test("given a PDF cut at any point when checking then is not complete", arguments: [0.1, 0.5, 0.9, 0.99])
    func truncatedPDF(fraction: Double) async throws {
        let data = try Data(contentsOf: try await makePDF())
        let url = directory.appending(path: "Cortado.pdf")
        try data.prefix(Int(Double(data.count) * fraction)).write(to: url)

        #expect(!NotePDFRenderer.isComplete(url, pageCount: 1))
    }

    @Test("given an empty file when checking then is not complete")
    func emptyPDF() throws {
        let url = directory.appending(path: "Vacío.pdf")
        try Data().write(to: url)

        #expect(!NotePDFRenderer.isComplete(url, pageCount: 0))
        #expect(!NotePDFRenderer.isComplete(url, pageCount: 1))
    }

    @Test("given no file when checking then is not complete")
    func missingPDF() {
        #expect(!NotePDFRenderer.isComplete(directory.appending(path: "No existe.pdf"), pageCount: 1))
    }
}
