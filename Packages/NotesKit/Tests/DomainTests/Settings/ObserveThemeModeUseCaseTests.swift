import Common
import Testing

@testable import Domain

@Suite(.timeLimit(.minutes(1)))
struct ObserveThemeModeUseCaseTests {
    @Test("given a saved theme when observing and the theme changes then emits the current one and then each change")
    func emitsCurrentThenChanges() async throws {
        let settings = FakeSettingsRepository(themeMode: .light)
        let setThemeMode = SetThemeModeUseCase(settings: settings)
        let modes = ObserveThemeModeUseCase(settings: settings)()

        try setThemeMode(.dark)
        try setThemeMode(.light)

        #expect(await modes.collect(first: 3) == [.light, .dark, .light])
    }

    @Test("given no saved theme when observing and the theme changes then the first emission is the first change")
    func withoutCurrentFirstEmissionIsChange() async throws {
        let settings = FakeSettingsRepository(themeMode: nil)
        let modes = ObserveThemeModeUseCase(settings: settings)()

        try SetThemeModeUseCase(settings: settings)(.dark)

        #expect(await modes.collect(first: 1) == [.dark])
    }

    @Test("given the write fails when the theme changes then observers still receive it")
    func failedWriteIsStillEmitted() async {
        let settings = FakeSettingsRepository(themeMode: .light, failsThemeWrites: true)
        let modes = ObserveThemeModeUseCase(settings: settings)()

        #expect(throws: AppError.storageUnavailable) {
            try SetThemeModeUseCase(settings: settings)(.dark)
        }

        #expect(await modes.collect(first: 2) == [.light, .dark])
    }

    @Test("given two observations when the theme changes then each one receives it")
    func eachObservationIsIndependent() async throws {
        let settings = FakeSettingsRepository(themeMode: .light)
        let observe = ObserveThemeModeUseCase(settings: settings)
        let first = observe()
        let second = observe()

        try SetThemeModeUseCase(settings: settings)(.dark)

        #expect(await first.collect(first: 2) == [.light, .dark])
        #expect(await second.collect(first: 2) == [.light, .dark])
    }

    @Test("given an observation when its consumer is cancelled then the repository subscription ends")
    func cancellationEndsSubscription() async {
        let settings = FakeSettingsRepository(themeMode: .light)
        let modes = ObserveThemeModeUseCase(settings: settings)()
        let consumer = Task {
            for await _ in modes {}
        }
        #expect(settings.themeModeSubscriberCount == 1)

        consumer.cancel()
        await consumer.value

        for _ in 0..<100_000 where settings.themeModeSubscriberCount > 0 {
            await Task.yield()
        }
        #expect(settings.themeModeSubscriberCount == 0)
    }
}
