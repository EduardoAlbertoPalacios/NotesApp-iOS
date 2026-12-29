import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// En modo automático, el primer guardado borra el borrador que quedó de otra vez (spec 016, RF-45): ya
/// es más antiguo que lo guardado.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelOldDraftTests {
    private let note = Note.fixture(title: "Compras", blocks: [.text("Leche")], sequence: 3)
    /// De otra nota: no se toca nunca.
    private let otherDraft = NoteDraft(isNew: true, title: "Ajena", color: .mint)

    private var oldDraft: NoteDraft {
        NoteDraft(id: note.id, isNew: false, title: "Antiguo", blocks: note.blocks, color: note.color)
    }

    private func makeEditor() -> ManualSaveHarness {
        ManualSaveHarness(note, autosave: true, storedDrafts: [oldDraft, otherDraft])
    }

    @Test("given an old draft when autosaving twice then only the first save deletes it, and no other draft")
    func firstSaveDeletesOldDraft() async {
        let editor = makeEditor()

        await editor.setTitleAndAutosave("Primero")
        await waitUntil { !editor.drafts.calls.isEmpty }
        #expect(editor.drafts.calls == [.delete(note.id)])
        #expect(editor.drafts.stored == [otherDraft])
        await editor.setTitleAndAutosave("Segundo")
        await waitUntil { editor.repository.saveCallCount == 2 }
        await yieldMany()

        #expect(editor.repository.notes.map(\.title) == ["Segundo"])
        #expect(editor.drafts.calls == [.delete(note.id)])
    }

    @Test("given an old draft when nothing is saved then keeps it")
    func withoutSavingKeepsOldDraft() async {
        let editor = makeEditor()
        var effects = editor.viewModel.effects().makeAsyncIterator()

        editor.send(.backTapped)

        #expect(await effects.next() == .close)
        await yieldMany()
        #expect(editor.drafts.calls.isEmpty)
    }

    @Test("given an old draft when a change ends as the saved version then the skipped save keeps it")
    func skippedSaveKeepsOldDraft() async {
        let editor = makeEditor()
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Otro")
        editor.setTitle("Compras")

        editor.send(.backTapped)

        #expect(await effects.next() == .close)
        await yieldMany()
        #expect(editor.repository.saveCallCount == 0)
        #expect(editor.drafts.calls.isEmpty)
    }

    @Test("given an old draft when saving fails then keeps it until a save works")
    func failedSaveKeepsOldDraft() async {
        let editor = makeEditor()
        editor.repository.failSaves(with: .storageUnavailable)

        await editor.setTitleAndAutosave("Primero")
        await waitUntil { editor.state.saveStatus == .failed }
        await yieldMany()
        #expect(editor.drafts.calls.isEmpty)
        #expect(editor.drafts.stored == [oldDraft, otherDraft])
        editor.repository.failSaves(with: nil)
        await editor.setTitleAndAutosave("Segundo")
        await waitUntil { !editor.drafts.calls.isEmpty }

        #expect(editor.drafts.calls == [.delete(note.id)])
        #expect(editor.drafts.stored == [otherDraft])
    }

    @Test("given an old draft when the change is saved by going back then deletes it")
    func savingOnBackDeletesOldDraft() async {
        let editor = makeEditor()
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Otro")

        editor.send(.backTapped)

        #expect(await effects.next() == .close)
        await waitUntil { !editor.drafts.calls.isEmpty }
        #expect(editor.drafts.calls == [.delete(note.id)])
    }

    @Test("given a new note autosaved and then emptied when it is removed then its draft was deleted only once")
    func removingEmptiedNoteDoesNotRepeat() async throws {
        let editor = ManualSaveHarness(autosave: true, storedDrafts: [otherDraft])
        await editor.setTitleAndAutosave("Compras")
        await waitUntil { !editor.drafts.calls.isEmpty }
        let id = try #require(editor.repository.notes.first?.id)

        await editor.setTitleAndAutosave("")
        await waitUntil { editor.repository.deletedIDs == [id] }
        await yieldMany()

        #expect(editor.drafts.calls == [.delete(id)])
        #expect(editor.drafts.stored == [otherDraft])
    }
}
