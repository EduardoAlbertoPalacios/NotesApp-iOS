import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Editor abierto con los cambios recuperados (spec 016, RF-42, RF-43, RF-45, CL-19, plan D-5, D-12).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelRecoveredTests {
    /// Su fecha no es la de apertura del editor (`Date.fixture`).
    private let note = Note.fixture(
        title: "Compras", blocks: [.text("Leche")], updatedAt: .fixture.addingTimeInterval(-86_400), sequence: 3)

    /// Cambios de la nota guardada.
    private var ofSaved: RecoveredNoteDraft {
        RecoveredNoteDraft(
            draft: NoteDraft(
                id: note.id, isNew: false, title: "Otro", blocks: [.text("Pan")], color: .pink, category: .work,
                isPinned: true),
            saved: note)
    }

    /// Una nota que no está en "Mis notas".
    private let neverSaved = RecoveredNoteDraft(
        draft: NoteDraft(isNew: true, title: "Nueva", blocks: [.text("Texto")], color: .mint, category: .personal),
        saved: nil)

    // MARK: - Apertura

    @Test(
        "given recovered changes when opened then shows them unsaved in manual mode (RF-43)",
        arguments: [true, false])
    func opensUnsavedInManualMode(autosave: Bool) async {
        let editor = ManualSaveHarness(recovered: ofSaved, autosave: autosave)

        #expect(editor.state.isManualSave)
        #expect(editor.state.canSave)
        #expect(editor.state.saveStatus == .unsaved)
        #expect(editor.state.title == "Otro")
        #expect(editor.state.content == NoteContent(blocks: [.text("Pan")]))
        #expect(editor.state.color == .pink)
        #expect(editor.state.category == .work)
        #expect(editor.state.isPinned)
        #expect(editor.state.isLeaveDialogPresented == false)
        await editor.letTimePass()
        #expect(editor.repository.saveCallCount == 0)
        #expect(editor.drafts.calls.isEmpty)
    }

    @Test("given recovered changes when opened then the header has the saved date, or now if never saved")
    func headerDate() {
        #expect(ManualSaveHarness(recovered: ofSaved).state.headerDate == note.updatedAt)
        #expect(ManualSaveHarness(recovered: neverSaved).state.headerDate == .fixture)
    }

    @Test("given recovered changes when opened then there is nothing to undo or redo (CL-19)")
    func nothingToUndo() {
        let editor = ManualSaveHarness(recovered: ofSaved)
        #expect(editor.state.canUndo == false)
        #expect(editor.state.canRedo == false)

        editor.send(.undoRequested)

        #expect(editor.state.title == "Otro")
    }

    @Test("given a recovered draft ending in an image when opened then it can be written after it")
    func endsWithText() {
        let image = NoteImage.fixture()
        let editor = ManualSaveHarness(
            recovered: RecoveredNoteDraft(
                draft: NoteDraft(isNew: true, blocks: [.image(image)], color: .yellow), saved: nil))

        #expect(editor.state.content.blocks == [.image(image), .text("")])
        #expect(editor.state.canSave)
    }

    @Test(
        "given a recovered emptied note when going back then it cannot be saved and save is not offered (RF-16, RF-25)")
    func emptiedNote() async {
        let editor = ManualSaveHarness(
            recovered: RecoveredNoteDraft(
                draft: NoteDraft(id: note.id, isNew: false, blocks: [.text("")], color: note.color), saved: note))
        #expect(editor.state.canSave == false)
        #expect(editor.state.saveStatus == .unsaved)

        await editor.goBackToDialog()

        #expect(editor.state.leaveDialogOffersSave == false)
    }

    // MARK: - Guardar y volver

    @Test("given recovered changes of a saved note when saved then updates that note and deletes the draft (RF-45)")
    func savesOverSavedNote() async {
        let editor = ManualSaveHarness(recovered: ofSaved)

        await editor.saveAndWait()
        await waitUntil { editor.drafts.stored.isEmpty }

        #expect(
            editor.repository.notes == [
                Note(
                    id: note.id, title: "Otro", blocks: [.text("Pan")], color: .pink, category: .work, isPinned: true,
                    updatedAt: ManualSaveHarness.savedAt, sequence: 3)
            ])
        #expect(editor.state.canSave == false)
    }

    @Test("given a recovered note never saved when saved then creates it and deletes the draft")
    func savesNeverSavedNote() async {
        let editor = ManualSaveHarness(recovered: neverSaved)

        await editor.saveAndWait()
        await waitUntil { editor.drafts.stored.isEmpty }

        #expect(editor.repository.notes.map(\.id) == [neverSaved.draft.id])
        #expect(editor.repository.notes.map(\.title) == ["Nueva"])
    }

    @Test("given recovered changes when going back and saving then saves and closes")
    func backAndSave() async {
        let editor = ManualSaveHarness(recovered: ofSaved)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        await editor.goBackToDialog()
        #expect(editor.state.leaveDialogOffersSave)

        editor.send(.leaveSaveTapped)

        #expect(await effects.next() == .announce(.saved))
        #expect(await effects.next() == .close)
        #expect(editor.repository.notes.map(\.title) == ["Otro"])
        await waitUntil { editor.drafts.stored.isEmpty }
    }

    @Test("given recovered changes when going back and discarding then the saved note stays and the draft is deleted")
    func backAndDiscard() async {
        let editor = ManualSaveHarness(recovered: ofSaved)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        await editor.goBackToDialog()

        editor.send(.leaveDiscardTapped)

        #expect(await effects.next() == .close)
        #expect(editor.repository.notes == [note])
        await waitUntil { editor.drafts.stored.isEmpty }
    }

    @Test("given recovered changes set back to the saved version when going back then closes and deletes the draft")
    func backWithoutChanges() async {
        let title = NoteDraft(
            id: note.id, isNew: false, title: "Otro", blocks: note.blocks, color: note.color)
        let editor = ManualSaveHarness(recovered: RecoveredNoteDraft(draft: title, saved: note))
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Compras")

        editor.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(editor.state.isLeaveDialogPresented == false)
        await waitUntil { editor.drafts.stored.isEmpty }
    }

    // MARK: - Eliminar

    @Test("given recovered changes of a saved note when deleted then its saved version goes to the trash")
    func deletesSavedVersion() async {
        let editor = ManualSaveHarness(recovered: ofSaved)
        var effects = editor.viewModel.effects().makeAsyncIterator()

        editor.send(.deleteTapped)

        #expect(await effects.next() == .deleted(note))
        #expect(editor.repository.trash == [TrashedNote(note: note, deletedAt: ManualSaveHarness.deletedAt)])
        await waitUntil { editor.drafts.stored.isEmpty }
    }

    @Test("given a recovered note never saved when deleted then it goes to the trash as seen")
    func deletesNeverSavedAsSeen() async throws {
        let editor = ManualSaveHarness(recovered: neverSaved)
        editor.setTitle("Cambiada")

        editor.send(.deleteTapped)
        await waitUntil { !editor.repository.trash.isEmpty }

        let trashed = try #require(editor.repository.trash.first?.note)
        #expect(trashed.id == neverSaved.draft.id)
        #expect(trashed.title == "Cambiada")
        #expect(trashed.blocks == [.text("Texto")])
        #expect(trashed.color == .mint)
        #expect(trashed.category == .personal)
        await waitUntil { editor.drafts.stored.isEmpty }
    }
}
