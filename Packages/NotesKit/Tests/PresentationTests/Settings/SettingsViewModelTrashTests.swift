import Common
import Domain
import Testing

@testable import Presentation

/// Fila "Papelera" de "Ajustes" (spec 014, RF-16 a RF-20, RF-65, RF-71).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SettingsViewModelTrashTests {
    private func makeViewModel(
        repository: FakeNoteRepository = FakeNoteRepository(),
        settings: FakeSettingsRepository = FakeSettingsRepository()
    ) -> SettingsViewModel {
        SettingsViewModel(
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: settings),
            setDefaultNoteColor: SetDefaultNoteColorUseCase(settings: settings),
            getThemeMode: GetThemeModeUseCase(settings: settings),
            setThemeMode: SetThemeModeUseCase(settings: settings),
            observeThemeMode: ObserveThemeModeUseCase(settings: settings),
            getNotesViewMode: GetNotesViewModeUseCase(settings: settings),
            setNotesViewMode: SetNotesViewModeUseCase(settings: settings),
            observeNotesViewMode: ObserveNotesViewModeUseCase(settings: settings),
            getAutosave: GetAutosaveUseCase(settings: settings),
            setAutosave: SetAutosaveUseCase(settings: settings),
            observeAutosave: ObserveAutosaveUseCase(settings: settings),
            observeTrash: ObserveTrashUseCase(repository: repository),
            getTrashRetention: GetTrashRetentionUseCase(settings: settings),
            dateProvider: FixedDateProvider(.trashNow),
            appVersion: "1.0"
        )
    }

    @Test("given settings just opened when the trash is not read yet then the count is unknown")
    func initialCountIsUnknown() {
        #expect(makeViewModel(repository: FakeNoteRepository(trash: [.fixture()])).state.trashCount == nil)
    }

    @Test("given notes in the trash when observing then counts them without the expired ones", arguments: [0, 1, 3])
    func countsVisibleNotes(count: Int) async {
        let visible = (0..<count).map { TrashedNote.fixture("Nota \($0)", daysAgo: $0) }
        let repository = FakeNoteRepository(
            finishesStreams: true, trash: visible + [.fixture("Vencida", daysAgo: 31)])
        let viewModel = makeViewModel(repository: repository)

        await viewModel.observeTrashCount()

        #expect(viewModel.state.trashCount == count)
    }

    @Test("given settings open when the trash changes or fails then the count follows it")
    func followsChanges() async throws {
        let repository = FakeNoteRepository(trash: [.fixture("Una", daysAgo: 1)])
        let viewModel = makeViewModel(repository: repository)
        let observing = Task { await viewModel.observeTrashCount() }
        await waitUntil { viewModel.state.trashCount == 1 }

        try await repository.moveToTrash(.fixture(title: "Dos"), at: .trashNow)
        await waitUntil { viewModel.state.trashCount == 2 }
        repository.emitTrashReadFailure(.storageUnavailable)
        await waitUntil { viewModel.state.trashCount == nil }
        try await repository.moveToTrash(.fixture(title: "Tres"), at: .trashNow)
        await waitUntil { viewModel.state.trashCount == 3 }

        observing.cancel()
        await observing.value
    }

    @Test("given a read failure when observing then the count is unknown")
    func readFailure() async {
        let viewModel = makeViewModel(
            repository: FakeNoteRepository(finishesStreams: true, trashReadFailure: .corruptedData))

        await viewModel.observeTrashCount()

        #expect(viewModel.state.trashCount == nil)
    }

    @Test("given the retention changed in the trash when observing again then counts with the new one")
    func observingAgainUsesNewRetention() async throws {
        let settings = FakeSettingsRepository(trashRetention: .days30)
        let repository = FakeNoteRepository(
            finishesStreams: true, trash: [.fixture("Hace 10", daysAgo: 10), .fixture("Hoy", daysAgo: 0)])
        let viewModel = makeViewModel(repository: repository, settings: settings)
        await viewModel.observeTrashCount()
        #expect(viewModel.state.trashCount == 2)

        try settings.setTrashRetention(.days7)
        await viewModel.observeTrashCount()

        #expect(viewModel.state.trashCount == 1)
    }

    @Test("given the count observation when cancelled then stops observing the trash")
    func cancellationEndsObservation() async {
        let repository = FakeNoteRepository()
        let viewModel = makeViewModel(repository: repository)
        let observing = Task { await viewModel.observeTrashCount() }
        await waitUntil { repository.trashSubscriberCount == 1 }

        observing.cancel()
        await observing.value

        await waitUntil { repository.trashSubscriberCount == 0 }
    }

    @Test("given settings when the trash row is tapped then emits open trash")
    func trashRowEmitsOpenTrash() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.trashRowTapped)

        #expect(await effects.next() == .openTrash)
    }

    @Test(
        "given a trash count when reading the row description then says the number, empty or nothing",
        arguments: [(8, "8 notas"), (1, "1 nota"), (0, "Vacía"), (nil, nil)] as [(Int?, String?)])
    func rowDescription(count: Int?, expected: String?) {
        #expect(SettingsStrings.trashDescription(count) == expected)
    }
}
