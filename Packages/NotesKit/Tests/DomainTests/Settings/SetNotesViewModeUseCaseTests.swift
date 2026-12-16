import Common
import Testing

@testable import Domain

struct SetNotesViewModeUseCaseTests {
    @Test(
        "given a view when setting it then the repository stores it",
        arguments: NotesViewMode.allCases
    )
    func storesView(mode: NotesViewMode) throws {
        let settings = FakeSettingsRepository()

        try SetNotesViewModeUseCase(settings: settings)(mode)

        #expect(settings.setNotesViewModeCalls == [mode])
        #expect(settings.notesViewMode == mode)
    }

    @Test("given a view set when getting it afterwards then returns the new view")
    func getReflectsSet() throws {
        let settings = FakeSettingsRepository(notesViewMode: .grid)

        try SetNotesViewModeUseCase(settings: settings)(.list)

        #expect(GetNotesViewModeUseCase(settings: settings)() == .list)
    }

    @Test("given the write fails when setting the view then throws the same AppError")
    func writeFailurePropagates() {
        let settings = FakeSettingsRepository(failsNotesViewWrites: true)

        #expect(throws: AppError.storageUnavailable) {
            try SetNotesViewModeUseCase(settings: settings)(.list)
        }
    }

    @Test("given the write fails when setting the view then the view stays in effect for the session")
    func writeFailureKeepsViewInSession() {
        let settings = FakeSettingsRepository(notesViewMode: .grid, failsNotesViewWrites: true)

        #expect(throws: AppError.storageUnavailable) {
            try SetNotesViewModeUseCase(settings: settings)(.list)
        }

        #expect(GetNotesViewModeUseCase(settings: settings)() == .list)
    }
}
