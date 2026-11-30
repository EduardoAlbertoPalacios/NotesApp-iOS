import Common
import Testing

@testable import Domain

struct SetDefaultNoteColorUseCaseTests {
    @Test("given a color when setting the default then the repository stores it")
    func storesColor() throws {
        let settings = FakeSettingsRepository(defaultNoteColor: .aqua)

        try SetDefaultNoteColorUseCase(settings: settings)(.lavender)

        #expect(settings.setDefaultNoteColorCalls == [.lavender])
        #expect(settings.defaultNoteColor == .lavender)
    }

    @Test("given a default set when getting it afterwards then returns the new color")
    func getReflectsSet() throws {
        let settings = FakeSettingsRepository()

        try SetDefaultNoteColorUseCase(settings: settings)(.plain)

        #expect(GetDefaultNoteColorUseCase(settings: settings)() == .plain)
    }

    @Test("given the write fails when setting the default then throws the same AppError")
    func writeFailurePropagates() {
        let settings = FakeSettingsRepository(failsColorWrites: true)

        #expect(throws: AppError.storageUnavailable) {
            try SetDefaultNoteColorUseCase(settings: settings)(.sand)
        }
    }

    @Test(
        "given the write fails when setting the default then the color stays in effect for the session"
    )
    func writeFailureKeepsColorInSession() {
        let settings = FakeSettingsRepository(defaultNoteColor: .aqua, failsColorWrites: true)

        #expect(throws: AppError.storageUnavailable) {
            try SetDefaultNoteColorUseCase(settings: settings)(.sand)
        }

        #expect(GetDefaultNoteColorUseCase(settings: settings)() == .sand)
    }
}
