import Common
import Testing

@testable import Domain

@Suite(.timeLimit(.minutes(1)))
struct ObserveAutosaveUseCaseTests {
    @Test("given a saved value when observing and autosave changes then emits the current one and then each change")
    func emitsCurrentThenChanges() async throws {
        let settings = FakeSettingsRepository(isAutosaveEnabled: false)
        let setAutosave = SetAutosaveUseCase(settings: settings)
        let values = ObserveAutosaveUseCase(settings: settings)()

        try setAutosave(true)
        try setAutosave(false)

        #expect(await values.collect(first: 3) == [false, true, false])
    }

    @Test("given no saved value when observing and autosave changes then emits enabled and then the change")
    func withoutSavedValueEmitsEnabledFirst() async throws {
        let settings = FakeSettingsRepository(isAutosaveEnabled: nil)
        let values = ObserveAutosaveUseCase(settings: settings)()

        try SetAutosaveUseCase(settings: settings)(false)

        #expect(await values.collect(first: 2) == [true, false])
    }

    @Test("given the write fails when autosave changes then observers still receive it")
    func failedWriteIsStillEmitted() async {
        let settings = FakeSettingsRepository(isAutosaveEnabled: true, failsAutosaveWrites: true)
        let values = ObserveAutosaveUseCase(settings: settings)()

        #expect(throws: AppError.storageUnavailable) {
            try SetAutosaveUseCase(settings: settings)(false)
        }

        #expect(await values.collect(first: 2) == [true, false])
    }

    @Test("given two observations when autosave changes then each one receives it")
    func eachObservationIsIndependent() async throws {
        let settings = FakeSettingsRepository(isAutosaveEnabled: true)
        let observe = ObserveAutosaveUseCase(settings: settings)
        let first = observe()
        let second = observe()

        try SetAutosaveUseCase(settings: settings)(false)

        #expect(await first.collect(first: 2) == [true, false])
        #expect(await second.collect(first: 2) == [true, false])
    }

    @Test("given an observation when its consumer is cancelled then the repository subscription ends")
    func cancellationEndsSubscription() async {
        let settings = FakeSettingsRepository(isAutosaveEnabled: true)
        let values = ObserveAutosaveUseCase(settings: settings)()
        let consumer = Task {
            for await _ in values {}
        }
        #expect(settings.autosaveSubscriberCount == 1)

        consumer.cancel()
        await consumer.value

        for _ in 0..<100_000 where settings.autosaveSubscriberCount > 0 {
            await Task.yield()
        }
        #expect(settings.autosaveSubscriberCount == 0)
    }
}
