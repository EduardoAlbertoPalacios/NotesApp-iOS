import Foundation
import Testing

@testable import Domain

/// Nombres de los archivos exportados (spec 015, RF-29, RF-39 a RF-43, CL-4 a CL-9, CL-22).
struct NoteExportNamingTests {
    /// Familia de cuatro personas unida con ZWJ: un solo carácter de 25 bytes.
    private static let family = "👨‍👩‍👧‍👦"

    private func names(_ titles: String...) -> [String] {
        NoteExportNaming.fileNames(for: titles, untitled: "Sin título")
    }

    // MARK: - Título visible

    @Test(
        "given a title when asking for its visible part then trims the ends and blank titles are nil",
        arguments: [
            ("Compra", "Compra"), ("  Lista de la compra \n", "Lista de la compra"), ("", nil), (" \n\t ", nil),
        ] as [(String, String?)]
    )
    func visibleTitle(title: String, expected: String?) {
        #expect(NoteExportNaming.visibleTitle(title) == expected)
    }

    // MARK: - Nombre

    @Test("given titles when naming then each PDF has its title, in the same order (RF-39)")
    func namesFollowOrder() {
        #expect(names("Zapatos", "Árbol", "Medio") == ["Zapatos.pdf", "Árbol.pdf", "Medio.pdf"])
    }

    @Test("given no titles when naming then there are no names")
    func noTitles() {
        #expect(NoteExportNaming.fileNames(for: [], untitled: "Sin título").isEmpty)
    }

    @Test("given blank titles when naming then uses the untitled name and numbers the repeated ones (RF-40, RF-43)")
    func untitled() {
        #expect(names("", "   ", "\n\t") == ["Sin título.pdf", "Sin título (2).pdf", "Sin título (3).pdf"])
    }

    @Test("given spaces and newlines around the title when naming then they are removed")
    func trimsEnds() {
        #expect(names(" \n Compra \n") == ["Compra.pdf"])
    }

    @Test(
        "given a forbidden character when naming then it becomes an underscore (RF-41)",
        arguments: ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]
    )
    func forbiddenCharacter(character: String) {
        #expect(names("a\(character)b") == ["a_b.pdf"])
    }

    @Test(
        "given a line break or a control character when naming then it becomes one underscore (RF-41)",
        arguments: ["\n", "\r", "\r\n", "\u{0B}", "\u{0C}", "\u{85}", "\u{2028}", "\u{2029}", "\t", "\0", "\u{7F}"]
    )
    func lineBreakOrControl(character: String) {
        #expect(names("a\(character)b") == ["a_b.pdf"])
    }

    @Test(
        "given a path separator with a combining mark when naming then the name has no path separator (RF-41)",
        arguments: ["a/\u{0301}b", "a/\u{FE0F}b"]
    )
    func separatorWithCombiningMark(title: String) {
        let scalars = names(title).flatMap(\.unicodeScalars)

        #expect(!scalars.contains("/"))
    }

    @Test("given an emoji that contains an asterisk when naming then becomes an underscore (RF-41)")
    func asteriskEmoji() {
        #expect(names("*\u{FE0F}\u{20E3}") == ["_.pdf"])
        #expect(names("a*\u{FE0F}\u{20E3}b") == ["a_b.pdf"])
    }

    @Test("given only slashes when naming then each one becomes an underscore (CL-7)")
    func onlySlashes() {
        #expect(names("///") == ["___.pdf"])
    }

    @Test(
        "given a title that starts with a dot when naming then the file is not hidden (CL-9)",
        arguments: [(".ideas", "_ideas.pdf"), ("..", "_..pdf"), (".", "_.pdf"), ("v1.2", "v1.2.pdf")]
    )
    func leadingDot(title: String, expected: String) {
        #expect(names(title) == [expected])
    }

    @Test("given a leading dot with a combining mark when naming then the file is not hidden (CL-9)")
    func leadingDotWithCombiningMark() {
        let name = names(".\u{0301}x")[0]

        #expect(name.unicodeScalars.first != ".")
        #expect(name == "_x.pdf")
    }

    @Test("given accents and emojis when naming then they are kept, also the joined ones (CL-8)")
    func accentsAndEmojis() {
        let title = "Canción de cuna \(Self.family) ñandú 🇪🇸"

        let name = names(title)[0]

        #expect(Array(name.unicodeScalars) == Array("\(title).pdf".unicodeScalars))
    }

    // MARK: - Longitud

    @Test("given 100 and 101 characters when naming then only the first 100 are used (RF-42)")
    func hundredCharacters() {
        let hundred = String(repeating: "a", count: 99) + "b"

        #expect(names(hundred) == [hundred + ".pdf"])
        #expect(names(hundred + "c") == [hundred + ".pdf"])
    }

    @Test("given two long titles with the same first 100 characters when naming then the second has a number (CL-5)")
    func longTitlesWithSamePrefix() {
        let prefix = String(repeating: "a", count: 100)

        #expect(names(prefix + "uno", prefix + "dos") == [prefix + ".pdf", prefix + " (2).pdf"])
    }

    @Test("given 100 joined emojis when naming then cuts after the last whole one that fits (CL-22)")
    func longEmojis() {
        let title = String(repeating: Self.family, count: 100)

        // 9 × 25 = 225 bytes; con 10 serían 250.
        #expect(names(title) == [String(repeating: Self.family, count: 9) + ".pdf"])
    }

    @Test("given a first character of more than 240 bytes when naming then uses an underscore (CL-22)")
    func hugeFirstCharacter() {
        let huge = "e" + String(repeating: "\u{0301}", count: 120)
        #expect(huge.count == 1)
        #expect(huge.utf8.count == 241)

        #expect(names(huge) == ["_.pdf"])
        #expect(names(huge + "abc", huge) == ["_.pdf", "_ (2).pdf"])
    }

    @Test(
        "given long repeated titles when naming then none passes 240 bytes plus the extension and none is repeated",
        arguments: [
            String(repeating: family, count: 100), String(repeating: "ñ", count: 100),
            String(repeating: "n\u{0303}", count: 100), String(repeating: "字", count: 100),
            String(repeating: "a", count: 230) + family, String(repeating: "👍🏽", count: 60),
        ]
    )
    func bytesLimit(title: String) {
        let names = NoteExportNaming.fileNames(for: Array(repeating: title, count: 120), untitled: "Sin título")

        #expect(names.count == 120)
        #expect(Set(names).count == 120)
        for name in names {
            #expect(name.hasSuffix(".pdf"))
            #expect(name.utf8.count <= 240 + ".pdf".utf8.count)
            // Como la guardaría un sistema de archivos que separa las tildes.
            #expect(name.decomposedStringWithCanonicalMapping.utf8.count <= 240 + ".pdf".utf8.count)
        }
        #expect(names[119].hasSuffix(" (120).pdf"))
    }

    // MARK: - Repetidos

    @Test("given titles that only differ in case when naming then they are numbered in order (CL-4)")
    func repeatedIgnoringCase() {
        #expect(names("Compra", "compra", "Compra") == ["Compra.pdf", "compra (2).pdf", "Compra (3).pdf"])
    }

    @Test("given a title that looks like a numbered one when naming then no name is repeated (CL-6)")
    func numberedTitle() {
        #expect(names("A", "A", "A (2)") == ["A.pdf", "A (2).pdf", "A (2) (2).pdf"])
        #expect(names("A (2)", "A", "A") == ["A (2).pdf", "A.pdf", "A (3).pdf"])
    }

    @Test("given the same accents written in two ways when naming then they count as repeated")
    func repeatedWithDecomposedAccents() {
        #expect(names("Café", "CAFE\u{0301}") == ["Café.pdf", "CAFE\u{0301} (2).pdf"])
    }

    @Test("given titles that become equal after replacing characters when naming then they are numbered")
    func repeatedAfterReplacing() {
        #expect(names("a/b", "a:b", "a_b") == ["a_b.pdf", "a_b (2).pdf", "a_b (3).pdf"])
    }

    @Test("given an untitled note and one titled like it when naming then they are numbered")
    func untitledAndSameTitle() {
        #expect(names("sin título", "") == ["sin título.pdf", "Sin título (2).pdf"])
    }

    // MARK: - Nombre del .zip

    @Test("given one digit date and time parts when naming the archive then they have two digits (RF-29)")
    func archiveNamePadsNumbers() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let date = try Date("2026-03-05T09:05:00Z", strategy: .iso8601)

        let name = NoteExportNaming.archiveName(prefix: "Notas", date: date, timeZone: utc)

        #expect(name == "Notas 2026-03-05 09.05.zip")
    }

    @Test(
        "given any time of the day when naming the archive then the hour has 24-hour format (RF-29)",
        arguments: [
            ("2026-12-28T00:00:00Z", "Notas 2026-12-28 00.00.zip"),
            ("2026-12-28T12:00:00Z", "Notas 2026-12-28 12.00.zip"),
            ("2026-12-28T16:05:00Z", "Notas 2026-12-28 16.05.zip"),
            ("2026-12-28T23:59:59Z", "Notas 2026-12-28 23.59.zip"),
        ]
    )
    func archiveNameUses24Hours(time: String, expected: String) throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let date = try Date(time, strategy: .iso8601)

        #expect(NoteExportNaming.archiveName(prefix: "Notas", date: date, timeZone: utc) == expected)
    }

    @Test("given two minutes of the same day when naming the archives then the names are different (RF-29)")
    func archiveNameChangesWithMinute() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let first = try Date("2026-12-28T16:05:00Z", strategy: .iso8601)
        let second = try Date("2026-12-28T16:06:00Z", strategy: .iso8601)

        let firstName = NoteExportNaming.archiveName(prefix: "Notas", date: first, timeZone: utc)
        let secondName = NoteExportNaming.archiveName(prefix: "Notas", date: second, timeZone: utc)

        #expect(firstName != secondName)
    }

    @Test("given a time near midnight when naming the archive then uses the day and hour of the time zone")
    func archiveNameUsesTimeZone() throws {
        let date = try Date("2026-12-31T23:30:00Z", strategy: .iso8601)
        let utc = try #require(TimeZone(identifier: "UTC"))
        let madrid = try #require(TimeZone(identifier: "Europe/Madrid"))

        let utcName = NoteExportNaming.archiveName(prefix: "Notas", date: date, timeZone: utc)
        let madridName = NoteExportNaming.archiveName(prefix: "Notas", date: date, timeZone: madrid)

        #expect(utcName == "Notas 2026-12-31 23.30.zip")
        #expect(madridName == "Notas 2027-01-01 00.30.zip")
    }

    @Test("given a date when naming the archive then the year is Gregorian, not the one of other calendars")
    func archiveNameIsGregorian() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let date = try Date("2026-12-28T12:00:00Z", strategy: .iso8601)
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = utc
        #expect(buddhist.component(.year, from: date) == 2569)

        let name = NoteExportNaming.archiveName(prefix: "Notas", date: date, timeZone: utc)

        #expect(name == "Notas 2026-12-28 12.00.zip")
    }
}
