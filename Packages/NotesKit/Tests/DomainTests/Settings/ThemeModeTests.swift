import Testing

@testable import Domain

struct ThemeModeTests {
    @Test("given theme modes when listing all cases then order is light then dark")
    func allCasesOrder() {
        #expect(ThemeMode.allCases == [.light, .dark])
    }
}
