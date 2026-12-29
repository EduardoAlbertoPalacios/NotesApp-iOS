import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Volver con el guardado automático desactivado (spec 016, RF-23 a RF-33, RF-40).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelManualSaveLeaveTests {
    private let note = Note.fixture(title: "Compras", blocks: [.text("Leche")])

    // MARK: - Sin diálogo (RF-32, RF-33)

    @Test("given no changes when back tapped twice then closes once without dialog or save (RF-32)")
    func backWithoutChangesCloses() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()

        editor.send(.backTapped)
        editor.send(.backTapped)
        await yieldMany()

        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.repository.saveCallCount == 0)
        #expect(await editor.received(from: effects) == [.close])
    }

    @Test(
        "given a new empty note when back tapped then closes without dialog or save (RF-33, CL-4)",
        arguments: [nil, EditorChange.color, .category, .pin])
    func backFromNewEmptyNoteCloses(change: EditorChange?) async {
        let editor = ManualSaveHarness()
        let effects = editor.viewModel.effects()
        if let change { await editor.apply(change) }

        editor.send(.backTapped)
        await yieldMany()

        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.repository.operations.isEmpty)
        #expect(await editor.received(from: effects) == [.close])
    }

    // MARK: - Con diálogo (RF-23 a RF-25)

    @Test("given changes when back tapped twice then asks once, offering to save, without closing (RF-23, RF-24)")
    func backWithChangesAsks() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")

        editor.send(.backTapped)
        await editor.goBackToDialog()
        await yieldMany()

        #expect(editor.state.leaveDialogOffersSave)
        #expect(editor.state.isDiscardDialogPresented == false)
        #expect(editor.repository.saveCallCount == 0)
        #expect(await editor.received(from: effects).isEmpty)
    }

    @Test("given a new note with only an image when back tapped then asks, offering to save (CL-5)")
    func backWithOnlyImageAsks() async {
        let editor = ManualSaveHarness()
        await editor.addImage()

        await editor.goBackToDialog()

        #expect(editor.state.leaveDialogOffersSave)
    }

    @Test("given a saved note emptied when leaving then save is not offered and discarding keeps it (RF-25, CL-6)")
    func backWithEmptiedNote() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("")
        editor.setText("")

        await editor.goBackToDialog()
        #expect(editor.state.leaveDialogOffersSave == false)
        editor.send(.leaveDiscardTapped)

        #expect(editor.repository.notes == [note])
        #expect(await editor.received(from: effects) == [.close])
    }

    @Test("given a note created and saved here when emptied and discarded then it keeps its saved version (CL-7)")
    func backWithEmptiedCreatedNote() async throws {
        let editor = ManualSaveHarness()
        editor.setTitle("Compras")
        await editor.saveAndWait()
        let saved = try #require(editor.repository.notes.first)
        editor.setTitle("")

        await editor.goBackToDialog()
        #expect(editor.state.leaveDialogOffersSave == false)
        editor.send(.leaveDiscardTapped)
        await yieldMany()

        #expect(editor.repository.notes == [saved])
        #expect(editor.repository.deletedIDs.isEmpty)
    }

    // MARK: - "Guardar" (RF-26, RF-27, RF-40)

    @Test("given the dialog when save tapped then saves, announces it and closes (RF-26, RF-27)")
    func leaveSaveSavesAndCloses() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        await editor.goBackToDialog()

        editor.send(.leaveSaveTapped)
        #expect(editor.state.isLeaveDialogPresented == false)
        await waitUntil { editor.state.saveStatus == .saved }
        await yieldMany()

        #expect(editor.repository.saveCallCount == 1)
        #expect(editor.repository.notes.map(\.title) == ["Otro"])
        #expect(await editor.received(from: effects) == [.announce(.saved), .close])
    }

    @Test("given the dialog when its save fails then stays in the editor with no other alert and can retry (RF-40)")
    func leaveSaveFailureStays() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.repository.failSaves(with: .storageUnavailable)
        editor.setTitle("Otro")
        await editor.goBackToDialog()

        editor.send(.leaveSaveTapped)
        await waitUntil { editor.state.saveStatus == .failed }
        await yieldMany()

        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.state.isDiscardDialogPresented == false)
        #expect(editor.state.canSave)
        #expect(editor.state.title == "Otro")
        #expect(await editor.received(from: effects) == [.announce(.saveFailed)])
        await editor.goBackToDialog()
        #expect(editor.state.leaveDialogOffersSave)
    }

    @Test("given the dialog save in progress when typing then stays in the editor with the new change")
    func typingDuringLeaveSaveStays() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Primero")
        await editor.goBackToDialog()
        editor.repository.holdSaves()
        editor.send(.leaveSaveTapped)
        await waitUntil { editor.repository.heldSaveCount == 1 }

        editor.setTitle("Segundo")
        editor.repository.releaseSaves()
        await waitUntil { editor.state.canSave }
        await yieldMany()

        #expect(editor.repository.notes.map(\.title) == ["Primero"])
        #expect(editor.state.saveStatus == .unsaved)
        #expect(await editor.received(from: effects).contains(.close) == false)
    }

    // MARK: - "Descartar" y "Cancelar" (RF-28 a RF-31)

    @Test("given the dialog when discard tapped then closes without saving (RF-28, RF-29)")
    func discardClosesWithoutSaving() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        await editor.goBackToDialog()

        editor.send(.leaveDiscardTapped)
        await editor.letTimePass()

        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.repository.saveCallCount == 0)
        #expect(editor.repository.notes == [note])
        #expect(await editor.received(from: effects) == [.close])
    }

    @Test("given a new note never saved when discarded then it is neither stored nor in the trash (RF-30)")
    func discardNewNote() async {
        let editor = ManualSaveHarness()
        editor.setTitle("Compras")
        await editor.goBackToDialog()

        editor.send(.leaveDiscardTapped)
        await editor.letTimePass()

        #expect(editor.repository.notes.isEmpty)
        #expect(editor.repository.trash.isEmpty)
        #expect(editor.repository.operations.isEmpty)
    }

    @Test("given an image removed when discarded then the saved note and its file keep it (RF-29, CL-10)")
    func discardKeepsRemovedImage() async {
        let image = NoteImage.fixture()
        let note = Note.fixture(blocks: [.text("Antes"), .image(image)])
        let editor = ManualSaveHarness(note, storedImages: [image.id: .imageFixture])
        editor.send(.deleteImageTapped(image.id))
        #expect(NoteImages.images(in: editor.state.content).isEmpty)
        await editor.goBackToDialog()

        editor.send(.leaveDiscardTapped)
        await yieldMany()

        #expect(editor.repository.notes == [note])
        #expect(editor.images.currentIDs == [image.id])
        #expect(editor.images.deletedBatches.isEmpty)
    }

    @Test("given an image added when discarded then the saved note does not have it (CL-9)")
    func discardDropsAddedImage() async {
        let editor = ManualSaveHarness(note)
        await editor.addImage()
        await editor.goBackToDialog()

        editor.send(.leaveDiscardTapped)
        await yieldMany()

        #expect(editor.repository.notes == [note])
    }

    @Test("given the dialog when cancelled then stays with the changes and back asks again (RF-31)")
    func cancelStaysAndCanRetry() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        await editor.goBackToDialog()

        editor.send(.leaveCancelled)
        await yieldMany()

        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.state.title == "Otro")
        #expect(editor.state.saveStatus == .unsaved)
        #expect(editor.state.canSave)
        #expect(editor.repository.saveCallCount == 0)
        await editor.goBackToDialog()
        #expect(await editor.received(from: effects).isEmpty)
    }

    // MARK: - Volver durante un guardado

    @Test("given a save in progress when back tapped then waits and closes without asking")
    func backDuringSuccessfulSave() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        await editor.beginHeldSave()

        editor.send(.backTapped)
        await yieldMany()
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.repository.heldSaveCount == 1)
        editor.repository.releaseSaves()
        await waitUntil { editor.state.saveStatus == .saved }
        await yieldMany()

        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.repository.saveCallCount == 1)
        #expect(await editor.received(from: effects) == [.announce(.saved), .close])
    }

    @Test("given a save in progress when back tapped and the save fails then asks what to do")
    func backDuringFailedSave() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        await editor.beginHeldSave()

        editor.send(.backTapped)
        editor.repository.failSaves(with: .storageUnavailable)
        editor.repository.releaseSaves()
        await waitUntil { editor.state.isLeaveDialogPresented }

        #expect(editor.state.leaveDialogOffersSave)
        #expect(editor.state.saveStatus == .failed)
        #expect(await editor.received(from: effects) == [.announce(.saveFailed)])
    }
}
