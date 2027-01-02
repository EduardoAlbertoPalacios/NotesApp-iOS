import Domain
import Testing

@testable import Presentation

/// Fila "Ayuda y comentarios" en "Ajustes" (spec 017, RF-1, RF-2).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SettingsViewModelHelpTests {
    private func makeViewModel() -> SettingsViewModel {
        let settings = FakeSettingsRepository()
        return SettingsViewModel(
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
            observeTrash: ObserveTrashUseCase(repository: FakeNoteRepository()),
            getTrashRetention: GetTrashRetentionUseCase(settings: settings),
            dateProvider: FixedDateProvider(),
            clock: ManualClock(),
            appVersion: "1.0"
        )
    }

    @Test("given settings when the help row is tapped then emits open help, also after subscribing again (RF-2)")
    func helpRowEmitsOpenHelp() async {
        let viewModel = makeViewModel()
        _ = viewModel.effects()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.helpRowTapped)

        #expect(await effects.next() == .openHelp)
    }
}
