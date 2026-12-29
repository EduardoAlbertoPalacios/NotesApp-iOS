import Domain
import Testing

@testable import Presentation

/// Recuperación al abrir la app, una vez por proceso (spec 016, RF-42, CL-21, plan D-13).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteDraftRecoveryTests {
    private let note = Note.fixture(title: "Compras")
    private var draft: NoteDraft {
        NoteDraft(id: note.id, isNew: false, title: "Otro", blocks: note.blocks, color: note.color)
    }

    private func makeRecovery(_ drafts: FakeNoteDraftRepository, _ notes: FakeNoteRepository) -> NoteDraftRecovery {
        NoteDraftRecovery(recoverNoteDraft: RecoverNoteDraftUseCase(drafts: drafts, notes: notes))
    }

    @Test("given a draft still stored when recovering twice then only the first call returns it")
    func recoversOnce() async {
        let drafts = FakeNoteDraftRepository([draft])
        let recovery = makeRecovery(drafts, FakeNoteRepository(notes: [note]))

        let first = await recovery.recoverOnce()
        let second = await recovery.recoverOnce()

        #expect(first == RecoveredNoteDraft(draft: draft, saved: note))
        #expect(second == nil)
        #expect(drafts.stored == [draft])
        #expect(drafts.calls == [.read])
    }

    @Test("given two windows opening at once when recovering then only one gets the draft")
    func concurrentCalls() async {
        let recovery = makeRecovery(FakeNoteDraftRepository([draft]), FakeNoteRepository(notes: [note]))

        async let first = recovery.recoverOnce()
        async let second = recovery.recoverOnce()
        let results = await [first, second]

        #expect(results.compactMap { $0 } == [RecoveredNoteDraft(draft: draft, saved: note)])
    }

    @Test("given a read failure when recovering then returns nil and keeps the draft", arguments: [true, false])
    func failureReturnsNil(draftsFail: Bool) async {
        let drafts = FakeNoteDraftRepository([draft], readFailure: draftsFail ? .storageUnavailable : nil)
        let notes = FakeNoteRepository(notes: [note], readFailure: draftsFail ? nil : .storageUnavailable)

        let recovered = await makeRecovery(drafts, notes).recoverOnce()

        #expect(recovered == nil)
        #expect(drafts.stored == [draft])
    }
}
