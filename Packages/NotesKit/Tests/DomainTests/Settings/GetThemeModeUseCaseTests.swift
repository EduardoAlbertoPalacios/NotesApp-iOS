import Testing

@testable import Domain

struct GetThemeModeUseCaseTests {
    @Test(
        "given a saved theme when getting it then returns that theme",
        arguments: ThemeMode.allCases
    )
    func savedThemeIsReturned(mode: ThemeMode) {
        let settings = FakeSettingsRepository(themeMode: mode)

        let result = GetThemeModeUseCase(settings: settings)()

        #expect(result == mode)
    }

    @Test("given no saved theme when getting it then returns light")
    func missingThemeFallsBackToLight() {
        let settings = FakeSettingsRepository(themeMode: nil)

        let result = GetThemeModeUseCase(settings: settings)()

        #expect(result == .light)
        #expect(GetThemeModeUseCase.fallback == .light)
    }
}
