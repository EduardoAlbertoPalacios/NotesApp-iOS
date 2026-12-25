import Common
import Testing

@testable import Domain

struct TrashRetentionUseCasesTests {
    @Test("given no saved retention when getting it then returns 30 days without writing anything (RF-60)")
    func missingFallsBackTo30Days() {
        let settings = FakeSettingsRepository(trashRetention: nil)

        #expect(GetTrashRetentionUseCase(settings: settings)() == .days30)
        #expect(settings.setTrashRetentionCalls.isEmpty)
    }

    @Test(
        "given a retention that cannot be read when getting it then returns never without writing anything (RF-61)",
        arguments: [AppError.corruptedData, .storageUnavailable]
    )
    func unreadableFallsBackToNever(error: AppError) {
        let settings = FakeSettingsRepository(trashRetentionReadFailure: error)

        #expect(GetTrashRetentionUseCase(settings: settings)() == .never)
        #expect(settings.setTrashRetentionCalls.isEmpty)
    }

    @Test("given a saved retention when getting it then returns it", arguments: TrashRetention.allCases)
    func savedIsReturned(retention: TrashRetention) {
        let settings = FakeSettingsRepository(trashRetention: retention)

        #expect(GetTrashRetentionUseCase(settings: settings)() == retention)
    }

    @Test("given a retention when setting it then saves it (RF-59)", arguments: TrashRetention.allCases)
    func setSaves(retention: TrashRetention) throws {
        let settings = FakeSettingsRepository()

        try SetTrashRetentionUseCase(settings: settings)(retention)

        #expect(settings.setTrashRetentionCalls == [retention])
        #expect(try settings.trashRetention == retention)
    }

    @Test("given an unreadable retention when setting another then the new one applies (RF-61)")
    func setReplacesUnreadable() throws {
        let settings = FakeSettingsRepository(trashRetentionReadFailure: .corruptedData)

        try SetTrashRetentionUseCase(settings: settings)(.days7)

        #expect(GetTrashRetentionUseCase(settings: settings)() == .days7)
    }

    @Test("given saving fails when setting a retention then throws and the previous one applies (RF-62)")
    func setPropagatesError() {
        let settings = FakeSettingsRepository(trashRetention: .days90, failsTrashRetentionWrites: true)

        #expect(throws: AppError.storageUnavailable) {
            try SetTrashRetentionUseCase(settings: settings)(.days7)
        }
        #expect(GetTrashRetentionUseCase(settings: settings)() == .days90)
    }
}
