import Common
import Testing

@testable import Domain

struct ResolveThemeModeUseCaseTests {
    @Test(
        "given a saved theme when resolving then returns it without writing",
        arguments: ThemeMode.allCases
    )
    func savedThemeIsReturned(saved: ThemeMode) {
        let settings = FakeSettingsRepository(themeMode: saved)
        let systemMode: ThemeMode = saved == .light ? .dark : .light

        let result = ResolveThemeModeUseCase(settings: settings)(systemMode: systemMode)

        #expect(result == saved)
        #expect(settings.setThemeModeCalls.isEmpty)
    }

    @Test(
        "given no saved theme when resolving then returns and saves the system mode",
        arguments: ThemeMode.allCases
    )
    func systemModeIsSaved(systemMode: ThemeMode) {
        let settings = FakeSettingsRepository(themeMode: nil)

        let result = ResolveThemeModeUseCase(settings: settings)(systemMode: systemMode)

        #expect(result == systemMode)
        #expect(settings.setThemeModeCalls == [systemMode])
        #expect(settings.themeMode == systemMode)
    }

    @Test("given no saved theme and the write fails when resolving then returns the system mode without throwing")
    func writeFailureIsSwallowed() {
        let settings = FakeSettingsRepository(themeMode: nil, failsThemeWrites: true)

        let result = ResolveThemeModeUseCase(settings: settings)(systemMode: .dark)

        #expect(result == .dark)
        #expect(settings.setThemeModeCalls == [.dark])
        #expect(settings.themeMode == .dark)
    }
}
