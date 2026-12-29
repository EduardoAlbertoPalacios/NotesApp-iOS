import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Eliminar con el guardado automático desactivado (spec 016, RF-34 a RF-37, CL-14 a CL-16).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelManualSaveDeleteTests {
    private let note = Note.fixture(title: "Compras", blocks: [.text("Leche")], sequence: 3)

    private func trashed(_ note: Note) -> [TrashedNote] {
        [TrashedNote(note: note, deletedAt: ManualSaveHarness.deletedAt)]
    }

    @Test("given a saved note with changes when deleted then its saved version goes to the trash (RF-34, RF-35, RF-37)")
    func deletesSavedVersion() async {
        let editor = ManualSaveHarness(note)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Otro")
        editor.applyColor(.pink)

        editor.send(.deleteTapped)

        #expect(await effects.next() == .deleted(note))
        #expect(editor.repository.trash == trashed(note))
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.repository.saveCallCount == 0)
    }

    @Test("given a saved note emptied when deleted then its saved version goes to the trash (CL-14)")
    func deletesEmptiedNote() async {
        let editor = ManualSaveHarness(note)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("")
        editor.setText("")

        editor.send(.deleteTapped)

        #expect(await effects.next() == .deleted(note))
        #expect(editor.repository.trash == trashed(note))
    }

    @Test("given a note created and saved here when emptied and deleted then the saved version goes to the trash")
    func deletesEmptiedCreatedNote() async throws {
        let editor = ManualSaveHarness()
        editor.setTitle("Compras")
        await editor.saveAndWait()
        let saved = try #require(editor.repository.notes.first)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("")

        editor.send(.deleteTapped)

        #expect(await effects.next() == .deleted(saved))
        #expect(editor.repository.trash == trashed(saved))
        #expect(editor.repository.deletedIDs.isEmpty)
    }

    @Test("given a new note never saved when deleted then it goes to the trash as seen (RF-36, RF-37)")
    func deletesNeverSavedNote() async throws {
        let editor = ManualSaveHarness()
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Compras")
        editor.setText("Leche")
        editor.applyColor(.pink)

        editor.send(.deleteTapped)
        let effect = await effects.next()

        let copy = try #require(editor.repository.trash.first?.note)
        #expect(effect == .deleted(copy))
        #expect(editor.repository.trash == trashed(copy))
        #expect(copy.title == "Compras")
        #expect(copy.blocks == [.text("Leche")])
        #expect(copy.color == .pink)
        #expect(editor.repository.saveCallCount == 0)
    }

    @Test("given a new empty note when deleted then closes without using the trash (CL-15)")
    func deletesNewEmptyNote() async {
        let editor = ManualSaveHarness()
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.applyColor(.pink)

        editor.send(.deleteTapped)

        #expect(await effects.next() == .close)
        #expect(editor.repository.trash.isEmpty)
        #expect(editor.repository.operations.isEmpty)
    }

    @Test("given a save in progress when deleted then waits and what was just saved goes to the trash")
    func deleteDuringSave() async throws {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.beginHeldSave()

        editor.send(.deleteTapped)
        await yieldMany()
        #expect(editor.repository.trash.isEmpty)
        editor.repository.releaseSaves()
        await waitUntil { !editor.repository.trash.isEmpty }

        #expect(editor.repository.operations == [.save([note.id]), .moveToTrash(note.id)])
        #expect(editor.repository.trash.map(\.note.title) == ["Otro"])
        #expect(editor.repository.notes.isEmpty)
    }

    @Test("given a failing deletion when time passes then keeps the changes and never saves alone (CL-16)")
    func failedDeletionKeepsChanges() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.repository.failMoveToTrash(with: .storageUnavailable)
        editor.setTitle("Otro")

        editor.send(.deleteTapped)
        await waitUntil { editor.state.isDeleteErrorPresented }
        editor.send(.deleteErrorDismissed)
        await editor.letTimePass()

        #expect(editor.state.title == "Otro")
        #expect(editor.state.saveStatus == .unsaved)
        #expect(editor.state.canSave)
        #expect(editor.repository.saveCallCount == 0)
        #expect(editor.repository.notes == [note])
        #expect(await editor.received(from: effects).isEmpty)
    }
}
