import Domain
import Testing

@testable import Presentation

/// Tema de cada ventana (spec 011, RF-14 a RF-17, plan D-7).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct AppThemeViewModelTests {
    private func makeViewModel(
        initialTheme: ThemeMode = .light,
        settings: FakeSettingsRepository = FakeSettingsRepository()
    ) -> AppThemeViewModel {
        AppThemeViewModel(initialTheme: initialTheme, observeThemeMode: ObserveThemeModeUseCase(settings: settings))
    }

    @Test("given an initial theme when the view model is created then it starts with that theme")
    func startsWithInitialTheme() {
        let viewModel = makeViewModel(initialTheme: .dark)

        #expect(viewModel.theme == .dark)
    }

    @Test("given the view model observing when the theme is set several times then follows each change")
    func observeFollowsEachChange() async throws {
        let settings = FakeSettingsRepository(themeMode: .light)
        let viewModel = makeViewModel(initialTheme: .light, settings: settings)
        let observing = Task { await viewModel.observe() }
        await waitUntil { settings.themeModeSubscriberCount == 1 }

        try settings.setThemeMode(.dark)
        await waitUntil { viewModel.theme == .dark }
        try settings.setThemeMode(.light)
        await waitUntil { viewModel.theme == .light }

        #expect(viewModel.theme == .light)
        observing.cancel()
        await observing.value
    }

    @Test("given a stored theme different from the initial one when observing starts then applies the stored theme")
    func observeAppliesCurrentStoredTheme() async {
        let settings = FakeSettingsRepository(themeMode: .dark)
        let viewModel = makeViewModel(initialTheme: .light, settings: settings)
        let observing = Task { await viewModel.observe() }

        await waitUntil { viewModel.theme == .dark }

        #expect(viewModel.theme == .dark)
        observing.cancel()
        await observing.value
    }

    @Test("given the observing task cancelled when observing again then still receives changes")
    func observeAgainAfterCancellation() async throws {
        let settings = FakeSettingsRepository(themeMode: .light)
        let viewModel = makeViewModel(initialTheme: .light, settings: settings)
        let first = Task { await viewModel.observe() }
        await waitUntil { settings.themeModeSubscriberCount == 1 }
        first.cancel()
        await first.value
        await waitUntil { settings.themeModeSubscriberCount == 0 }
        let second = Task { await viewModel.observe() }
        await waitUntil { settings.themeModeSubscriberCount == 1 }

        try settings.setThemeMode(.dark)
        await waitUntil { viewModel.theme == .dark }

        #expect(viewModel.theme == .dark)
        second.cancel()
        await second.value
    }

    @Test("given the observing task when cancelled then observe returns and the subscription closes")
    func cancellationEndsObservation() async {
        let settings = FakeSettingsRepository(themeMode: .light)
        let viewModel = makeViewModel(initialTheme: .light, settings: settings)
        let observing = Task { await viewModel.observe() }
        await waitUntil { settings.themeModeSubscriberCount == 1 }

        observing.cancel()
        await observing.value
        await waitUntil { settings.themeModeSubscriberCount == 0 }

        #expect(viewModel.theme == .light)
    }
}
