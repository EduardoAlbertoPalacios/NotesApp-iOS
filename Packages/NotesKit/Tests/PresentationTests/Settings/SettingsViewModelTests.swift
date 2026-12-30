import Common
import Domain
import Testing

@testable import Presentation

/// "Ajustes" y la hoja "Color predeterminado" (spec 005, RF-2, RF-16, RF-22 a RF-24, RF-32 a RF-42, RF-58).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SettingsViewModelTests {
    private func makeViewModel(
        settings: FakeSettingsRepository = FakeSettingsRepository(),
        appVersion: String = "1.0"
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
            observeTrash: ObserveTrashUseCase(repository: FakeNoteRepository()),
            getTrashRetention: GetTrashRetentionUseCase(settings: settings),
            dateProvider: FixedDateProvider(),
            appVersion: appVersion
        )
    }

    /// Cierra `stream` pidiendo uno nuevo y comprueba que no llegó ningún efecto.
    private func expectNoEffect(in stream: AsyncStream<SettingsEffect>, of viewModel: SettingsViewModel) async {
        _ = viewModel.effects()
        var effects = stream.makeAsyncIterator()
        #expect(await effects.next() == nil)
    }

    // MARK: - Estado inicial (RF-8, RF-16, RF-56)

    @Test("given a stored default color when opening settings then shows it, the version and no sheet or alert")
    func initialStateWithStoredColor() {
        let viewModel = makeViewModel(
            settings: FakeSettingsRepository(defaultNoteColor: .lavender),
            appVersion: "2.3.1"
        )

        #expect(
            viewModel.state
                == SettingsState(
                    defaultColor: .lavender,
                    colorSheet: nil,
                    theme: .light,
                    isThemeSheetPresented: false,
                    notesViewMode: .grid,
                    isNotesViewSheetPresented: false,
                    saveError: nil,
                    appVersion: "2.3.1"
                )
        )
    }

    @Test("given no stored default color when opening settings then shows sky")
    func initialStateWithoutStoredColor() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(defaultNoteColor: nil))

        #expect(viewModel.state.defaultColor == .aqua)
    }

    // MARK: - Hoja (RF-22, RF-23, RF-33 a RF-40)

    @Test("given settings when default color row tapped then the sheet opens marking the current default")
    func rowTappedOpensSheetWithCurrentColor() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(defaultNoteColor: .mint))

        viewModel.send(.defaultColorRowTapped)

        #expect(viewModel.state.colorSheet == NoteColorSheetState(selected: .mint))
    }

    @Test("given the sheet open when options tapped then only the marked option changes and nothing is stored")
    func optionTappedOnlyMarksOption() {
        let settings = FakeSettingsRepository(defaultNoteColor: .mint)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.defaultColorRowTapped)

        viewModel.send(.colorOptionTapped(.pink))
        viewModel.send(.colorOptionTapped(.plain))

        #expect(viewModel.state.colorSheet == NoteColorSheetState(selected: .plain))
        #expect(viewModel.state.defaultColor == .mint)
        #expect(settings.setDefaultNoteColorCalls.isEmpty)
    }

    @Test("given the sheet closed when an option is tapped then the sheet stays closed")
    func optionTappedWithoutSheetDoesNothing() {
        let viewModel = makeViewModel()
        let initial = viewModel.state

        viewModel.send(.colorOptionTapped(.pink))

        #expect(viewModel.state == initial)
    }

    @Test("given another option marked when the sheet is dismissed then it closes without changing the default")
    func dismissClosesWithoutChanges() {
        let settings = FakeSettingsRepository(defaultNoteColor: .mint)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.defaultColorRowTapped)
        viewModel.send(.colorOptionTapped(.pink))

        viewModel.send(.colorSheetDismissed)

        #expect(viewModel.state.colorSheet == nil)
        #expect(viewModel.state.defaultColor == .mint)
        #expect(settings.setDefaultNoteColorCalls.isEmpty)
    }

    @Test("given the sheet dismissed with another option marked when reopened then it marks the current default")
    func reopenMarksCurrentColor() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(defaultNoteColor: .mint))
        viewModel.send(.defaultColorRowTapped)
        viewModel.send(.colorOptionTapped(.pink))
        viewModel.send(.colorSheetDismissed)

        viewModel.send(.defaultColorRowTapped)

        #expect(viewModel.state.colorSheet == NoteColorSheetState(selected: .mint))
    }

    // MARK: - Aplicar (RF-38, RF-41, RF-42, RF-58)

    @Test("given another color marked when apply tapped then stores it, shows it and closes the sheet")
    func applyOtherColorStoresIt() async {
        let settings = FakeSettingsRepository(defaultNoteColor: .aqua)
        let viewModel = makeViewModel(settings: settings)
        let stream = viewModel.effects()
        viewModel.send(.defaultColorRowTapped)
        viewModel.send(.colorOptionTapped(.lavender))

        viewModel.send(.applyColorTapped)

        #expect(viewModel.state.colorSheet == nil)
        #expect(viewModel.state.defaultColor == .lavender)
        #expect(viewModel.state.saveError == nil)
        #expect(settings.setDefaultNoteColorCalls == [.lavender])
        #expect(GetDefaultNoteColorUseCase(settings: settings)() == .lavender)
        await expectNoEffect(in: stream, of: viewModel)
    }

    @Test("given the current color marked when apply tapped then closes the sheet without storing")
    func applySameColorOnlyCloses() {
        let settings = FakeSettingsRepository(defaultNoteColor: .mint)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.defaultColorRowTapped)
        viewModel.send(.colorOptionTapped(.pink))
        viewModel.send(.colorOptionTapped(.mint))

        viewModel.send(.applyColorTapped)

        #expect(viewModel.state.colorSheet == nil)
        #expect(viewModel.state.defaultColor == .mint)
        #expect(settings.setDefaultNoteColorCalls.isEmpty)
    }

    @Test("given no stored default when sky is applied then closes the sheet without storing")
    func applyFallbackColorWithoutStoredValueOnlyCloses() {
        let settings = FakeSettingsRepository(defaultNoteColor: nil)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.defaultColorRowTapped)

        viewModel.send(.applyColorTapped)

        #expect(viewModel.state.colorSheet == nil)
        #expect(viewModel.state.defaultColor == .aqua)
        #expect(settings.setDefaultNoteColorCalls.isEmpty)
    }

    @Test("given the sheet closed when apply tapped then nothing is stored")
    func applyWithoutSheetDoesNothing() {
        let settings = FakeSettingsRepository(defaultNoteColor: .mint)
        let viewModel = makeViewModel(settings: settings)
        let initial = viewModel.state

        viewModel.send(.applyColorTapped)

        #expect(viewModel.state == initial)
        #expect(settings.setDefaultNoteColorCalls.isEmpty)
    }

    @Test("given storing fails when another color is applied then the new color stays and the alert is shown")
    func applyFailureKeepsColorAndShowsAlert() {
        let settings = FakeSettingsRepository(defaultNoteColor: .aqua, failsColorWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.defaultColorRowTapped)
        viewModel.send(.colorOptionTapped(.sand))

        viewModel.send(.applyColorTapped)

        #expect(viewModel.state.colorSheet == nil)
        #expect(viewModel.state.defaultColor == .sand)
        #expect(viewModel.state.saveError == .defaultColor)
        #expect(settings.setDefaultNoteColorCalls == [.sand])
    }

    @Test("given the save error alert when dismissed then hides it and keeps the applied color")
    func saveErrorDismissedHidesAlert() {
        let settings = FakeSettingsRepository(defaultNoteColor: .aqua, failsColorWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.defaultColorRowTapped)
        viewModel.send(.colorOptionTapped(.sand))
        viewModel.send(.applyColorTapped)

        viewModel.send(.saveErrorDismissed)

        #expect(viewModel.state.saveError == nil)
        #expect(viewModel.state.defaultColor == .sand)
    }

    @Test("given a failed save when another color is applied successfully then stores it without showing the alert")
    func laterApplySucceedsAfterFailure() {
        let settings = FakeSettingsRepository(defaultNoteColor: .aqua, failsColorWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.defaultColorRowTapped)
        viewModel.send(.colorOptionTapped(.sand))
        viewModel.send(.applyColorTapped)
        viewModel.send(.saveErrorDismissed)
        settings.failColorWrites(false)

        viewModel.send(.defaultColorRowTapped)
        viewModel.send(.colorOptionTapped(.pink))
        viewModel.send(.applyColorTapped)

        #expect(viewModel.state.defaultColor == .pink)
        #expect(viewModel.state.saveError == nil)
        #expect(settings.setDefaultNoteColorCalls == [.sand, .pink])
    }

    // MARK: - Volver y efectos (RF-2)

    @Test("given settings when back tapped then emits close")
    func backTappedEmitsClose() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }

    @Test("given first effects subscription cancelled when resubscribing then new stream receives close")
    func effectsSurviveResubscription() async {
        let viewModel = makeViewModel()
        let first = viewModel.effects()
        let consumer = Task { for await _ in first {} }
        consumer.cancel()
        await consumer.value
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }

    @Test("given a new effects subscription when back tapped then the previous stream finishes without effects")
    func resubscriptionFinishesPreviousStream() async {
        let viewModel = makeViewModel()
        var previous = viewModel.effects().makeAsyncIterator()
        var current = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await previous.next() == nil)
        #expect(await current.next() == .close)
    }
}
