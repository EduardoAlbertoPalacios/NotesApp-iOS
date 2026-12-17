import Testing

@testable import Domain

struct GetNotesViewModeUseCaseTests {
    @Test(
        "given a saved view when getting it then returns that view",
        arguments: NotesViewMode.allCases
    )
    func savedViewIsReturned(mode: NotesViewMode) {
        let settings = FakeSettingsRepository(notesViewMode: mode)

        let result = GetNotesViewModeUseCase(settings: settings)()

        #expect(result == mode)
    }

    @Test("given no saved view when getting it then returns grid without writing anything")
    func missingViewFallsBackToGrid() {
        let settings = FakeSettingsRepository(notesViewMode: nil)

        let result = GetNotesViewModeUseCase(settings: settings)()

        #expect(result == .grid)
        #expect(settings.setNotesViewModeCalls.isEmpty)
        #expect(settings.notesViewMode == nil)
    }
}
