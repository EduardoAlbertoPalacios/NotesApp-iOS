import Testing

@testable import Domain

/// Contenido del editor como texto + tipo de cada línea (spec 007, plan D-1, D-2; RF-1, RF-38, RF-39).
struct NoteContentTests {
    // MARK: - Bloques ↔ contenido (D-2)

    @Test("given La compra sample note when converted to content and back then blocks are unchanged (RF-39)")
    func shoppingListRoundTrip() throws {
        let shopping = try #require(SampleNotes.make(now: .fixture).first { $0.title == "La compra" })

        let content = NoteContent(blocks: shopping.blocks)

        #expect(content.text == "Tomates\nLeche de avena\nPan integral\nCafé")
        #expect(
            content.lineKinds == [
                .task(isDone: false), .task(isDone: false), .task(isDone: true), .task(isDone: false),
            ])
        #expect(content.blocks == shopping.blocks)
    }

    @Test(
        "given text blocks with several lines mixed with tasks when converted then each line has its kind and round trips"
    )
    func mixedBlocksRoundTrip() {
        let blocks: [NoteBlock] = [
            .text("Para el sábado\nSin falta"),
            .task(NoteTask(text: "Leche", isDone: true)),
            .task(NoteTask(text: "Pan")),
            .text("Fin"),
        ]

        let content = NoteContent(blocks: blocks)

        #expect(content.lines == ["Para el sábado", "Sin falta", "Leche", "Pan", "Fin"])
        #expect(content.lineKinds == [.text, .text, .task(isDone: true), .task(isDone: false), .text])
        #expect(content.blocks == blocks)
    }

    @Test("given tasks with formatted text when converted to content and back then keeps the format (RF-38)")
    func taskFormatRoundTrip() {
        let blocks: [NoteBlock] = [
            .task(NoteTask(text: .styled(("Leche", .bold), (" de avena", .strikethrough)), isDone: true)),
            .task(NoteTask(text: .styled(("Pan", .underline)))),
        ]

        let content = NoteContent(blocks: blocks)

        #expect(content.lines[0] == .styled(("Leche", .bold), (" de avena", .strikethrough)))
        #expect(content.blocks == blocks)
    }

    @Test("given empty task between tasks and blank line when converted and back then keeps them (RF-38)")
    func emptyLinesRoundTrip() {
        let blocks: [NoteBlock] = [
            .task(NoteTask(text: "Leche")),
            .task(NoteTask(text: "")),
            .text(""),
            .task(NoteTask(text: "Pan", isDone: true)),
        ]

        #expect(NoteContent(blocks: blocks).blocks == blocks)
    }

    @Test("given no blocks when converted to content then has one empty text line")
    func emptyBlocks() {
        let content = NoteContent(blocks: [])

        #expect(content.text == NoteText())
        #expect(content.lineKinds == [.text])
        #expect(content.blocks == [.text("")])
    }

    @Test("given two adjacent text blocks from an old note when converted and back then they merge into one text block")
    func adjacentTextBlocksMerge() {
        let content = NoteContent(blocks: [.text(.styled(("Uno", .bold))), .text("Dos")])

        #expect(content.lineKinds == [.text, .text])
        #expect(content.blocks == [.text(.styled(("Uno", .bold), ("\nDos", [])))])
    }

    // MARK: - init(text:lineKinds:)

    @Test("given fewer kinds than lines when creating content then the missing lines are text")
    func missingKindsAreText() {
        let content = NoteContent(text: "a\nb\nc", lineKinds: [.task(isDone: true)])

        #expect(content.lineKinds == [.task(isDone: true), .text, .text])
    }

    @Test("given more kinds than lines when creating content then the extra kinds are dropped")
    func extraKindsDropped() {
        let content = NoteContent(text: "a", lineKinds: [.task(isDone: false), .task(isDone: true)])

        #expect(content.lineKinds == [.task(isDone: false)])
    }

    // MARK: - lineRanges / line(at:) (RF-1)

    @Test(
        "given text with emoji and an empty line when reading line ranges then returns UTF-16 ranges without newlines")
    func lineRangesUTF16() {
        let content = NoteContent(text: "😀\n\nab", lineKinds: [])

        #expect(content.lineRanges == [0..<2, 3..<3, 4..<6])
    }

    @Test("given offset at a newline when finding its line then belongs to the line that ends there")
    func offsetAtNewlineBelongsToEndingLine() {
        let content = NoteContent(text: "ab\ncd", lineKinds: [])

        #expect(content.line(at: 2) == 0)
        #expect(content.line(at: 3) == 1)
    }

    @Test("given offsets at start, end and beyond the text when finding their line then returns first and last lines")
    func lineAtBounds() {
        let content = NoteContent(text: "ab\ncd", lineKinds: [])

        #expect(content.line(at: 0) == 0)
        #expect(content.line(at: 5) == 1)
        #expect(content.line(at: 99) == 1)
    }
}
