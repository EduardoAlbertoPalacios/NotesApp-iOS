import Common
import Testing

@testable import Domain

struct SetThemeModeUseCaseTests {
    @Test(
        "given a theme when setting it then the repository stores it",
        arguments: ThemeMode.allCases
    )
    func storesTheme(mode: ThemeMode) throws {
        let settings = FakeSettingsRepository()

        try SetThemeModeUseCase(settings: settings)(mode)

        #expect(settings.setThemeModeCalls == [mode])
        #expect(settings.themeMode == mode)
    }

    @Test("given a theme set when getting it afterwards then returns the new theme")
    func getReflectsSet() throws {
        let settings = FakeSettingsRepository(themeMode: .light)

        try SetThemeModeUseCase(settings: settings)(.dark)

        #expect(GetThemeModeUseCase(settings: settings)() == .dark)
    }

    @Test("given the write fails when setting the theme then throws the same AppError")
    func writeFailurePropagates() {
        let settings = FakeSettingsRepository(failsThemeWrites: true)

        #expect(throws: AppError.storageUnavailable) {
            try SetThemeModeUseCase(settings: settings)(.dark)
        }
    }

    @Test("given the write fails when setting the theme then the theme stays in effect for the session")
    func writeFailureKeepsThemeInSession() {
        let settings = FakeSettingsRepository(themeMode: .light, failsThemeWrites: true)

        #expect(throws: AppError.storageUnavailable) {
            try SetThemeModeUseCase(settings: settings)(.dark)
        }

        #expect(GetThemeModeUseCase(settings: settings)() == .dark)
    }
}
