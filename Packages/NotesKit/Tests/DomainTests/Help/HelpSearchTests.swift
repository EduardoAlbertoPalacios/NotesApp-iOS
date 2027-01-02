import Testing

@testable import Domain

struct HelpSearchTests {
    private let trash = HelpQuestion.fixture(
        id: "trash",
        question: "¿Cómo recupero una nota eliminada?",
        answer: "Ve a la papelera y elige «Restaurar» antes de que se cumpla el plazo."
    )
    private let categories = HelpQuestion.fixture(
        id: "categories",
        question: "¿Cómo organizo por categoría?",
        answer: "Elige Trabajo o Personal."
    )
    private let theme = HelpQuestion.fixture(
        id: "theme",
        question: "¿Cómo cambio el tema?",
        answer: "Elige Claro u Oscuro."
    )

    private func search(_ query: String) -> [HelpQuestion] {
        HelpSearch.filter([trash, categories, theme], query: query)
    }

    private func matches(question: String = "¿Pregunta?", answer: String = "Respuesta.", query: String) -> Bool {
        !HelpSearch.filter([.fixture(question: question, answer: answer)], query: query).isEmpty
    }

    // MARK: - Pregunta y respuesta (RF-16, RF-17)

    @Test("given word only in one question when searching then returns that question")
    func wordInQuestionMatches() {
        #expect(search("recupero") == [trash])
    }

    @Test("given word only in one answer when searching then returns that question (CL-1)")
    func wordOnlyInAnswerMatches() {
        #expect(search("restaurar") == [trash])
    }

    @Test(
        "given words split between question and answer when searching in any order then matches (CL-2)",
        arguments: ["eliminada plazo", "plazo eliminada"]
    )
    func wordsSplitBetweenQuestionAndAnswerMatch(query: String) {
        #expect(search(query) == [trash])
    }

    @Test("given question missing one of the words when searching then does not match")
    func missingWordDoesNotMatch() {
        #expect(search("eliminada oscuro").isEmpty)
    }

    @Test("given word only formed by joining question end and answer start when searching then does not match")
    func wordAcrossQuestionAndAnswerBoundaryDoesNotMatch() {
        #expect(!matches(question: "abc", answer: "def", query: "cd"))
    }

    // MARK: - Reglas de comparación (RF-18)

    @Test("given part of a word when searching then matches", arguments: ["recup", "cuper", "pero"])
    func partialWordMatches(query: String) {
        #expect(search(query) == [trash])
    }

    @Test(
        "given accents only in text or only in query when searching then matches", arguments: ["categoria", "trabájo"])
    func accentsAreIgnored(query: String) {
        #expect(search(query) == [categories])
    }

    @Test("given diaeresis only in text or only in query when searching then matches")
    func diaeresisIsIgnored() {
        #expect(matches(question: "¿Y el pingüino?", query: "pinguino"))
        #expect(matches(answer: "Foto del pinguino.", query: "pingüino"))
    }

    @Test("given different case when searching then matches", arguments: ["OSCURO", "oscuro", "oScUrO"])
    func caseIsIgnored(query: String) {
        #expect(search(query) == [theme])
    }

    @Test("given text with ñ when searching with n then does not match (CL-3)")
    func nDoesNotMatchEnye() {
        #expect(!matches(question: "¿Y el año?", answer: "Cada año.", query: "ano"))
    }

    @Test("given text with n when searching with ñ then does not match")
    func enyeDoesNotMatchN() {
        #expect(!matches(question: "¿Y el plano?", answer: "En la mano.", query: "año"))
    }

    @Test("given text with ñ when searching with ñ in any case then matches", arguments: ["año", "AÑO"])
    func enyeMatchesEnye(query: String) {
        #expect(matches(answer: "Cada año.", query: query))
    }

    @Test("given query with outer and repeated spaces when searching then ignores them")
    func extraSpacesAreIgnored() {
        #expect(search("   eliminada    plazo  ") == [trash])
    }

    // MARK: - Sin palabras, sin resultados y orden (RF-19, RF-20, RF-21)

    @Test(
        "given query without words when searching then returns all questions in order",
        arguments: ["", "    ", "\t\n "])
    func queryWithoutWordsReturnsAll(query: String) {
        #expect(search(query) == [trash, categories, theme])
    }

    @Test("given word in no question when searching then returns empty list")
    func noMatchesReturnsEmpty() {
        #expect(search("widget").isEmpty)
    }

    @Test("given matches in question and in answer when searching then keeps input order")
    func resultsKeepInputOrder() {
        let inAnswer = HelpQuestion.fixture(id: "z", question: "¿Zeta?", answer: "Toca exportar.")
        let other = HelpQuestion.fixture(id: "m", question: "¿Medio?", answer: "Nada.")
        let inQuestion = HelpQuestion.fixture(id: "a", question: "¿Cómo exportar?", answer: "Así.")

        #expect(HelpSearch.filter([inAnswer, other, inQuestion], query: "exportar") == [inAnswer, inQuestion])
        #expect(HelpSearch.filter([inQuestion, other, inAnswer], query: "exportar") == [inQuestion, inAnswer])
    }
}
