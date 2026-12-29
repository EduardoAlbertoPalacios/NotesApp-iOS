import Common
import Domain
import Testing

@testable import Presentation

/// Fila y hoja "Vista de notas" de "Ajustes" (spec 012, RF-6 a RF-13, RF-41, RF-43, RF-44).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SettingsViewModelNotesViewTests {
    private func makeViewModel(settings: FakeSettingsRepository = FakeSettingsRepository()) -> SettingsViewModel {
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
            appVersion: "1.0"
        )
    }

    // MARK: - Estado inicial (RF-7, RF-41)

    @Test("given a stored list view when opening settings then shows list with the sheet closed")
    func initialStateWithStoredView() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(notesViewMode: .list))

        #expect(viewModel.state.notesViewMode == .list)
        #expect(viewModel.state.isNotesViewSheetPresented == false)
        #expect(viewModel.state.saveError == nil)
    }

    @Test("given no stored view when opening settings then shows grid")
    func initialStateWithoutStoredView() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(notesViewMode: nil))

        #expect(viewModel.state.notesViewMode == .grid)
    }

    // MARK: - Hoja (RF-8, RF-11 a RF-13)

    @Test("given settings when notes view row tapped then the notes view sheet opens")
    func notesViewRowTappedOpensSheet() {
        let viewModel = makeViewModel()

        viewModel.send(.notesViewRowTapped)

        #expect(viewModel.state.isNotesViewSheetPresented)
    }

    @Test("given the notes view sheet open when another view is chosen then stores it, shows it and closes the sheet")
    func choosingOtherViewStoresIt() async {
        let settings = FakeSettingsRepository(notesViewMode: .grid)
        let viewModel = makeViewModel(settings: settings)
        let stream = viewModel.effects()
        viewModel.send(.notesViewRowTapped)

        viewModel.send(.notesViewOptionTapped(.list))

        #expect(viewModel.state.isNotesViewSheetPresented == false)
        #expect(viewModel.state.notesViewMode == .list)
        #expect(viewModel.state.saveError == nil)
        #expect(settings.setNotesViewModeCalls == [.list])
        #expect(GetNotesViewModeUseCase(settings: settings)() == .list)
        _ = viewModel.effects()
        var effects = stream.makeAsyncIterator()
        #expect(await effects.next() == nil)
    }

    @Test("given the notes view sheet open when the current notes view is chosen then closes the sheet without storing")
    func choosingSameViewOnlyCloses() {
        let settings = FakeSettingsRepository(notesViewMode: .list)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.notesViewRowTapped)

        viewModel.send(.notesViewOptionTapped(.list))

        #expect(viewModel.state.isNotesViewSheetPresented == false)
        #expect(viewModel.state.notesViewMode == .list)
        #expect(settings.setNotesViewModeCalls.isEmpty)
    }

    @Test("given no stored view when grid is chosen then closes the sheet without storing")
    func choosingFallbackViewWithoutStoredValueOnlyCloses() {
        let settings = FakeSettingsRepository(notesViewMode: nil)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.notesViewRowTapped)

        viewModel.send(.notesViewOptionTapped(.grid))

        #expect(viewModel.state.isNotesViewSheetPresented == false)
        #expect(viewModel.state.notesViewMode == .grid)
        #expect(settings.setNotesViewModeCalls.isEmpty)
    }

    @Test("given the notes view sheet closed when a notes view option is tapped then nothing changes")
    func notesViewOptionWithoutSheetDoesNothing() {
        let settings = FakeSettingsRepository(notesViewMode: .grid)
        let viewModel = makeViewModel(settings: settings)
        let initial = viewModel.state

        viewModel.send(.notesViewOptionTapped(.list))

        #expect(viewModel.state == initial)
        #expect(settings.setNotesViewModeCalls.isEmpty)
    }

    @Test("given the notes view sheet open when dismissed then closes without changing the notes view")
    func notesViewSheetDismissedClosesWithoutChanges() {
        let settings = FakeSettingsRepository(notesViewMode: .grid)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.notesViewRowTapped)

        viewModel.send(.notesViewSheetDismissed)

        #expect(viewModel.state.isNotesViewSheetPresented == false)
        #expect(viewModel.state.notesViewMode == .grid)
        #expect(settings.setNotesViewModeCalls.isEmpty)
    }

    // MARK: - Fallo al guardar (RF-43, RF-44)

    @Test("given storing fails when another notes view is chosen then it changes, the sheet closes and the alert shows")
    func saveFailureKeepsViewAndShowsAlert() {
        let settings = FakeSettingsRepository(notesViewMode: .grid, failsNotesViewWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.notesViewRowTapped)

        viewModel.send(.notesViewOptionTapped(.list))

        #expect(viewModel.state.notesViewMode == .list)
        #expect(viewModel.state.isNotesViewSheetPresented == false)
        #expect(viewModel.state.saveError == .notesView)
        #expect(settings.setNotesViewModeCalls == [.list])
    }

    @Test("given the notes view save error alert when dismissed then hides it and keeps the chosen notes view")
    func notesViewSaveErrorDismissedHidesAlert() {
        let settings = FakeSettingsRepository(notesViewMode: .grid, failsNotesViewWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.notesViewRowTapped)
        viewModel.send(.notesViewOptionTapped(.list))

        viewModel.send(.saveErrorDismissed)

        #expect(viewModel.state.saveError == nil)
        #expect(viewModel.state.notesViewMode == .list)
    }

    @Test("given a failed notes view save when another view is chosen then stores it without the alert")
    func laterViewChoiceSucceedsAfterFailure() {
        let settings = FakeSettingsRepository(notesViewMode: .grid, failsNotesViewWrites: true)
        let viewModel = makeViewModel(settings: settings)
        viewModel.send(.notesViewRowTapped)
        viewModel.send(.notesViewOptionTapped(.list))
        viewModel.send(.saveErrorDismissed)
        settings.failNotesViewWrites(false)

        viewModel.send(.notesViewRowTapped)
        viewModel.send(.notesViewOptionTapped(.grid))

        #expect(viewModel.state.notesViewMode == .grid)
        #expect(viewModel.state.saveError == nil)
        #expect(settings.setNotesViewModeCalls == [.list, .grid])
    }

    @Test("given both saves fail when theme and notes view are chosen then each one shows its own error")
    func themeAndNotesViewFailuresAreDistinct() {
        let settings = FakeSettingsRepository(
            themeMode: .light, failsThemeWrites: true, notesViewMode: .grid, failsNotesViewWrites: true)
        let viewModel = makeViewModel(settings: settings)

        viewModel.send(.themeRowTapped)
        viewModel.send(.themeOptionTapped(.dark))
        let themeError = viewModel.state.saveError
        viewModel.send(.saveErrorDismissed)
        viewModel.send(.notesViewRowTapped)
        viewModel.send(.notesViewOptionTapped(.list))
        let notesViewError = viewModel.state.saveError

        #expect(themeError == .theme)
        #expect(notesViewError == .notesView)
        #expect(themeError != notesViewError)
    }

    @Test("given settings when another notes view is chosen then the theme and default color do not change")
    func choosingViewKeepsOtherSettings() {
        let settings = FakeSettingsRepository(defaultNoteColor: .mint, themeMode: .dark, notesViewMode: .grid)
        let viewModel = makeViewModel(settings: settings)
        var expected = viewModel.state
        expected.notesViewMode = .list

        viewModel.send(.notesViewRowTapped)
        viewModel.send(.notesViewOptionTapped(.list))

        #expect(viewModel.state == expected)
        #expect(settings.setThemeModeCalls.isEmpty)
        #expect(settings.setDefaultNoteColorCalls.isEmpty)
    }

    // MARK: - Cambios desde "Mis notas" u otra ventana (RF-7)

    @Test("given settings observing the notes view when it changes elsewhere then the row shows the new notes view")
    func observeNotesViewFollowsExternalChanges() async throws {
        let settings = FakeSettingsRepository(notesViewMode: .grid)
        let viewModel = makeViewModel(settings: settings)
        let observing = Task { await viewModel.observeNotesView() }
        await waitUntil { settings.notesViewModeSubscriberCount == 1 }

        try settings.setNotesViewMode(.list)
        await waitUntil { viewModel.state.notesViewMode == .list }

        #expect(viewModel.state.notesViewMode == .list)
        #expect(viewModel.state.isNotesViewSheetPresented == false)
        observing.cancel()
        await observing.value
    }

    @Test("given the notes view observation cancelled when observing again then still receives changes")
    func observeNotesViewAgainAfterCancellation() async throws {
        let settings = FakeSettingsRepository(notesViewMode: .grid)
        let viewModel = makeViewModel(settings: settings)
        let first = Task { await viewModel.observeNotesView() }
        await waitUntil { settings.notesViewModeSubscriberCount == 1 }
        first.cancel()
        await first.value
        await waitUntil { settings.notesViewModeSubscriberCount == 0 }
        let second = Task { await viewModel.observeNotesView() }
        await waitUntil { settings.notesViewModeSubscriberCount == 1 }

        try settings.setNotesViewMode(.list)
        await waitUntil { viewModel.state.notesViewMode == .list }

        #expect(viewModel.state.notesViewMode == .list)
        second.cancel()
        await second.value
    }

    // MARK: - Efectos

    @Test("given a view chosen and effects resubscribed when back tapped then the new stream receives close")
    func effectsSurviveResubscriptionAfterViewChange() async {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(notesViewMode: .grid))
        let first = viewModel.effects()
        let consumer = Task { for await _ in first {} }
        viewModel.send(.notesViewRowTapped)
        viewModel.send(.notesViewOptionTapped(.list))
        consumer.cancel()
        await consumer.value
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }
}
