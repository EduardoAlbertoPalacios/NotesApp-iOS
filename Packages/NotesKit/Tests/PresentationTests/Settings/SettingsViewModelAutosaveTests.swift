import Common
import Domain
import Observation
import Synchronization
import Testing

@testable import Presentation

/// Fila "Guardado automático" de "Ajustes" (spec 016, RF-2 a RF-5, RF-7, RF-8).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SettingsViewModelAutosaveTests {
    private func makeViewModel(settings: FakeSettingsRepository = FakeSettingsRepository()) -> SettingsViewModel {
        SettingsViewModel(
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: settings),
            setDefaultNoteColor: SetDefaultNoteColorUseCase(settings: settings),
            getThemeMode: GetThemeModeUseCase(settings: settings),
            setThemeMode: SetThemeModeUseCase(settings: settings),
            observeThemeMode: ObserveThemeModeUseCase(settings: settings),
            getNotesViewMode: GetNotesViewModeUseCase(settings: settings),
            setNotesViewMode: SetNotesViewModeUseCase(settings: settings),
            observeNotesViewMode: ObserveNotesViewModeUseCase(settings: settings),
            getAutosave: GetAutosaveUseCase(settings: settings),
            setAutosave: SetAutosaveUseCase(settings: settings),
            observeAutosave: ObserveAutosaveUseCase(settings: settings),
            observeTrash: ObserveTrashUseCase(repository: FakeNoteRepository()),
            getTrashRetention: GetTrashRetentionUseCase(settings: settings),
            dateProvider: FixedDateProvider(),
            appVersion: "1.0"
        )
    }

    // MARK: - Estado inicial (RF-2, RF-5)

    @Test(
        "given a stored value or none when opening settings then the row shows it, enabled by default",
        arguments: [(nil, true), (true, true), (false, false)] as [(Bool?, Bool)])
    func initialState(stored: Bool?, expected: Bool) {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(isAutosaveEnabled: stored))

        #expect(viewModel.state.isAutosaveEnabled == expected)
        #expect(viewModel.state.saveError == nil)
    }

    // MARK: - Tocar la fila (RF-3, RF-4)

    @Test("given the row when tapped then toggles, stores the value and emits no effects", arguments: [true, false])
    func rowTappedTogglesAndStores(initial: Bool) async {
        let settings = FakeSettingsRepository(isAutosaveEnabled: initial)
        let viewModel = makeViewModel(settings: settings)
        let stream = viewModel.effects()

        viewModel.send(.autosaveRowTapped)

        #expect(viewModel.state.isAutosaveEnabled == !initial)
        #expect(viewModel.state.saveError == nil)
        #expect(settings.setAutosaveEnabledCalls == [!initial])
        #expect(GetAutosaveUseCase(settings: settings)() == !initial)
        _ = viewModel.effects()
        var effects = stream.makeAsyncIterator()
        #expect(await effects.next() == nil)
    }

    @Test("given the row observed when tapped twice in a row then late updates do not undo the second tap")
    func twoTapsIgnoreLateUpdates() async {
        let settings = FakeSettingsRepository(isAutosaveEnabled: true)
        let viewModel = makeViewModel(settings: settings)
        let observing = Task { await viewModel.observeAutosaveSetting() }
        await waitUntil { settings.autosaveSubscriberCount == 1 }
        await yieldMany()

        viewModel.send(.autosaveRowTapped)
        viewModel.send(.autosaveRowTapped)
        #expect(viewModel.state.isAutosaveEnabled)
        // Mirar solo el valor final no basta: la emisión del primer toque lo cambiaría un instante.
        let hasChanged = Mutex(false)
        withObservationTracking {
            _ = viewModel.state
        } onChange: {
            hasChanged.withLock { $0 = true }
        }
        await yieldMany()

        #expect(hasChanged.withLock { $0 } == false)
        #expect(viewModel.state.isAutosaveEnabled)
        #expect(settings.setAutosaveEnabledCalls == [false, true])
        observing.cancel()
        await observing.value
    }

    @Test("given other settings when the row is tapped then theme, color and notes view do not change")
    func rowTappedKeepsOtherSettings() {
        let settings = FakeSettingsRepository(
            defaultNoteColor: .mint, themeMode: .dark, notesViewMode: .list, isAutosaveEnabled: true)
        let viewModel = makeViewModel(settings: settings)
        var expected = viewModel.state
        expected.isAutosaveEnabled = false

        viewModel.send(.autosaveRowTapped)

        #expect(viewModel.state == expected)
        #expect(settings.setDefaultNoteColorCalls.isEmpty)
        #expect(settings.setThemeModeCalls.isEmpty)
        #expect(settings.setNotesViewModeCalls.isEmpty)
    }

    // MARK: - Fallo al guardar (RF-7, RF-8)

    @Test("given storing fails when the row is tapped then the chosen value stays in effect and the alert shows")
    func saveFailureKeepsValueAndShowsAlert() async {
        let settings = FakeSettingsRepository(isAutosaveEnabled: true, failsAutosaveWrites: true)
        let viewModel = makeViewModel(settings: settings)
        let observing = Task { await viewModel.observeAutosaveSetting() }
        await waitUntil { settings.autosaveSubscriberCount == 1 }

        viewModel.send(.autosaveRowTapped)
        await yieldMany()

        #expect(viewModel.state.saveError == .autosave)
        #expect(viewModel.state.isAutosaveEnabled == false)
        #expect(GetAutosaveUseCase(settings: settings)() == false)
        #expect(makeViewModel(settings: settings).state.isAutosaveEnabled == false)
        observing.cancel()
        await observing.value
    }

    @Test("given the autosave save error alert when dismissed then hides it and keeps the chosen value")
    func saveErrorDismissedHidesAlert() {
        let settings = FakeSettingsRepository(isAutosaveEnabled: true, failsAutosaveWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.autosaveRowTapped)

        viewModel.send(.saveErrorDismissed)

        #expect(viewModel.state.saveError == nil)
        #expect(viewModel.state.isAutosaveEnabled == false)
    }

    // MARK: - Cambios desde otra ventana (RF-2)

    @Test("given settings observing autosave when it changes elsewhere then only its row changes")
    func observationFollowsExternalChanges() async throws {
        let settings = FakeSettingsRepository(
            defaultNoteColor: .mint, themeMode: .dark, notesViewMode: .list, isAutosaveEnabled: true)
        let viewModel = makeViewModel(settings: settings)
        var expected = viewModel.state
        expected.isAutosaveEnabled = false
        let observing = Task { await viewModel.observeAutosaveSetting() }
        await waitUntil { settings.autosaveSubscriberCount == 1 }

        try settings.setAutosaveEnabled(false)
        await waitUntil { viewModel.state.isAutosaveEnabled == false }

        #expect(viewModel.state == expected)
        observing.cancel()
        await observing.value
    }

    @Test("given the observation cancelled when observing again then it had ended and receives changes again")
    func observationEndsAndRestarts() async throws {
        let settings = FakeSettingsRepository(isAutosaveEnabled: true)
        let viewModel = makeViewModel(settings: settings)
        let first = Task { await viewModel.observeAutosaveSetting() }
        await waitUntil { settings.autosaveSubscriberCount == 1 }
        first.cancel()
        await first.value
        await waitUntil { settings.autosaveSubscriberCount == 0 }
        try settings.setAutosaveEnabled(false)
        await yieldMany()
        #expect(viewModel.state.isAutosaveEnabled)

        let second = Task { await viewModel.observeAutosaveSetting() }
        await waitUntil { viewModel.state.isAutosaveEnabled == false }
        await waitUntil { settings.autosaveSubscriberCount == 1 }
        try settings.setAutosaveEnabled(true)
        await waitUntil { viewModel.state.isAutosaveEnabled }

        second.cancel()
        await second.value
    }
}
