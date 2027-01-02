import Domain
import Foundation
import Observation

/// ViewModel de "Ayuda y comentarios" (spec 017).
@MainActor @Observable
final class HelpViewModel {
    /// Tiempo sin cambios en el buscador antes de anunciar el resultado (RF-33).
    static let announcementDelay: Duration = .seconds(1)

    private(set) var state: HelpState
    @ObservationIgnored private var effectContinuation: AsyncStream<HelpEffect>.Continuation?
    @ObservationIgnored private var pendingAnnouncement: Task<Void, Never>?
    private let clock: any Clock<Duration>

    init(getQuestions: GetHelpQuestionsUseCase, clock: any Clock<Duration>) {
        state = HelpState(questions: getQuestions())
        self.clock = clock
    }

    /// Crea un stream nuevo por suscripción (ver `CLAUDE.md`).
    func effects() -> AsyncStream<HelpEffect> {
        effectContinuation?.finish()
        let (stream, continuation) = AsyncStream.makeStream(of: HelpEffect.self)
        effectContinuation = continuation
        return stream
    }

    func send(_ intent: HelpIntent) {
        switch intent {
        case .backTapped:
            emit(.close)
        case .searchTextChanged(let text):
            // `TextField` puede repetir el mismo texto al ganar o perder el foco: no reinicia el anuncio.
            guard text != state.searchText else { return }
            setSearchText(text)
        case .clearSearchTapped:
            guard !state.searchText.isEmpty else { return }
            setSearchText("")
        case .questionTapped(let id):
            if state.expandedIDs.remove(id) == nil {
                state.expandedIDs.insert(id)
            }
        }
    }

    private func setSearchText(_ text: String) {
        state.searchText = text
        scheduleAnnouncement()
    }

    /// Cada cambio reinicia la espera: solo se anuncia tras 1 s sin cambios (RF-33, RF-34).
    private func scheduleAnnouncement() {
        pendingAnnouncement?.cancel()
        pendingAnnouncement = nil
        guard state.isSearching else { return }
        let clock = clock
        pendingAnnouncement = Task { [weak self] in
            // `try?` justificado: `Clock.sleep` no usa typed throws y solo falla al cancelarse
            // (el texto volvió a cambiar), lo que se comprueba justo después.
            try? await clock.sleep(for: Self.announcementDelay)
            guard !Task.isCancelled else { return }
            self?.announceResults()
        }
    }

    private func announceResults() {
        let count = state.results.count
        if count == 0 {
            emit(.announce(.noMatches(state.searchText.trimmingCharacters(in: .whitespacesAndNewlines))))
        } else {
            emit(.announce(.results(count)))
        }
    }

    private func emit(_ effect: HelpEffect) {
        effectContinuation?.yield(effect)
    }
}
