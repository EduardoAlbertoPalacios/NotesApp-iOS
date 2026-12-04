import Foundation
import Testing

@testable import Domain

struct NoteTextTests {
    // MARK: - Normalización (D-2)

    @Test("given runs with empty text when creating then empty runs are dropped")
    func emptyRunsDropped() {
        let text = NoteText(runs: [
            NoteTextRun("", styles: .bold), NoteTextRun("Hola"), NoteTextRun("", styles: .underline),
        ])

        #expect(text.runs == [NoteTextRun("Hola")])
    }

    @Test("given contiguous runs with the same styles when creating then they are merged")
    func contiguousSameStylesMerged() {
        let text = NoteText.styled(("Reu", .bold), ("nión", .bold), (" hoy", []), (" y", []))

        #expect(text.runs == [NoteTextRun("Reunión", styles: .bold), NoteTextRun(" hoy y")])
    }

    @Test("given same style runs separated by an empty run when creating then they are merged")
    func sameStylesAcrossEmptyRunMerged() {
        let text = NoteText.styled(("a", .bold), ("", []), ("b", .bold))

        #expect(text.runs == [NoteTextRun("ab", styles: .bold)])
    }

    @Test("given contiguous runs with different styles when creating then they stay apart")
    func differentStylesKeptApart() {
        let text = NoteText.styled(("a", .bold), ("b", [.bold, .underline]))

        #expect(text.runs == [NoteTextRun("a", styles: .bold), NoteTextRun("b", styles: [.bold, .underline])])
    }

    @Test("given empty plain text when creating then has no runs")
    func emptyTextHasNoRuns() {
        #expect(NoteText("").runs.isEmpty)
        #expect(NoteText().runs.isEmpty)
    }

    @Test("given two texts built with different runs that look the same when comparing then are equal")
    func sameLookingTextsAreEqual() {
        let split = NoteText.styled(("Re", .bold), ("unión", .bold), ("", .underline), (" hoy", []))
        let whole = NoteText.styled(("Reunión", .bold), (" hoy", []))

        #expect(split == whole)
        #expect(split.hashValue == whole.hashValue)
    }

    @Test("given same plain text with different styles when comparing then are different")
    func differentStylesAreDifferent() {
        #expect(NoteText.styled(("Hola", .bold)) != NoteText("Hola"))
    }

    @Test("given a run without styles when comparing with the same string literal then are equal")
    func plainRunEqualsLiteral() {
        let literal: NoteText = "Hola"

        #expect(NoteText(runs: [NoteTextRun("Hola")]) == literal)
    }

    // MARK: - plainText, isPlain, utf16Count

    @Test("given text with several formats when reading plainText then joins all runs without formats")
    func plainTextJoinsRuns() {
        let text = NoteText.styled(("Reu", .bold), ("nión", []), ("\nmañana", .strikethrough))

        #expect(text.plainText == "Reunión\nmañana")
    }

    @Test("given text without formats when checking isPlain then is true")
    func plainIsPlain() {
        #expect(NoteText("Hola").isPlain)
        #expect(NoteText().isPlain)
    }

    @Test("given text with one formatted run when checking isPlain then is false")
    func formattedIsNotPlain() {
        #expect(!NoteText.styled(("Ho", []), ("la", .underline)).isPlain)
    }

    @Test("given text with emoji when counting utf16 then counts each surrogate pair as two")
    func utf16CountWithEmoji() {
        let text = NoteText.styled(("a😀", .bold), ("ñ👍🏽", []))

        #expect(text.utf16Count == 8)
        #expect(text.utf16Count == "a😀ñ👍🏽".utf16.count)
    }

    // MARK: - styledRanges

    @Test(
        "given text with formatted and plain runs when reading styledRanges then lists only formatted runs in utf16 offsets"
    )
    func styledRangesListsFormattedRuns() {
        let text = NoteText.styled(("😀a", []), ("bc", .bold), ("d", []), ("ef", [.underline, .strikethrough]))

        #expect(
            text.styledRanges == [
                NoteTextStyledRange(range: 3..<5, styles: .bold),
                NoteTextStyledRange(range: 6..<8, styles: [.underline, .strikethrough]),
            ])
    }

    @Test("given plain text when reading styledRanges then is empty")
    func plainHasNoStyledRanges() {
        #expect(NoteText("Hola").styledRanges.isEmpty)
    }

    // MARK: - init?(plainText:styledRanges:)

    @Test("given valid ranges when rebuilding then gets the formatted text")
    func rebuildValid() throws {
        let text = try #require(
            NoteText(
                plainText: "Reunión hoy",
                styledRanges: [
                    NoteTextStyledRange(range: 0..<3, styles: .bold),
                    NoteTextStyledRange(range: 8..<11, styles: .underline),
                ]))

        #expect(text == .styled(("Reu", .bold), ("nión ", []), ("hoy", .underline)))
    }

    @Test("given no ranges when rebuilding then gets the plain text")
    func rebuildWithoutRanges() throws {
        let text = try #require(NoteText(plainText: "Hola", styledRanges: []))

        #expect(text == NoteText("Hola"))
    }

    @Test(
        "given formatted text when rebuilding from its plainText and styledRanges then is the same text",
        arguments: [
            NoteText.styled(("Reu", .bold), ("nión", []), ("\nmañana", [.underline, .strikethrough])),
            NoteText.styled(("😀", .bold), ("a👍🏽b", []), ("c", .underline)),
            NoteText.styled(("todo", [.bold, .underline, .strikethrough])),
            NoteText("sin formato"),
            NoteText(),
        ]
    )
    func roundTrip(text: NoteText) throws {
        let rebuilt = try #require(NoteText(plainText: text.plainText, styledRanges: text.styledRanges))

        #expect(rebuilt == text)
    }

    @Test(
        "given invalid ranges when rebuilding then returns nil",
        arguments: [
            ("empty range", "Hola", [NoteTextStyledRange(range: 2..<2, styles: .bold)]),
            ("ending beyond the text", "Hola", [NoteTextStyledRange(range: 2..<5, styles: .bold)]),
            ("starting beyond the text", "Hola", [NoteTextStyledRange(range: 5..<6, styles: .bold)]),
            (
                "overlapping", "Hola mundo",
                [
                    NoteTextStyledRange(range: 0..<4, styles: .bold),
                    NoteTextStyledRange(range: 3..<6, styles: .underline),
                ]
            ),
            (
                "out of order", "Hola mundo",
                [
                    NoteTextStyledRange(range: 5..<7, styles: .bold),
                    NoteTextStyledRange(range: 0..<2, styles: .underline),
                ]
            ),
            ("starting inside an emoji", "a😀b", [NoteTextStyledRange(range: 2..<4, styles: .bold)]),
            ("ending inside an emoji", "a😀b", [NoteTextStyledRange(range: 0..<2, styles: .bold)]),
        ]
    )
    func rebuildInvalidReturnsNil(name: String, plainText: String, ranges: [NoteTextStyledRange]) {
        #expect(NoteText(plainText: plainText, styledRanges: ranges) == nil, "\(name)")
    }
}
