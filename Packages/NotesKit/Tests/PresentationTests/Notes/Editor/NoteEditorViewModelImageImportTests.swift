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
        #expect(await editor.received(from: effects) == [.announce(.addingImage)])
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
        #expect(await editor.received(from: effects) == [.announce(.addingImage)])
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

    // MARK: - Volver en modo automático (spec 010, RF-44, RF-53, RF-55)

    @Test("given autosave on and an image being added when back tapped then waits, saves it and closes without asking")
    func automaticBackWaitsForImage() async {
        let editor = ManualSaveHarness(note, autosave: true)
        let waiting = editor.viewModel.effects()
        await editor.beginHeldImport()

        editor.send(.backTapped)
        await yieldMany()
        #expect(await editor.received(from: waiting) == [.announce(.addingImage)])
        #expect(editor.repository.saveCallCount == 0)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.images.releaseImports()

        #expect(await effects.next() == .close)
        #expect(editor.repository.notes.map(\.id) == [note.id])
        #expect(editor.repository.notes.map(\.imageIDs) == [[editor.addedImage.id]])
        #expect(editor.repository.saveCallCount == 1)
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.state.isDiscardDialogPresented == false)
    }

    @Test("given autosave on and a new note with only an image being added when back tapped then creates it and closes")
    func automaticBackCreatesNoteWithOnlyImage() async {
        let editor = ManualSaveHarness(autosave: true)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        await editor.beginHeldImport()

        editor.send(.backTapped)
        await yieldMany()
        editor.images.releaseImports()

        #expect(await effects.next() == .announce(.addingImage))
        #expect(await effects.next() == .close)
        #expect(editor.repository.notes.map(\.imageIDs) == [[editor.addedImage.id]])
    }

    @Test("given autosave on, text changed and an image being added when back tapped then saves both and closes")
    func automaticBackSavesTextAndImage() async throws {
        let editor = ManualSaveHarness(note, autosave: true)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setText("Pan")
        await editor.beginHeldImport()

        editor.send(.backTapped)
        await yieldMany()
        editor.images.releaseImports()

        #expect(await effects.next() == .announce(.addingImage))
        #expect(await effects.next() == .close)
        let saved = try #require(editor.repository.notes.first)
        #expect(saved.blocks.contains(.text("Pan")))
        #expect(saved.imageIDs == [editor.addedImage.id])
        #expect(editor.repository.saveCallCount == 1)
    }

    @Test("given autosave on and two images being added when back tapped and the last ends first then waits for both")
    func automaticBackWaitsForEveryImage() async throws {
        let editor = ManualSaveHarness(note, autosave: true)
        let waiting = editor.viewModel.effects()
        let second = NoteImage.fixture()
        await editor.beginHeldImport()
        await editor.beginHeldImport()
        editor.send(.backTapped)

        editor.images.setImportResult(second)
        editor.images.releaseLastImport()
        await waitUntil { images(in: editor) == [second] }
        await yieldMany()
        #expect(await editor.received(from: waiting) == [.announce(.addingImage)])
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.images.setImportResult(editor.addedImage)
        editor.images.releaseImports()

        #expect(await effects.next() == .close)
        let saved = try #require(editor.repository.notes.first)
        #expect(Set(saved.imageIDs) == [editor.addedImage.id, second.id])
    }

    @Test(
        "given autosave on and an image that fails when back tapped then saves the rest and stays with the alert",
        arguments: [true, false])
    func automaticFailedImageStaysInEditor(hasOtherChanges: Bool) async {
        let editor = ManualSaveHarness(note, autosave: true)
        let staying = editor.viewModel.effects()
        if hasOtherChanges { editor.setTitle("Otro") }
        await editor.beginHeldImport()

        editor.send(.backTapped)
        await yieldMany()
        editor.images.failImports(with: .notEnoughSpace)
        editor.images.releaseImports()
        await waitUntil { editor.state.imageAlert != nil }
        await yieldMany()

        #expect(editor.state.imageAlert == .notEnoughSpace)
        #expect(await editor.received(from: staying) == [.announce(.addingImage)])
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.state.isDiscardDialogPresented == false)
        #expect(editor.repository.notes.map(\.title) == [hasOtherChanges ? "Otro" : note.title])
        #expect(editor.repository.saveCallCount == (hasOtherChanges ? 1 : 0))

        editor.send(.imageAlertDismissed)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.send(.backTapped)
        #expect(await effects.next() == .close)
    }

    @Test("given autosave on and an image being added when back tapped and saving fails then asks and keeps the image")
    func automaticBackWithFailedSaveKeepsImage() async {
        let editor = ManualSaveHarness(note, autosave: true)
        let effects = editor.viewModel.effects()
        editor.repository.failSaves(with: .storageUnavailable)
        await editor.beginHeldImport()

        editor.send(.backTapped)
        await yieldMany()
        editor.images.releaseImports()
        await waitUntil { editor.state.isDiscardDialogPresented }

        #expect(images(in: editor) == [editor.addedImage])
        #expect(editor.state.saveStatus == .failed)
        #expect(editor.repository.notes == [note])
        #expect(await editor.received(from: effects) == [.announce(.addingImage)])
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
