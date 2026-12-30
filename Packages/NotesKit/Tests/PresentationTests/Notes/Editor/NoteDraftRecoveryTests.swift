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

        #expect(recovery.isFinished == false)

        let first = await recovery.recoverOnce()
        #expect(recovery.isFinished)
        let second = await recovery.recoverOnce()

        #expect(first == RecoveredNoteDraft(draft: draft, saved: note))
        #expect(second == nil)
        #expect(drafts.stored == [draft])
        #expect(drafts.calls == [.read])
    }

    @Test("given a recovery in progress when called again then both get the same draft, read once, and later calls nil")
    func concurrentCalls() async {
        let drafts = FakeNoteDraftRepository([draft])
        let recovery = makeRecovery(drafts, FakeNoteRepository(notes: [note]))
        drafts.holdReads()
        let first = Task { await recovery.recoverOnce() }
        await waitUntil { drafts.heldReadCount == 1 }

        let second = Task { await recovery.recoverOnce() }
        await yieldMany()
        #expect(recovery.isFinished == false)
        drafts.releaseReads()
        let results = await [first.value, second.value]

        let expected = RecoveredNoteDraft(draft: draft, saved: note)
        #expect(results == [expected, expected])
        #expect(recovery.isFinished)
        #expect(await recovery.recoverOnce() == nil)
        #expect(drafts.calls == [.read])
    }

    @Test("given nothing to recover when recovering then returns nil and is finished")
    func nothingToRecover() async {
        let recovery = makeRecovery(FakeNoteDraftRepository(), FakeNoteRepository(notes: [note]))

        #expect(await recovery.recoverOnce() == nil)
        #expect(recovery.isFinished)
    }

    @Test("given a read failure when recovering then returns nil and keeps the draft", arguments: [true, false])
    func failureReturnsNil(draftsFail: Bool) async {
        let drafts = FakeNoteDraftRepository([draft], readFailure: draftsFail ? .storageUnavailable : nil)
        let notes = FakeNoteRepository(notes: [note], readFailure: draftsFail ? nil : .storageUnavailable)

        let recovery = makeRecovery(drafts, notes)

        let recovered = await recovery.recoverOnce()

        #expect(recovered == nil)
        #expect(recovery.isFinished)
        #expect(drafts.stored == [draft])
    }
}
