import Testing

@testable import Domain

/// Edición de `NoteText` con offsets UTF-16 (spec 007, plan D-1, D-6; RF-11, RF-15).
struct NoteTextEditingTests {
    // MARK: - length

    @Test("given text with emoji and ñ when reading length then counts UTF-16 units")
    func lengthCountsUTF16() {
        let text = NoteText.styled(("👍🏽", .bold), ("ñu", []))

        #expect(text.length == 6)
    }

    // MARK: - subtext

    @Test("given formatted text when taking a subtext across runs then keeps each character's format")
    func subtextKeepsFormat() {
        let text = NoteText.styled(("Hola ", []), ("mundo", .bold), ("!", .underline))

        #expect(text.subtext(3..<9) == .styled(("a ", []), ("mund", .bold)))
    }

    @Test("given range beyond the text when taking a subtext then clamps it to the text")
    func subtextClamps() {
        let text = NoteText.styled(("ab", .bold), ("cd", []))

        #expect(text.subtext(1..<99) == .styled(("b", .bold), ("cd", [])))
    }

    @Test("given empty range when taking a subtext then returns empty text")
    func subtextEmptyRange() {
        #expect(NoteText("abc").subtext(2..<2) == NoteText())
    }

    @Test("given text with emoji when taking subtext by UTF-16 offsets then cuts at whole characters")
    func subtextWithEmoji() {
        let text = NoteText.styled(("😀", .bold), ("ok", []))

        #expect(text.subtext(0..<2) == .styled(("😀", .bold)))
        #expect(text.subtext(2..<4) == "ok")
    }

    // MARK: - replacing

    @Test("given formatted text when replacing a range then keeps surrounding format and the replacement's own")
    func replacingKeepsFormat() {
        let text = NoteText.styled(("ab", .bold), ("cd", []))

        let result = text.replacing(1..<3, with: .styled(("X", .underline)))

        #expect(result == .styled(("a", .bold), ("X", .underline), ("d", [])))
    }

    @Test("given empty range when replacing then inserts at that offset")
    func replacingInserts() {
        let text = NoteText.styled(("Leche", .bold))

        #expect(text.replacing(5..<5, with: "\n") == .styled(("Leche", .bold), ("\n", [])))
    }

    @Test("given text with emoji when replacing the emoji by UTF-16 range then leaves the rest intact")
    func replacingEmoji() {
        #expect(NoteText("a😀b").replacing(1..<3, with: "x") == "axb")
    }

    @Test("given two texts with the same format when concatenated then merges them into one run")
    func plusNormalizes() {
        let result = NoteText.styled(("a", .bold)) + .styled(("b", .bold))

        #expect(result.runs == [NoteTextRun("ab", styles: .bold)])
    }

    // MARK: - lines / joined

    @Test(
        "given formatted text with newlines when splitting into lines then each line keeps its format without the newline"
    )
    func linesKeepFormat() {
        let text = NoteText.styled(("uno\n", .bold), ("dos\n", .underline), ("", []))

        #expect(text.lines == [.styled(("uno", .bold)), .styled(("dos", .underline)), NoteText()])
    }

    @Test("given empty text when splitting into lines then has one empty line")
    func emptyTextHasOneLine() {
        #expect(NoteText().lines == [NoteText()])
    }

    @Test("given text with emoji and consecutive newlines when splitting then returns empty lines in between")
    func linesWithEmojiAndEmptyLines() {
        #expect(NoteText("😀\n\nb").lines == ["😀", "", "b"])
    }

    @Test("given formatted lines when joined then separates them with an unformatted newline")
    func joinedLines() {
        let result = NoteText.joined(lines: [.styled(("a", .bold)), "", .styled(("b", .underline))])

        #expect(result == .styled(("a", .bold), ("\n\n", []), ("b", .underline)))
    }

    @Test("given text with unformatted newlines when split and joined again then is unchanged")
    func linesJoinedRoundTrip() {
        let text = NoteText.styled(("Le", .bold), ("che\n", []), ("Pan", .strikethrough), ("\n😀", []))

        #expect(NoteText.joined(lines: text.lines) == text)
    }
}
