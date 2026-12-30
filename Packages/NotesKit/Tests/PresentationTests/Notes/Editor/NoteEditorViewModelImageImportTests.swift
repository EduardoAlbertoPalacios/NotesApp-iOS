import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Salir del editor, o de la app, mientras se añade una imagen (spec 016, RF-23, RF-42).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelImageImportTests {
    private let note = Note.fixture(title: "Compras", blocks: [.text("Leche")], sequence: 3)

    private func images(in editor: ManualSaveHarness) -> [NoteImage] {
        NoteImages.images(in: editor.state.content)
    }

    // MARK: - Volver en modo manual (RF-23)

    @Test("given an image being added when back tapped then waits, inserts it and asks, and it can be saved")
    func backWaitsForImage() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        await editor.beginHeldImport()

        editor.send(.backTapped)
        await yieldMany()
        #expect(editor.state.isLeaveDialogPresented == false)
        editor.images.releaseImports()
        await waitUntil { editor.state.isLeaveDialogPresented }

        #expect(images(in: editor) == [editor.addedImage])
        #expect(editor.state.leaveDialogOffersSave)
        #expect(await editor.received(from: effects).isEmpty)
        editor.send(.leaveSaveTapped)
        await waitUntil { editor.repository.saveCallCount == 1 }
        #expect(editor.repository.notes.map(\.imageIDs) == [[editor.addedImage.id]])
    }

    @Test("given two images being added when back tapped and the last one ends first then waits for both")
    func backWaitsForEveryImage() async {
        let editor = ManualSaveHarness(note)
        let second = NoteImage.fixture()
        await editor.beginHeldImport()
        await editor.beginHeldImport()
        editor.send(.backTapped)

        editor.images.setImportResult(second)
        editor.images.releaseLastImport()
        await waitUntil { images(in: editor) == [second] }
        await yieldMany()
        #expect(editor.state.isLeaveDialogPresented == false)
        editor.images.setImportResult(editor.addedImage)
        editor.images.releaseImports()
        await waitUntil { editor.state.isLeaveDialogPresented }

        #expect(Set(images(in: editor)) == [editor.addedImage, second])
    }

    @Test(
        "given an image being added when back tapped and it fails then stays with the alert and back works again",
        arguments: [true, false])
    func failedImageStaysInEditor(hasOtherChanges: Bool) async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        if hasOtherChanges { editor.setTitle("Otro") }
        await editor.beginHeldImport()

        editor.send(.backTapped)
        editor.images.failImports(with: .notEnoughSpace)
        editor.images.releaseImports()
        await waitUntil { editor.state.imageAlert != nil }
        await yieldMany()
        #expect(editor.state.imageAlert == .notEnoughSpace)
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(await editor.received(from: effects).isEmpty)
        editor.send(.imageAlertDismissed)

        if hasOtherChanges {
            await editor.goBackToDialog()
        } else {
            var nextEffects = editor.viewModel.effects().makeAsyncIterator()
            editor.send(.backTapped)
            #expect(await nextEffects.next() == .close)
        }
    }

    @Test("given an image being added when the editor closes then it is neither inserted nor kept (RF-45)")
    func imageAfterClosingIsIgnored() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.goBackToDialog()
        await editor.beginHeldImport()
        editor.send(.leaveDiscardTapped)
        editor.send(.appDeactivated)

        editor.images.releaseImports()
        await waitUntil { editor.images.importedData.count == 1 }
        await yieldMany()

        #expect(images(in: editor).isEmpty)
        #expect(editor.drafts.calls == [.delete(note.id)])
    }

    // MARK: - Volver en modo automático

    @Test("given autosave on and an image being added when back tapped then closes without waiting or asking")
    func automaticBackDoesNotWait() async {
        let editor = ManualSaveHarness(note, autosave: true)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        await editor.beginHeldImport()

        editor.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(editor.images.heldImportCount == 1)
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.repository.saveCallCount == 0)
        editor.images.releaseImports()
    }

    @Test("given autosave on when an image ends while going back is saving then it is not inserted")
    func automaticImageWhileLeavingIsIgnored() async {
        let editor = ManualSaveHarness(note, autosave: true)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Otro")
        await editor.beginHeldImport()
        editor.repository.holdSaves()
        editor.send(.backTapped)
        await waitUntil { editor.repository.heldSaveCount == 1 }

        editor.images.releaseImports()
        await waitUntil { editor.images.importedData.count == 1 }
        await yieldMany()
        editor.repository.releaseSaves()

        #expect(await effects.next() == .close)
        #expect(images(in: editor).isEmpty)
        #expect(editor.repository.notes.map(\.title) == ["Otro"])
        #expect(editor.repository.notes.map(\.blocks) == [note.blocks])
    }

    // MARK: - App inactiva (RF-42)

    @Test("given an image being added when it ends with the app inactive then the draft is updated with it")
    func imageAddedWhileInactiveIsKept() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.beginHeldImport()
        await editor.deactivateAndKeepDraft()
        #expect(editor.drafts.stored.map(\.imageIDs) == [[]])

        editor.images.releaseImports()
        await waitUntil { editor.drafts.calls.count == 2 }

        #expect(editor.drafts.stored.map(\.title) == ["Otro"])
        #expect(editor.drafts.stored.map(\.imageIDs) == [[editor.addedImage.id]])
    }

    @Test("given an image as the only change when it ends with the app inactive then the draft is created")
    func onlyImageAddedWhileInactiveIsKept() async {
        let editor = ManualSaveHarness(note)
        await editor.beginHeldImport()
        editor.send(.appDeactivated)
        await yieldMany()
        #expect(editor.drafts.calls.isEmpty)

        editor.images.releaseImports()
        await waitUntil { editor.drafts.calls.count == 1 }

        #expect(editor.drafts.stored.map(\.imageIDs) == [[editor.addedImage.id]])
    }

    @Test("given the app active again when the image ends then no draft is written")
    func imageAddedAfterActivatingIsNotKept() async {
        let editor = ManualSaveHarness(note)
        await editor.beginHeldImport()
        editor.send(.appDeactivated)
        editor.send(.appActivated)

        editor.images.releaseImports()
        await waitUntil { !images(in: editor).isEmpty }
        await yieldMany()

        #expect(editor.drafts.calls.isEmpty)
    }

    @Test("given autosave on when an image ends with the app inactive then no draft is written")
    func automaticImageWhileInactiveIsNotKept() async {
        let editor = ManualSaveHarness(note, autosave: true)
        await editor.beginHeldImport()
        editor.send(.appDeactivated)

        editor.images.releaseImports()
        await waitUntil { !images(in: editor).isEmpty }
        await yieldMany()

        #expect(editor.drafts.calls.isEmpty)
    }
}
