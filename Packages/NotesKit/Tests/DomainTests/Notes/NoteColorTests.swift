import Testing

@testable import Domain

struct NoteColorTests {
    @Test("given the note palette when listing all cases then follows the selector order")
    func allCasesOrder() {
        #expect(
            NoteColor.allCases == [.plain, .aqua, .pink, .yellow, .lavender, .mint, .peach, .sand])
    }

    @Test("given existing colors when reading raw values then they keep their stored names")
    func rawValuesAreStable() {
        #expect(NoteColor.allCases.map(\.rawValue) == [
            "plain", "aqua", "pink", "yellow", "lavender", "mint", "peach", "sand",
        ])
    }

    @Test("given a saved note when creating an editing draft then copies its color")
    func editingDraftCopiesColor() {
        let note = Note.fixture(color: .mint)

        let draft = NoteDraft(editing: note)

        #expect(draft.color == .mint)
    }
}
