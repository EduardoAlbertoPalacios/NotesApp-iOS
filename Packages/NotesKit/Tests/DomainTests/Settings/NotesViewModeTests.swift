import Testing

@testable import Domain

struct NotesViewModeTests {
    @Test("given notes view modes when listing all cases then order is grid then list")
    func allCasesOrder() {
        #expect(NotesViewMode.allCases == [.grid, .list])
    }

    @Test("given notes view modes when reading raw values then they are the stored ones")
    func rawValues() {
        #expect(NotesViewMode.allCases.map(\.rawValue) == ["grid", "list"])
    }
}
