import Common
import Testing

@testable import Domain

@Suite(.timeLimit(.minutes(1)))
struct ObserveNotesViewModeUseCaseTests {
    @Test("given a saved view when observing and the view changes then emits the current one and then each change")
    func emitsCurrentThenChanges() async throws {
        let settings = FakeSettingsRepository(notesViewMode: .list)
        let setNotesViewMode = SetNotesViewModeUseCase(settings: settings)
        let modes = ObserveNotesViewModeUseCase(settings: settings)()

        try setNotesViewMode(.grid)
        try setNotesViewMode(.list)

        #expect(await modes.collect(first: 3) == [.list, .grid, .list])
    }

    @Test("given no saved view when observing and the view changes then emits grid and then the change")
    func withoutSavedViewEmitsGridFirst() async throws {
        let settings = FakeSettingsRepository(notesViewMode: nil)
        let modes = ObserveNotesViewModeUseCase(settings: settings)()

        try SetNotesViewModeUseCase(settings: settings)(.list)

        #expect(await modes.collect(first: 2) == [.grid, .list])
    }

    @Test("given the write fails when the view changes then observers still receive it")
    func failedWriteIsStillEmitted() async {
        let settings = FakeSettingsRepository(notesViewMode: .grid, failsNotesViewWrites: true)
        let modes = ObserveNotesViewModeUseCase(settings: settings)()

        #expect(throws: AppError.storageUnavailable) {
            try SetNotesViewModeUseCase(settings: settings)(.list)
        }

        #expect(await modes.collect(first: 2) == [.grid, .list])
    }

    @Test("given two observations when the view changes then each one receives it")
    func eachObservationIsIndependent() async throws {
        let settings = FakeSettingsRepository(notesViewMode: .grid)
        let observe = ObserveNotesViewModeUseCase(settings: settings)
        let first = observe()
        let second = observe()

        try SetNotesViewModeUseCase(settings: settings)(.list)

        #expect(await first.collect(first: 2) == [.grid, .list])
        #expect(await second.collect(first: 2) == [.grid, .list])
    }

    @Test("given an observation when its consumer is cancelled then the repository subscription ends")
    func cancellationEndsSubscription() async {
        let settings = FakeSettingsRepository(notesViewMode: .grid)
        let modes = ObserveNotesViewModeUseCase(settings: settings)()
        let consumer = Task {
            for await _ in modes {}
        }
        #expect(settings.notesViewModeSubscriberCount == 1)

        consumer.cancel()
        await consumer.value

        for _ in 0..<100_000 where settings.notesViewModeSubscriberCount > 0 {
            await Task.yield()
        }
        #expect(settings.notesViewModeSubscriberCount == 0)
    }
}
