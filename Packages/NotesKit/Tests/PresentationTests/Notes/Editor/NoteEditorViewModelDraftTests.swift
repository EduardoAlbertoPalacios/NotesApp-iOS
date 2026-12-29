import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Cuándo conserva y cuándo borra el editor los cambios sin guardar (spec 016, RF-42, RF-45, plan D-10, D-11).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelDraftTests {
    /// Formas de cerrar el editor con cambios sin guardar.
    enum Closing: CaseIterable, Sendable {
        case discard, saveInDialog, delete
    }

    private let note = Note.fixture(title: "Compras", blocks: [.text("Leche")], sequence: 3)

    private func draft(title: String) -> NoteDraft {
        NoteDraft(id: note.id, isNew: false, title: title, blocks: [.text("Leche")], color: .yellow)
    }

    /// Deja pasar lo que pudiera estar pendiente y comprueba que no llegó nada al repositorio.
    private func expectNoCalls(_ editor: ManualSaveHarness, sourceLocation: SourceLocation = #_sourceLocation) async {
        await yieldMany()
        #expect(editor.drafts.calls.isEmpty, sourceLocation: sourceLocation)
    }

    // MARK: - Escribir

    @Test("given every kind of change when the app is deactivated then keeps the complete draft (RF-42, CL-20)")
    func keepsCompleteDraft() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        editor.setText("Pan")
        editor.applyColor(.pink)
        editor.send(.categoryTapped(.work))
        editor.send(.pinTapped)
        await editor.addImage()

        await editor.deactivateAndKeepDraft()

        let expected = NoteDraft(
            id: note.id, isNew: false, title: "Otro",
            blocks: [.text("Pan"), .image(editor.addedImage), .text("")],
            color: .pink, category: .work, isPinned: true)
        #expect(editor.drafts.calls == [.save(expected)])
        #expect(editor.repository.saveCallCount == 0)
    }

    @Test(
        "given a single change of any kind when the app is deactivated then keeps it",
        arguments: EditorChange.allCases)
    func keepsAnyChange(change: EditorChange) async {
        let editor = ManualSaveHarness(note)
        await editor.apply(change)

        await editor.deactivateAndKeepDraft()

        #expect(editor.drafts.stored.map(\.id) == [note.id])
        #expect(editor.drafts.stored.first?.hasChanges(from: note) == true)
    }

    @Test("given a new note with text when the app is deactivated then keeps it as new")
    func keepsNewNote() async throws {
        let editor = ManualSaveHarness()
        editor.setTitle("Compras")

        await editor.deactivateAndKeepDraft()

        let stored = try #require(editor.drafts.stored.first)
        #expect(stored.isNew)
        #expect(stored.title == "Compras")
    }

    @Test("given the leave dialog open when the app is deactivated then keeps the draft and the dialog (CL-17, CL-18)")
    func keepsDraftWithDialogOpen() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.goBackToDialog()

        await editor.deactivateAndKeepDraft()

        #expect(editor.drafts.calls == [.save(draft(title: "Otro"))])
        #expect(editor.state.isLeaveDialogPresented)
    }

    @Test("given a saved note emptied when the app is deactivated then keeps the empty draft")
    func keepsEmptiedNote() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("")
        editor.setText("")

        await editor.deactivateAndKeepDraft()

        #expect(editor.drafts.stored.map(\.id) == [note.id])
        #expect(editor.drafts.stored.first?.isEmptyWhenCleaned == true)
    }

    @Test("given a kept draft when changed and deactivated again then it is updated")
    func updatesDraft() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Primero")
        await editor.deactivateAndKeepDraft()
        editor.setTitle("Segundo")

        await editor.deactivateAndKeepDraft()

        #expect(editor.drafts.calls == [.save(draft(title: "Primero")), .save(draft(title: "Segundo"))])
    }

    @Test("given the draft cannot be written when deactivated then the editor does not change and it retries later")
    func failedWriteIsSilent() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.drafts.failSaves(with: .storageUnavailable)
        editor.setTitle("Otro")
        let before = editor.state

        await editor.deactivateAndKeepDraft()
        await yieldMany()
        #expect(editor.state == before)
        editor.drafts.failSaves(with: nil)
        await editor.deactivateAndKeepDraft()

        #expect(editor.drafts.stored == [draft(title: "Otro")])
        #expect(await editor.received(from: effects).isEmpty)
    }

    // MARK: - No escribir

    @Test("given no changes when the app is deactivated then neither writes nor deletes", arguments: [true, false])
    func withoutChanges(isNew: Bool) async {
        let editor = ManualSaveHarness(isNew ? nil : note)

        editor.send(.appDeactivated)

        await expectNoCalls(editor)
    }

    @Test("given changes undone before any draft when deactivated then neither writes nor deletes")
    func undoneChangesWithoutDraft() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        editor.setTitle("Compras")

        editor.send(.appDeactivated)

        await expectNoCalls(editor)
    }

    @Test("given autosave on when changed and deactivated then never writes a draft", arguments: EditorChange.allCases)
    func automaticModeNeverWrites(change: EditorChange) async {
        let editor = ManualSaveHarness(note, autosave: true)
        await editor.apply(change)

        editor.send(.appDeactivated)

        await expectNoCalls(editor)
    }

    @Test("given autosave on and a failed save when deactivated then does not write a draft")
    func automaticModeWithFailedSave() async {
        let editor = ManualSaveHarness(note, autosave: true)
        editor.repository.failSaves(with: .storageUnavailable)
        editor.setTitle("Otro")
        editor.send(.backTapped)
        await waitUntil { editor.state.isDiscardDialogPresented }

        editor.send(.appDeactivated)

        await expectNoCalls(editor)
    }

    @Test(
        "given the editor closed when the app is deactivated then does not write (RF-45)",
        arguments: Closing.allCases)
    func closedEditorDoesNotWrite(closing: Closing) async {
        let editor = ManualSaveHarness(note)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Otro")
        switch closing {
        case .discard:
            await editor.goBackToDialog()
            editor.send(.leaveDiscardTapped)
            #expect(await effects.next() == .close)
        case .saveInDialog:
            await editor.goBackToDialog()
            editor.send(.leaveSaveTapped)
            #expect(await effects.next() == .announce(.saved))
            #expect(await effects.next() == .close)
        case .delete:
            editor.send(.deleteTapped)
            #expect(await effects.next() == .deleted(note))
        }

        // Un cambio que llega mientras la pantalla se cierra.
        editor.setTitle("Tarde")
        editor.send(.appDeactivated)
        await yieldMany()

        #expect(editor.drafts.calls == [.delete(note.id)])
    }

    @Test("given the editor closed without changes when deactivated then does not write")
    func closedWithoutChangesDoesNotWrite() async {
        let editor = ManualSaveHarness(note)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.send(.backTapped)
        #expect(await effects.next() == .close)

        editor.setTitle("Tarde")
        editor.send(.appDeactivated)

        await expectNoCalls(editor)
    }

    // MARK: - Borrar (RF-45)

    @Test("given a kept draft and its changes undone when deactivated then deletes it")
    func undoneChangesDeleteDraft() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.deactivateAndKeepDraft()
        editor.send(.undoRequested)
        #expect(editor.state.title == "Compras")

        await editor.deactivateAndKeepDraft()

        #expect(editor.drafts.calls == [.save(draft(title: "Otro")), .delete(note.id)])
    }

    @Test("given a kept draft and its changes undone when going back then deletes it and closes")
    func backWithUndoneChangesDeletesDraft() async {
        let editor = ManualSaveHarness(note)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Otro")
        await editor.deactivateAndKeepDraft()
        editor.setTitle("Compras")

        editor.send(.backTapped)

        #expect(await effects.next() == .close)
        await waitUntil { editor.drafts.stored.isEmpty }
    }

    @Test("given a kept draft when the note is saved with the button then deletes it")
    func savingDeletesDraft() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.deactivateAndKeepDraft()

        await editor.saveAndWait()
        await waitUntil { editor.drafts.calls.count == 2 }

        #expect(editor.drafts.calls.last == .delete(note.id))
        #expect(editor.drafts.stored.isEmpty)
    }

    @Test(
        "given a kept draft when saved in the dialog, discarded or deleted then deletes it",
        arguments: Closing.allCases)
    func closingDeletesDraft(closing: Closing) async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.deactivateAndKeepDraft()

        switch closing {
        case .discard:
            await editor.goBackToDialog()
            editor.send(.leaveDiscardTapped)
        case .saveInDialog:
            await editor.goBackToDialog()
            editor.send(.leaveSaveTapped)
        case .delete:
            editor.send(.deleteTapped)
        }
        await waitUntil { editor.drafts.calls.count == 2 }

        #expect(editor.drafts.calls.last == .delete(note.id))
        #expect(editor.drafts.stored.isEmpty)
    }

    @Test("given a kept draft when saving the note fails then the draft stays", arguments: [true, false])
    func failedSaveKeepsDraft(fromDialog: Bool) async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.deactivateAndKeepDraft()
        editor.repository.failSaves(with: .storageUnavailable)

        if fromDialog {
            await editor.goBackToDialog()
            editor.send(.leaveSaveTapped)
        } else {
            editor.send(.saveTapped)
        }
        await waitUntil { editor.state.saveStatus == .failed }
        await yieldMany()

        #expect(editor.drafts.calls == [.save(draft(title: "Otro"))])
        #expect(editor.drafts.stored == [draft(title: "Otro")])
    }

    @Test("given a kept draft when deleting the note fails then the draft stays and can be updated")
    func failedDeletionKeepsDraft() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.deactivateAndKeepDraft()
        editor.repository.failMoveToTrash(with: .storageUnavailable)

        editor.send(.deleteTapped)
        await waitUntil { editor.state.isDeleteErrorPresented }
        await yieldMany()
        #expect(editor.drafts.stored == [draft(title: "Otro")])
        editor.setTitle("Segundo")
        await editor.deactivateAndKeepDraft()

        #expect(editor.drafts.calls == [.save(draft(title: "Otro")), .save(draft(title: "Segundo"))])
    }

    // MARK: - Orden

    @Test("given a draft being written when discarded then it is deleted after the write ends")
    func deletionWaitsForWrite() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        editor.drafts.holdSaves()
        editor.send(.appDeactivated)
        await waitUntil { editor.drafts.heldSaveCount == 1 }
        await editor.goBackToDialog()

        editor.send(.leaveDiscardTapped)
        await yieldMany()
        #expect(editor.drafts.calls == [.save(draft(title: "Otro"))])
        editor.drafts.releaseSaves()
        await waitUntil { editor.drafts.calls.count == 2 }

        #expect(editor.drafts.calls.last == .delete(note.id))
        #expect(editor.drafts.stored.isEmpty)
    }

    @Test("given a kept draft when typing during a save then the draft is updated and not deleted")
    func typingDuringSaveUpdatesDraft() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Primero")
        await editor.deactivateAndKeepDraft()
        await editor.beginHeldSave()

        editor.setTitle("Segundo")
        editor.repository.releaseSaves()
        await waitUntil { editor.drafts.calls.count == 2 }
        await yieldMany()

        #expect(editor.repository.notes.map(\.title) == ["Primero"])
        #expect(editor.drafts.calls == [.save(draft(title: "Primero")), .save(draft(title: "Segundo"))])
        #expect(editor.drafts.stored == [draft(title: "Segundo")])
    }

    @Test("given the app deactivated during a save when it ends then the draft is deleted")
    func deactivatedDuringSave() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.beginHeldSave()
        await editor.deactivateAndKeepDraft()
        #expect(editor.drafts.stored == [draft(title: "Otro")])

        editor.repository.releaseSaves()
        await waitUntil { editor.drafts.calls.count == 2 }

        #expect(editor.drafts.calls.last == .delete(note.id))
    }
}
