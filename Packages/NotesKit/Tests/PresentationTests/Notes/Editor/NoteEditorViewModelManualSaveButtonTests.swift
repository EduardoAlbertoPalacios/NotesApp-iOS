import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Botón "Guardar" con el guardado automático desactivado (spec 016, RF-18 a RF-22, RF-38, RF-39, RF-48).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelManualSaveButtonTests {
    private let note = Note.fixture(title: "Compras", blocks: [.text("Leche")], sequence: 3)

    // MARK: - Guardar

    @Test("given changes of every kind when save tapped then all are saved with the new date (RF-18, RF-19)")
    func savesEverything() async throws {
        let editor = ManualSaveHarness(note)
        for change in EditorChange.allCases { await editor.apply(change) }

        await editor.saveAndWait()

        let saved = try #require(editor.repository.notes.first)
        #expect(editor.repository.notes.count == 1)
        #expect(saved.id == note.id)
        #expect(saved.title == "Otro título")
        #expect(
            saved.blocks == [
                .task(NoteTask(text: .styled(("Otr", .bold), ("o texto", [])))),
                .image(editor.addedImage),
            ])
        #expect(saved.color == .pink)
        #expect(saved.category == .work)
        #expect(saved.isPinned)
        #expect(saved.updatedAt == ManualSaveHarness.savedAt)
        #expect(saved.sequence == note.sequence)
        #expect(editor.state.headerDate == ManualSaveHarness.savedAt)
        #expect(editor.state.canSave == false)
    }

    @Test("given changes when save tapped then announces it and stays in the editor (RF-20, RF-21, RF-48)")
    func saveAnnouncesAndStays() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")

        await editor.saveAndWait()
        await yieldMany()

        #expect(editor.state.saveStatus == .saved)
        #expect(await editor.received(from: effects) == [.announce(.saved)])
    }

    @Test("given nothing to save when save tapped then nothing happens (RF-15)")
    func saveWithoutChangesDoesNothing() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()

        editor.send(.saveTapped)
        await yieldMany()

        #expect(editor.repository.saveCallCount == 0)
        #expect(await editor.received(from: effects).isEmpty)
    }

    @Test("given undo and redo steps when saved then both are kept and still work (RF-22)")
    func saveKeepsHistory() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        editor.setText("Leche y pan")
        editor.send(.undoRequested)
        #expect(editor.state.canUndo && editor.state.canRedo)

        await editor.saveAndWait()

        #expect(editor.state.canUndo && editor.state.canRedo)
        editor.send(.redoRequested)
        #expect(editor.state.content.text.plainText == "Leche y pan")
        #expect(editor.state.saveStatus == .unsaved)
        #expect(editor.state.canSave)
    }

    @Test("given an image removed and saved when undone then it comes back as an unsaved change (CL-11)")
    func undoAfterSavingImageRemoval() async throws {
        let image = NoteImage.fixture()
        let editor = ManualSaveHarness(.fixture(blocks: [.text("Antes"), .image(image), .text("Después")]))
        editor.send(.deleteImageTapped(image.id))
        await editor.saveAndWait()
        let saved = try #require(editor.repository.notes.first)

        editor.send(.undoRequested)
        await editor.letTimePass()

        #expect(NoteImages.images(in: NoteContent(blocks: saved.blocks)).isEmpty)
        #expect(NoteImages.images(in: editor.state.content) == [image])
        #expect(editor.state.saveStatus == .unsaved)
        #expect(editor.state.canSave)
        #expect(editor.repository.notes == [saved])
    }

    @Test("given an edited and saved note when undone to how it opened and saved then its old date returns (008 RF-52)")
    func undoToOpeningStateRestoresDate() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        await editor.saveAndWait()
        #expect(editor.state.headerDate == ManualSaveHarness.savedAt)

        editor.send(.undoRequested)
        #expect(editor.state.canSave)
        await editor.saveAndWait()

        #expect(editor.repository.notes == [note])
        #expect(editor.state.headerDate == note.updatedAt)
    }

    // MARK: - Mientras se guarda (CL-12, CL-13)

    @Test("given save tapped twice when the save finishes then it was saved and announced once (CL-13)")
    func doubleTapSavesOnce() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        editor.repository.holdSaves()

        editor.send(.saveTapped)
        editor.send(.saveTapped)
        await waitUntil { editor.repository.heldSaveCount == 1 }
        #expect(editor.state.canSave == false)
        editor.send(.saveTapped)
        await yieldMany()
        #expect(editor.repository.heldSaveCount == 1)
        editor.repository.releaseSaves()
        await waitUntil { editor.state.saveStatus == .saved }
        await yieldMany()

        #expect(editor.repository.saveCallCount == 1)
        #expect(await editor.received(from: effects) == [.announce(.saved)])
    }

    @Test("given typing between two save taps in a row when the save finishes then it was saved once (CL-13)")
    func doubleTapWithTypingInBetweenSavesOnce() async {
        let editor = ManualSaveHarness(.fixture())
        let effects = editor.viewModel.effects()

        editor.setTitle("A")
        editor.send(.saveTapped)
        editor.setTitle("AB")
        #expect(editor.state.canSave == false)
        editor.send(.saveTapped)
        await waitUntil { editor.repository.saveCallCount >= 1 }
        await yieldMany()

        #expect(editor.repository.saveCallCount == 1)
        #expect(editor.state.title == "AB")
        // Lo que no haya entrado en el guardado tiene que seguir pendiente, y al revés.
        let hasUnsavedText = editor.repository.notes.map(\.title) != ["AB"]
        #expect(editor.state.canSave == hasUnsavedText)
        #expect(editor.state.saveStatus == (hasUnsavedText ? .unsaved : .saved))
        #expect(await editor.received(from: effects) == [.announce(.saved)])
    }

    @Test("given a save in progress when typing then the new text stays as an unsaved change (CL-12)")
    func typingWhileSaving() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Primero")
        await editor.beginHeldSave()

        editor.setTitle("Segundo")
        #expect(editor.state.canSave == false)
        #expect(editor.state.saveStatus == .unsaved)
        editor.repository.releaseSaves()
        await waitUntil { editor.state.canSave }

        #expect(editor.state.title == "Segundo")
        #expect(editor.state.saveStatus == .unsaved)
        #expect(editor.repository.notes.map(\.title) == ["Primero"])
        await editor.saveAndWait()
        #expect(editor.repository.notes.map(\.title) == ["Segundo"])
    }

    @Test("given typing during a save when it ends then it is not announced, and the next complete save is")
    func typingWhileSavingIsNotAnnounced() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Primero")
        await editor.beginHeldSave()

        editor.setTitle("Segundo")
        editor.repository.releaseSaves()
        await waitUntil { editor.state.canSave }
        await yieldMany()
        #expect(await editor.received(from: effects).isEmpty)

        let nextEffects = editor.viewModel.effects()
        await editor.saveAndWait()
        await yieldMany()
        #expect(await editor.received(from: nextEffects) == [.announce(.saved)])
    }

    // MARK: - Fallo (RF-38, RF-39)

    /// Editor con un guardado que acaba de fallar.
    private func makeFailedEditor() async -> ManualSaveHarness {
        let editor = ManualSaveHarness(note)
        editor.repository.failSaves(with: .storageUnavailable)
        editor.setTitle("Otro")
        editor.send(.saveTapped)
        await waitUntil { editor.state.saveStatus == .failed && editor.state.canSave }
        return editor
    }

    @Test("given a failing save when save tapped then shows and announces it and keeps the changes")
    func failedSaveKeepsChanges() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.repository.failSaves(with: .storageUnavailable)
        editor.setTitle("Otro")

        editor.send(.saveTapped)
        await waitUntil { editor.state.saveStatus == .failed }
        await editor.letTimePass()

        #expect(editor.state.saveStatus == .failed)
        #expect(editor.state.canSave)
        #expect(editor.state.title == "Otro")
        #expect(editor.state.headerDate == note.updatedAt)
        #expect(editor.repository.notes == [note])
        #expect(editor.repository.saveCallCount == 1)
        #expect(await editor.received(from: effects) == [.announce(.saveFailed)])
    }

    @Test("given a failed save when typing and retrying successfully then the message stays until it is saved")
    func failureMessageClearsOnRetry() async {
        let editor = await makeFailedEditor()

        editor.setTitle("Otro más")
        #expect(editor.state.saveStatus == .failed)
        editor.repository.failSaves(with: nil)
        await editor.saveAndWait()

        #expect(editor.state.canSave == false)
        #expect(editor.repository.notes.map(\.title) == ["Otro más"])
    }

    @Test("given a failed save when undone to the saved version then the message disappears")
    func failureMessageClearsOnUndo() async {
        let editor = await makeFailedEditor()

        editor.send(.undoRequested)

        #expect(editor.state.saveStatus == .saved)
        #expect(editor.state.canSave == false)
    }

    // MARK: - Volver a suscribirse

    @Test("given effects subscribed again when saving then the new stream receives the announcement")
    func effectsSurviveResubscription() async {
        let editor = ManualSaveHarness(note)
        let first = editor.viewModel.effects()
        #expect(await editor.received(from: first).isEmpty)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.setTitle("Otro")

        editor.send(.saveTapped)
        #expect(await effects.next() == .announce(.saved))
        editor.send(.backTapped)

        #expect(await effects.next() == .close)
    }
}
