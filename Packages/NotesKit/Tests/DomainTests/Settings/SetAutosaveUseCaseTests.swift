import Common
import Testing

@testable import Domain

struct SetAutosaveUseCaseTests {
    @Test("given a value when setting autosave then the repository stores it", arguments: [true, false])
    func storesValue(isEnabled: Bool) throws {
        let settings = FakeSettingsRepository()

        try SetAutosaveUseCase(settings: settings)(isEnabled)

        #expect(settings.setAutosaveEnabledCalls == [isEnabled])
        #expect(settings.isAutosaveEnabled == isEnabled)
    }

    @Test("given the write fails when setting autosave then throws the same AppError and stays in effect (RF-7)")
    func writeFailurePropagatesAndKeepsValue() {
        let settings = FakeSettingsRepository(isAutosaveEnabled: true, failsAutosaveWrites: true)

        #expect(throws: AppError.storageUnavailable) {
            try SetAutosaveUseCase(settings: settings)(false)
        }

        #expect(GetAutosaveUseCase(settings: settings)() == false)
    }
}
