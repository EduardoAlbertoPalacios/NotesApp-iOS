import Common
import Domain
import Testing

@testable import Presentation

/// Fila y hoja "Tema" de "Ajustes" (spec 011, RF-2 a RF-5, RF-9 a RF-13, RF-29, RF-30).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SettingsViewModelThemeTests {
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

    // MARK: - Estado inicial (RF-2)

    @Test("given a stored dark theme when opening settings then shows dark with the sheet closed")
    func initialStateWithStoredTheme() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(themeMode: .dark))

        #expect(viewModel.state.theme == .dark)
        #expect(viewModel.state.isThemeSheetPresented == false)
        #expect(viewModel.state.saveError == nil)
    }

    @Test("given no stored theme when opening settings then shows light")
    func initialStateWithoutStoredTheme() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(themeMode: nil))

        #expect(viewModel.state.theme == .light)
    }

    // MARK: - Hoja (RF-3, RF-9 a RF-12)

    @Test("given settings when theme row tapped then the theme sheet opens")
    func themeRowTappedOpensSheet() {
        let viewModel = makeViewModel()

        viewModel.send(.themeRowTapped)

        #expect(viewModel.state.isThemeSheetPresented)
    }

    @Test("given the theme sheet open when another theme is chosen then stores it, shows it and closes the sheet")
    func choosingOtherThemeStoresIt() async {
        let settings = FakeSettingsRepository(themeMode: .light)
        let viewModel = makeViewModel(settings: settings)
        let stream = viewModel.effects()
        viewModel.send(.themeRowTapped)

        viewModel.send(.themeOptionTapped(.dark))

        #expect(viewModel.state.isThemeSheetPresented == false)
        #expect(viewModel.state.theme == .dark)
        #expect(viewModel.state.saveError == nil)
        #expect(settings.setThemeModeCalls == [.dark])
        #expect(GetThemeModeUseCase(settings: settings)() == .dark)
        _ = viewModel.effects()
        var effects = stream.makeAsyncIterator()
        #expect(await effects.next() == nil)
    }

    @Test("given the theme sheet open when the current theme is chosen then closes the sheet without storing")
    func choosingSameThemeOnlyCloses() {
        let settings = FakeSettingsRepository(themeMode: .dark)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.themeRowTapped)

        viewModel.send(.themeOptionTapped(.dark))

        #expect(viewModel.state.isThemeSheetPresented == false)
        #expect(viewModel.state.theme == .dark)
        #expect(settings.setThemeModeCalls.isEmpty)
    }

    @Test("given no stored theme when light is chosen then closes the sheet without storing")
    func choosingFallbackThemeWithoutStoredValueOnlyCloses() {
        let settings = FakeSettingsRepository(themeMode: nil)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.themeRowTapped)

        viewModel.send(.themeOptionTapped(.light))

        #expect(viewModel.state.isThemeSheetPresented == false)
        #expect(viewModel.state.theme == .light)
        #expect(settings.setThemeModeCalls.isEmpty)
    }

    @Test("given the theme sheet closed when a theme option is tapped then nothing changes")
    func themeOptionWithoutSheetDoesNothing() {
        let settings = FakeSettingsRepository(themeMode: .light)
        let viewModel = makeViewModel(settings: settings)
        let initial = viewModel.state

        viewModel.send(.themeOptionTapped(.dark))

        #expect(viewModel.state == initial)
        #expect(settings.setThemeModeCalls.isEmpty)
    }

    @Test("given the theme sheet open when dismissed then closes without changing the theme")
    func themeSheetDismissedClosesWithoutChanges() {
        let settings = FakeSettingsRepository(themeMode: .light)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.themeRowTapped)

        viewModel.send(.themeSheetDismissed)

        #expect(viewModel.state.isThemeSheetPresented == false)
        #expect(viewModel.state.theme == .light)
        #expect(settings.setThemeModeCalls.isEmpty)
    }

    // MARK: - Fallo al guardar (RF-29, RF-30)

    @Test("given storing fails when another theme is chosen then it changes, the sheet closes and the alert shows")
    func saveFailureKeepsThemeAndShowsAlert() {
        let settings = FakeSettingsRepository(themeMode: .light, failsThemeWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.themeRowTapped)

        viewModel.send(.themeOptionTapped(.dark))

        #expect(viewModel.state.theme == .dark)
        #expect(viewModel.state.isThemeSheetPresented == false)
        #expect(viewModel.state.saveError == .theme)
        #expect(settings.setThemeModeCalls == [.dark])
    }

    @Test("given the theme save error alert when dismissed then hides it and keeps the chosen theme")
    func themeSaveErrorDismissedHidesAlert() {
        let settings = FakeSettingsRepository(themeMode: .light, failsThemeWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.themeRowTapped)
        viewModel.send(.themeOptionTapped(.dark))

        viewModel.send(.saveErrorDismissed)

        #expect(viewModel.state.saveError == nil)
        #expect(viewModel.state.theme == .dark)
    }

    @Test("given a failed theme save when another theme is chosen successfully then stores it without the alert")
    func laterThemeChoiceSucceedsAfterFailure() {
        let settings = FakeSettingsRepository(themeMode: .light, failsThemeWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.themeRowTapped)
        viewModel.send(.themeOptionTapped(.dark))
        viewModel.send(.saveErrorDismissed)
        settings.failThemeWrites(false)

        viewModel.send(.themeRowTapped)
        viewModel.send(.themeOptionTapped(.light))

        #expect(viewModel.state.theme == .light)
        #expect(viewModel.state.saveError == nil)
        #expect(settings.setThemeModeCalls == [.dark, .light])
    }

    // MARK: - Cambios desde otra ventana (RF-2)

    @Test("given settings observing the theme when it changes elsewhere then the row shows the new theme")
    func observeThemeFollowsExternalChanges() async throws {
        let settings = FakeSettingsRepository(themeMode: .light)
        let viewModel = makeViewModel(settings: settings)
        let observing = Task { await viewModel.observeTheme() }
        await waitUntil { settings.themeModeSubscriberCount == 1 }

        try settings.setThemeMode(.dark)
        await waitUntil { viewModel.state.theme == .dark }

        #expect(viewModel.state.theme == .dark)
        #expect(viewModel.state.isThemeSheetPresented == false)
        observing.cancel()
        await observing.value
    }

    @Test("given the theme observation cancelled when observing again then still receives changes")
    func observeThemeAgainAfterCancellation() async throws {
        let settings = FakeSettingsRepository(themeMode: .light)
        let viewModel = makeViewModel(settings: settings)
        let first = Task { await viewModel.observeTheme() }
        await waitUntil { settings.themeModeSubscriberCount == 1 }
        first.cancel()
        await first.value
        await waitUntil { settings.themeModeSubscriberCount == 0 }
        let second = Task { await viewModel.observeTheme() }
        await waitUntil { settings.themeModeSubscriberCount == 1 }

        try settings.setThemeMode(.dark)
        await waitUntil { viewModel.state.theme == .dark }

        #expect(viewModel.state.theme == .dark)
        second.cancel()
        await second.value
    }

    // MARK: - Efectos

    @Test("given the theme sheet used and effects resubscribed when back tapped then the new stream receives close")
    func effectsSurviveResubscriptionAfterThemeChange() async {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(themeMode: .light))
        let first = viewModel.effects()
        let consumer = Task { for await _ in first {} }
        viewModel.send(.themeRowTapped)
        viewModel.send(.themeOptionTapped(.dark))
        consumer.cancel()
        await consumer.value
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }
}
