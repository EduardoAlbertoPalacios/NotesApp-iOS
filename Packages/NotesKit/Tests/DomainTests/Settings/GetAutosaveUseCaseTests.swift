import Testing

@testable import Domain

struct GetAutosaveUseCaseTests {
    @Test("given a saved value when getting autosave then returns it", arguments: [true, false])
    func savedValueIsReturned(isEnabled: Bool) {
        let settings = FakeSettingsRepository(isAutosaveEnabled: isEnabled)

        let result = GetAutosaveUseCase(settings: settings)()

        #expect(result == isEnabled)
    }

    @Test("given no readable value when getting autosave then is enabled without writing anything (RF-5, RF-6)")
    func missingValueFallsBackToEnabled() {
        let settings = FakeSettingsRepository(isAutosaveEnabled: nil)

        let result = GetAutosaveUseCase(settings: settings)()

        #expect(result)
        #expect(settings.setAutosaveEnabledCalls.isEmpty)
        #expect(settings.isAutosaveEnabled == nil)
    }
}
