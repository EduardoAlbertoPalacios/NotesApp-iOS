import Foundation
import Testing

@testable import Domain

struct NoteFormattingTests {
    // MARK: - toggle

    @Test("given selection without the format when toggling then applies it to the selection only")
    func toggleAppliesToPlainSelection() {
        let text = NoteText("Reunión hoy")

        let result = NoteFormatting.toggle(.bold, in: 0..<7, of: text)

        #expect(result == .styled(("Reunión", .bold), (" hoy", [])))
    }

    @Test("given selection mixing text with and without the format when toggling then applies it to all of it")
    func toggleAppliesToMixedSelection() {
        let text = NoteText.styled(("Reu", .bold), ("nión hoy", []))

        let result = NoteFormatting.toggle(.bold, in: 0..<7, of: text)

        #expect(result == .styled(("Reunión", .bold), (" hoy", [])))
    }

    @Test("given selection fully with the format when toggling then removes it from all of it")
    func toggleRemovesFromFullSelection() {
        let text = NoteText.styled(("Reunión", .underline), (" hoy", []))

        let result = NoteFormatting.toggle(.underline, in: 2..<5, of: text)

        #expect(result == .styled(("Re", .underline), ("uni", []), ("ón", .underline), (" hoy", [])))
    }

    @Test("given whole text with the format selected when toggling it then text has no formats")
    func toggleRemovesFromWholeText() {
        let text = NoteText.styled(("abcdef", .strikethrough))

        let result = NoteFormatting.toggle(.strikethrough, in: 0..<6, of: text)

        #expect(result == NoteText("abcdef"))
    }

    @Test("given bold text when adding underline then keeps bold and adds underline")
    func toggleKeepsOtherFormatsWhenApplying() {
        let text = NoteText.styled(("ab", .bold), ("cd", []))

        let result = NoteFormatting.toggle(.underline, in: 0..<4, of: text)

        #expect(result == .styled(("ab", [.bold, .underline]), ("cd", .underline)))
    }

    @Test("given bold and underlined text when removing underline then keeps bold")
    func toggleKeepsOtherFormatsWhenRemoving() {
        let text = NoteText.styled(("ab", [.bold, .underline]), ("cd", .underline))

        let result = NoteFormatting.toggle(.underline, in: 0..<4, of: text)

        #expect(result == .styled(("ab", .bold), ("cd", [])))
    }

    @Test("given plain text when toggling the three formats on the same selection then combines them")
    func toggleCombinesThreeFormats() {
        var text = NoteText("Hola mundo")

        for style in NoteTextStyles.allStyles {
            text = NoteFormatting.toggle(style, in: 5..<10, of: text)
        }

        #expect(text == .styled(("Hola ", []), ("mundo", [.bold, .underline, .strikethrough])))
        #expect(NoteFormatting.fullyApplied(in: 5..<10, of: text) == [.bold, .underline, .strikethrough])
    }

    @Test("given selection spanning line breaks when toggling then formats every selected line")
    func toggleAcrossLineBreaks() {
        let text = NoteText("uno\ndos\ntres")

        let result = NoteFormatting.toggle(.bold, in: 2..<9, of: text)

        #expect(result == .styled(("un", []), ("o\ndos\nt", .bold), ("res", [])))
        #expect(result.plainText == "uno\ndos\ntres")
    }

    @Test("given empty range when toggling then text is unchanged", arguments: [0, 3, 11])
    func toggleEmptyRangeNoChange(position: Int) {
        let text = NoteText.styled(("Reu", .bold), ("nión hoy", []))

        let result = NoteFormatting.toggle(.underline, in: position..<position, of: text)

        #expect(result == text)
    }

    @Test("given range ending beyond the text when toggling then applies it up to the end of the text")
    func toggleClampsRange() {
        let text = NoteText("Hola")

        let result = NoteFormatting.toggle(.bold, in: 2..<50, of: text)

        #expect(result == .styled(("Ho", []), ("la", .bold)))
    }

    @Test("given range fully beyond the text when toggling then text is unchanged")
    func toggleRangeBeyondTextNoChange() {
        let text = NoteText("Hola")

        let result = NoteFormatting.toggle(.bold, in: 10..<20, of: text)

        #expect(result == text)
    }

    @Test("given text with emoji when toggling a range around the emoji then formats it and keeps the text")
    func toggleWithEmoji() {
        let text = NoteText("a😀b👍🏽c")

        let result = NoteFormatting.toggle(.bold, in: 1..<4, of: text)

        #expect(result == .styled(("a", []), ("😀b", .bold), ("👍🏽c", [])))
        #expect(result.plainText == "a😀b👍🏽c")
    }

    @Test("given formatted emoji when toggling the same format then removes it")
    func toggleRemovesFromEmoji() {
        let text = NoteText.styled(("a", []), ("😀", .strikethrough), ("b", []))

        let result = NoteFormatting.toggle(.strikethrough, in: 1..<3, of: text)

        #expect(result == NoteText("a😀b"))
    }

    /// Regresión: un rango que corta un emoji por la mitad borraba el texto; ahora se amplía
    /// hasta abarcar el emoji entero.
    @Test("given range cutting an emoji in half when toggling then the plain text is kept")
    func toggleRangeCuttingEmojiKeepsText() {
        let text = NoteText("a😀b")

        let result = NoteFormatting.toggle(.bold, in: 2..<4, of: text)

        #expect(result.plainText == "a😀b")
    }

    // MARK: - fullyApplied

    @Test("given selection over runs with different formats when reading fullyApplied then returns their intersection")
    func fullyAppliedIntersection() {
        let text = NoteText.styled(("ab", [.bold, .underline]), ("cd", [.bold, .strikethrough]), ("ef", []))

        #expect(NoteFormatting.fullyApplied(in: 0..<4, of: text) == .bold)
        #expect(NoteFormatting.fullyApplied(in: 1..<2, of: text) == [.bold, .underline])
        #expect(NoteFormatting.fullyApplied(in: 3..<6, of: text) == [])
    }

    @Test("given selection ending exactly where a formatted run starts when reading fullyApplied then ignores that run")
    func fullyAppliedIgnoresTouchingRun() {
        let text = NoteText.styled(("ab", .bold), ("cd", []))

        #expect(NoteFormatting.fullyApplied(in: 0..<2, of: text) == .bold)
    }

    @Test("given empty range when reading fullyApplied then returns no formats", arguments: [0, 1, 2])
    func fullyAppliedEmptyRange(position: Int) {
        let text = NoteText.styled(("ab", [.bold, .underline, .strikethrough]))

        #expect(NoteFormatting.fullyApplied(in: position..<position, of: text) == [])
    }

    @Test("given range ending beyond the text when reading fullyApplied then only counts the text")
    func fullyAppliedClampsRange() {
        let text = NoteText.styled(("ab", []), ("cd", .underline))

        #expect(NoteFormatting.fullyApplied(in: 2..<40, of: text) == .underline)
    }

    // MARK: - typingStyles

    @Test("given cursor at the start of formatted text when reading typingStyles then returns no formats")
    func typingStylesAtStart() {
        let text = NoteText.styled(("ab", [.bold, .underline]))

        #expect(NoteFormatting.typingStyles(at: 0, of: text) == [])
    }

    @Test("given cursor in the middle of a run when reading typingStyles then returns that run formats")
    func typingStylesInMiddle() {
        let text = NoteText.styled(("ab", []), ("cdef", [.bold, .strikethrough]), ("gh", []))

        #expect(NoteFormatting.typingStyles(at: 4, of: text) == [.bold, .strikethrough])
    }

    @Test("given cursor right after a formatted run when reading typingStyles then returns the previous character formats")
    func typingStylesRightAfterFormattedRun() {
        let text = NoteText.styled(("ab", .underline), ("cd", []))

        #expect(NoteFormatting.typingStyles(at: 2, of: text) == .underline)
    }

    @Test("given cursor right after a plain run followed by a formatted one when reading typingStyles then returns no formats")
    func typingStylesRightAfterPlainRun() {
        let text = NoteText.styled(("ab", []), ("cd", .bold))

        #expect(NoteFormatting.typingStyles(at: 2, of: text) == [])
    }

    @Test("given cursor after an emoji when reading typingStyles then returns the emoji formats")
    func typingStylesAfterEmoji() {
        let text = NoteText.styled(("😀", .bold), ("a", []))

        #expect(NoteFormatting.typingStyles(at: 2, of: text) == .bold)
    }

    @Test("given position beyond the text when reading typingStyles then uses the last character")
    func typingStylesClampsBeyondEnd() {
        let text = NoteText.styled(("ab", []), ("cd", .strikethrough))

        #expect(NoteFormatting.typingStyles(at: 99, of: text) == .strikethrough)
    }

    @Test("given negative position when reading typingStyles then returns no formats")
    func typingStylesClampsNegative() {
        let text = NoteText.styled(("ab", .bold))

        #expect(NoteFormatting.typingStyles(at: -3, of: text) == [])
    }

    @Test("given empty text when reading typingStyles then returns no formats")
    func typingStylesEmptyText() {
        #expect(NoteFormatting.typingStyles(at: 0, of: NoteText()) == [])
    }

    // MARK: - typingStyles(replacing:)

    @Test(
        "given empty range when reading typingStyles replacing then equals typingStyles at that position",
        arguments: [0, 2, 3, 5, 6])
    func typingStylesReplacingEmptyRange(position: Int) {
        let text = NoteText.styled(("ab", .bold), ("cd", []), ("ef", [.underline, .strikethrough]))

        let styles = NoteFormatting.typingStyles(replacing: position..<position, of: text)

        #expect(styles == NoteFormatting.typingStyles(at: position, of: text))
    }

    @Test("given selection starting on a formatted character when reading typingStyles replacing then returns that character formats")
    func typingStylesReplacingSelectionUsesFirstCharacter() {
        let text = NoteText.styled(("Un ", []), ("café", [.bold, .underline]), (" hoy", []))

        let styles = NoteFormatting.typingStyles(replacing: 3..<11, of: text)

        #expect(styles == [.bold, .underline])
    }

    @Test("given selection starting right after a formatted run when reading typingStyles replacing then ignores the previous character")
    func typingStylesReplacingIgnoresPreviousCharacter() {
        let text = NoteText.styled(("ab", .bold), ("cd", .strikethrough))

        let styles = NoteFormatting.typingStyles(replacing: 2..<4, of: text)

        #expect(styles == .strikethrough)
    }

    @Test("given selection starting on a plain character followed by formatted ones when reading typingStyles replacing then returns no formats")
    func typingStylesReplacingPlainFirstCharacter() {
        let text = NoteText.styled(("a", []), ("bcd", .bold))

        let styles = NoteFormatting.typingStyles(replacing: 0..<4, of: text)

        #expect(styles == [])
    }

    @Test("given selection at the start of formatted text when reading typingStyles replacing then returns the first character formats")
    func typingStylesReplacingAtStart() {
        let text = NoteText.styled(("Reunión", .bold), (" hoy", []))

        let styles = NoteFormatting.typingStyles(replacing: 0..<3, of: text)

        #expect(styles == .bold)
    }

    @Test("given selection starting with an emoji when reading typingStyles replacing then returns the emoji formats")
    func typingStylesReplacingStartsWithEmoji() {
        let text = NoteText.styled(("a", []), ("👍🏽", .underline), ("b", .bold))

        let styles = NoteFormatting.typingStyles(replacing: 1..<6, of: text)

        #expect(styles == .underline)
    }

    @Test("given selection starting in the middle of an emoji when reading typingStyles replacing then returns the emoji formats")
    func typingStylesReplacingCutsEmoji() {
        let text = NoteText.styled(("a", []), ("😀", .bold), ("b", []))

        let styles = NoteFormatting.typingStyles(replacing: 2..<4, of: text)

        #expect(styles == .bold)
    }

    @Test("given selection ending beyond the text when reading typingStyles replacing then uses the first selected character")
    func typingStylesReplacingClampsEnd() {
        let text = NoteText.styled(("ab", []), ("cd", .strikethrough))

        let styles = NoteFormatting.typingStyles(replacing: 2..<40, of: text)

        #expect(styles == .strikethrough)
    }

    @Test("given selection fully beyond the text when reading typingStyles replacing then uses the last character")
    func typingStylesReplacingBeyondText() {
        let text = NoteText.styled(("ab", []), ("cd", .bold))

        let styles = NoteFormatting.typingStyles(replacing: 10..<20, of: text)

        #expect(styles == .bold)
    }

    @Test("given empty text when reading typingStyles replacing then returns no formats")
    func typingStylesReplacingEmptyText() {
        #expect(NoteFormatting.typingStyles(replacing: 0..<3, of: NoteText()) == [])
    }

    // MARK: - Varias líneas (spec 007: los saltos de línea del contenido no tienen formato)

    private let boldLines = NoteText.styled(("Leche", .bold), ("\n", []), ("Pan", .bold))

    @Test(
        "given a range over several bold lines joined by plain line breaks when reading fully applied then returns bold"
    )
    func fullyAppliedIgnoresLineBreaks() {
        #expect(NoteFormatting.fullyApplied(in: 0..<9, of: boldLines) == .bold)
    }

    @Test("given a range with only line breaks when reading fully applied then returns no format")
    func fullyAppliedOnlyLineBreaks() {
        let text = NoteText.styled(("Leche", .bold), ("\n\n", []), ("Pan", .bold))

        #expect(NoteFormatting.fullyApplied(in: 5..<7, of: text) == [])
        #expect(NoteFormatting.fullyApplied(in: 5..<6, of: boldLines) == [])
    }

    @Test("given a range over several bold lines when toggling bold then removes it from all of them (spec 006, RF-11)")
    func toggleRemovesBoldAcrossLines() {
        let result = NoteFormatting.toggle(.bold, in: 0..<9, of: boldLines)

        #expect(result == NoteText("Leche\nPan"))
    }

    @Test("given a range over several lines with one not bold when toggling bold then applies it to all of them")
    func toggleAppliesBoldAcrossLines() {
        let text = NoteText.styled(("Leche", .bold), ("\nPan", []))

        let result = NoteFormatting.toggle(.bold, in: 0..<9, of: text)

        #expect(NoteFormatting.fullyApplied(in: 0..<9, of: result) == .bold)
        #expect(result.plainText == "Leche\nPan")
    }
}
