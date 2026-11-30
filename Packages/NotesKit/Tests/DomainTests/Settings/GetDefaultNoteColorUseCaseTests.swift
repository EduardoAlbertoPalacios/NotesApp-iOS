import Testing

@testable import Domain

struct GetDefaultNoteColorUseCaseTests {
    @Test(
        "given a stored default color when getting it then returns that color",
        arguments: NoteColor.allCases
    )
    func storedColorIsReturned(color: NoteColor) {
        let settings = FakeSettingsRepository(defaultNoteColor: color)

        let result = GetDefaultNoteColorUseCase(settings: settings)()

        #expect(result == color)
    }

    @Test("given no stored default color when getting it then returns aqua")
    func missingColorFallsBackToAqua() {
        let settings = FakeSettingsRepository(defaultNoteColor: nil)

        let result = GetDefaultNoteColorUseCase(settings: settings)()

        #expect(result == .aqua)
        #expect(GetDefaultNoteColorUseCase.fallback == .aqua)
    }
}
