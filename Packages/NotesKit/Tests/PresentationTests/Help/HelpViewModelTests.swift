import Domain
import Testing

@testable import Presentation

/// ViewModel de "Ayuda y comentarios" (spec 017, RF-3, RF-10 a RF-13, RF-16, RF-17, RF-19 a RF-24, RF-33,
/// RF-34, CL-1, CL-2 y CL-4). Las reglas de coincidencia están en `HelpSearchTests` (Domain).
///
/// Para comprobar que no hay anuncio se envía "Volver": si `.close` es el siguiente efecto, no había
/// nada antes.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct HelpViewModelTests {
    private let clock = ManualClock()

    private let storage = HelpQuestion(
        id: "storage", question: "¿Dónde se guardan mis notas?", answer: "En este dispositivo.")
    private let trash = HelpQuestion(
        id: "trash", question: "¿Cómo recupero una nota eliminada?", answer: "Toca «Restaurar» antes del plazo.")
    private let theme = HelpQuestion(
        id: "theme", question: "¿Cómo cambio el tema?", answer: "Ve a Ajustes y elige Claro u Oscuro.")

    private var all: [HelpQuestion] { [storage, trash, theme] }

    private func makeViewModel() -> HelpViewModel {
        HelpViewModel(
            getQuestions: GetHelpQuestionsUseCase(repository: FakeHelpRepository(questions: all)), clock: clock)
    }

    /// Escribe y espera a que la espera del anuncio esté dormida en el reloj.
    private func search(_ text: String, in viewModel: HelpViewModel) async {
        viewModel.send(.searchTextChanged(text))
        await waitUntil { clock.sleeperCount == 1 }
    }

    // MARK: - Estado inicial (RF-8, RF-10, RF-30)

    @Test("given the repository questions when created then shows all of them closed, in order and without search")
    func initialState() {
        let state = makeViewModel().state

        #expect(state.questions == all)
        #expect(state.results == all)
        #expect(state.expandedIDs.isEmpty)
        #expect(state.searchText == "")
        #expect(!state.isSearching)
        #expect(!state.hasNoResults)
    }

    // MARK: - Abrir y cerrar (RF-11 a RF-13)

    @Test("given closed questions when tapping two then both are open and the other stays closed")
    func openingKeepsOthers() {
        let viewModel = makeViewModel()

        viewModel.send(.questionTapped(storage.id))
        #expect(viewModel.state.expandedIDs == [storage.id])

        viewModel.send(.questionTapped(theme.id))
        #expect(viewModel.state.expandedIDs == [storage.id, theme.id])
    }

    @Test("given two open questions when tapping one then only that one closes")
    func closingKeepsOthers() {
        let viewModel = makeViewModel()
        viewModel.send(.questionTapped(storage.id))
        viewModel.send(.questionTapped(theme.id))

        viewModel.send(.questionTapped(storage.id))

        #expect(viewModel.state.expandedIDs == [theme.id])
    }

    // MARK: - Conservar las abiertas (RF-24, CL-1, CL-4)

    @Test("given open questions when a search hides one then both stay open, also after clearing")
    func searchKeepsExpanded() {
        let viewModel = makeViewModel()
        viewModel.send(.questionTapped(storage.id))
        viewModel.send(.questionTapped(trash.id))

        viewModel.send(.searchTextChanged("eliminada"))
        #expect(viewModel.state.results == [trash])
        #expect(viewModel.state.expandedIDs == [storage.id, trash.id])

        viewModel.send(.clearSearchTapped)
        #expect(viewModel.state.results == all)
        #expect(viewModel.state.expandedIDs == [storage.id, trash.id])
    }

    @Test("given a search matching only an answer when filtering then the question appears closed")
    func answerMatchStaysClosed() {
        let viewModel = makeViewModel()

        viewModel.send(.searchTextChanged("restaurar"))

        #expect(viewModel.state.results == [trash])
        #expect(viewModel.state.expandedIDs.isEmpty)
    }

    @Test("given a question closed while filtering when clearing then it stays closed and the hidden one open")
    func togglingWhileFiltering() {
        let viewModel = makeViewModel()
        viewModel.send(.questionTapped(storage.id))
        viewModel.send(.questionTapped(trash.id))
        viewModel.send(.searchTextChanged("eliminada"))

        viewModel.send(.questionTapped(trash.id))
        viewModel.send(.clearSearchTapped)

        #expect(viewModel.state.expandedIDs == [storage.id])
    }

    // MARK: - Buscar (RF-16, RF-17, RF-19 a RF-23)

    @Test(
        "given questions when searching then shows the matches in the original order",
        arguments: [
            ("como", ["trash", "theme"]), ("nota", ["storage", "trash"]), ("plazo eliminada", ["trash"]),
            (" OSCURO ", ["theme"]),
        ])
    func matches(searchText: String, expected: [HelpQuestion.ID]) {
        let viewModel = makeViewModel()

        viewModel.send(.searchTextChanged(searchText))

        #expect(viewModel.state.searchText == searchText)
        #expect(viewModel.state.results.map(\.id) == expected)
        #expect(viewModel.state.isSearching)
        #expect(!viewModel.state.hasNoResults)
    }

    @Test("given an active search when the text becomes empty or only spaces then shows all", arguments: ["", "   "])
    func blankSearch(searchText: String) {
        let viewModel = makeViewModel()
        viewModel.send(.searchTextChanged("eliminada"))

        viewModel.send(.searchTextChanged(searchText))

        #expect(viewModel.state.searchText == searchText)
        #expect(viewModel.state.results == all)
        #expect(!viewModel.state.isSearching)
        #expect(!viewModel.state.hasNoResults)
    }

    @Test("given a text without matches when searching then there are no results")
    func noResults() {
        let viewModel = makeViewModel()

        viewModel.send(.searchTextChanged("hsysh"))

        #expect(viewModel.state.results.isEmpty)
        #expect(viewModel.state.hasNoResults)
    }

    @Test("given a search without results when clearing then the text is empty and shows all")
    func clear() {
        let viewModel = makeViewModel()
        viewModel.send(.searchTextChanged("hsysh"))

        viewModel.send(.clearSearchTapped)

        #expect(viewModel.state.searchText == "")
        #expect(viewModel.state.results == all)
        #expect(!viewModel.state.hasNoResults)
    }

    // MARK: - Anuncio a VoiceOver (RF-33, RF-34)

    @Test(
        "given a search when one second passes then announces the count or the trimmed text, not before",
        arguments: [
            ("eliminada", HelpAnnouncement.results(1)), ("nota", .results(2)), ("  hsysh  ", .noMatches("hsysh")),
        ])
    func announcesAfterOneSecond(searchText: String, expected: HelpAnnouncement) async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        await search(searchText, in: viewModel)

        clock.advance(by: .milliseconds(999))
        await yieldMany()
        viewModel.send(.backTapped)
        #expect(await effects.next() == .close)

        clock.advance(by: .milliseconds(1))
        #expect(await effects.next() == .announce(expected))
    }

    @Test("given a pending announcement when typing again then waits another second and announces only the last search")
    func typingRestartsAnnouncement() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        await search("nota", in: viewModel)
        clock.advance(by: .milliseconds(600))

        await search("nota eliminada", in: viewModel)
        clock.advance(by: .milliseconds(600))
        await yieldMany()
        viewModel.send(.backTapped)
        #expect(await effects.next() == .close)

        clock.advance(by: .milliseconds(400))
        #expect(await effects.next() == .announce(.results(1)))

        clock.advance(by: .seconds(5))
        await yieldMany()
        viewModel.send(.backTapped)
        #expect(await effects.next() == .close)
    }

    @Test(
        "given a pending announcement when the search is cleared or left blank then nothing is announced",
        arguments: [HelpIntent.clearSearchTapped, .searchTextChanged(""), .searchTextChanged("  ")])
    func clearingCancelsAnnouncement(intent: HelpIntent) async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        await search("nota", in: viewModel)

        viewModel.send(intent)
        clock.advance(by: .seconds(5))
        await yieldMany()
        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(clock.sleeperCount == 0)
    }

    @Test("given a pending announcement when the same text arrives again then the wait does not restart")
    func sameTextKeepsWait() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        await search("nota", in: viewModel)
        clock.advance(by: .milliseconds(600))

        viewModel.send(.searchTextChanged("nota"))
        await yieldMany()
        clock.advance(by: .milliseconds(400))
        await yieldMany()
        viewModel.send(.backTapped)

        #expect(await effects.next() == .announce(.results(2)))
    }

    @Test("given an announced search when the same text arrives again then it is not announced twice")
    func sameTextIsNotAnnouncedAgain() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        await search("nota", in: viewModel)
        clock.advance(by: .seconds(1))
        #expect(await effects.next() == .announce(.results(2)))

        viewModel.send(.searchTextChanged("nota"))
        await yieldMany()
        clock.advance(by: .seconds(5))
        await yieldMany()
        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }

    // MARK: - Volver y efectos (RF-3)

    @Test("given the help when back tapped then emits close")
    func back() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }

    @Test("given effects subscribed again when something happens then the old stream ends and the new one receives it")
    func resubscribe() async {
        let viewModel = makeViewModel()
        var old = viewModel.effects().makeAsyncIterator()
        var new = viewModel.effects().makeAsyncIterator()

        await search("nota", in: viewModel)
        clock.advance(by: .seconds(1))
        #expect(await new.next() == .announce(.results(2)))
        viewModel.send(.backTapped)

        #expect(await new.next() == .close)
        #expect(await old.next() == nil)
    }
}
