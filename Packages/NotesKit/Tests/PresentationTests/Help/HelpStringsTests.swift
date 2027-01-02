import Testing

@testable import Presentation

/// Textos de "Ayuda y comentarios" (spec 017, RF-21, RF-33 y RF-34).
struct HelpStringsTests {
    @Test(
        "given a searched text when reading the no matches message then quotes it without outer spaces (RF-21)",
        arguments: [
            ("hsysh", "No hay preguntas que coincidan con «hsysh»"),
            ("  dos  palabras \n", "No hay preguntas que coincidan con «dos  palabras»"),
        ])
    func noMatches(searchText: String, expected: String) {
        #expect(HelpStrings.noMatches(searchText) == expected)
    }

    @Test(
        "given each announcement when reading its text then says the count or the no matches message (RF-33, RF-34)",
        arguments: [
            (HelpAnnouncement.results(1), "1 resultado"),
            (.results(3), "3 resultados"),
            (.noMatches("hsysh"), "No hay preguntas que coincidan con «hsysh»"),
        ])
    func announcement(announcement: HelpAnnouncement, expected: String) {
        #expect(HelpStrings.text(announcement) == expected)
    }
}
