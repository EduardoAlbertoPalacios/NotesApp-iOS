import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Modo de guardado, `canSave` y estado con el guardado automático desactivado (spec 016, RF-9 a RF-17).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelManualSaveTests {
    private let note = Note.fixture(title: "Compras", blocks: [.text("Leche")])

    private func expectNoChanges(_ editor: ManualSaveHarness, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(editor.state.saveStatus == .saved, sourceLocation: sourceLocation)
        #expect(editor.state.canSave == false, sourceLocation: sourceLocation)
    }

    private func expectUnsaved(
        _ editor: ManualSaveHarness, canSave: Bool, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(editor.state.saveStatus == .unsaved, sourceLocation: sourceLocation)
        #expect(editor.state.canSave == canSave, sourceLocation: sourceLocation)
    }

    // MARK: - Modo (RF-9 a RF-13)

    @Test("given the autosave setting when the editor opens then the mode follows it", arguments: [true, false])
    func modeFollowsSetting(autosave: Bool) {
        #expect(ManualSaveHarness(note, autosave: autosave).state.isManualSave == !autosave)
        #expect(ManualSaveHarness(autosave: autosave).state.isManualSave == !autosave)
    }

    @Test(
        "given autosave on when anything changes then it saves alone and never shows unsaved or enables save (RF-10)",
        arguments: EditorChange.allCases)
    func autosaveNeverUsesManualState(change: EditorChange) async throws {
        let editor = ManualSaveHarness(note, autosave: true)

        await editor.apply(change)
        #expect(editor.state.saveStatus == .idle)
        #expect(editor.state.canSave == false)
        await yieldMany()
        editor.clock.advance(by: .seconds(1))
        await waitUntil { editor.state.saveStatus == .saved }

        #expect(editor.state.canSave == false)
        #expect(editor.repository.saveCallCount == 1)
        #expect(editor.repository.notes != [note])
    }

    @Test(
        "given autosave off when anything changes and time passes then nothing is saved (RF-12, RF-13)",
        arguments: EditorChange.allCases)
    func manualModeNeverSavesAlone(change: EditorChange) async {
        let editor = ManualSaveHarness(note)

        await editor.apply(change)
        await editor.letTimePass()

        expectUnsaved(editor, canSave: true)
        #expect(editor.repository.saveCallCount == 0)
        #expect(editor.repository.notes == [note])
    }

    @Test("given a note opened with autosave off when the setting is turned on then it stays manual (RF-9)")
    func turningAutosaveOnKeepsManualMode() async throws {
        let editor = ManualSaveHarness(note)

        try editor.settings.setAutosaveEnabled(true)
        editor.setTitle("Otro")
        await editor.letTimePass()

        #expect(editor.state.isManualSave)
        expectUnsaved(editor, canSave: true)
        #expect(editor.repository.saveCallCount == 0)
    }

    @Test("given a note opened with autosave on when the setting is turned off then it still saves alone (RF-9)")
    func turningAutosaveOffKeepsAutomaticMode() async throws {
        let editor = ManualSaveHarness(note, autosave: true)

        try editor.settings.setAutosaveEnabled(false)
        editor.setTitle("Otro")
        await yieldMany()
        editor.clock.advance(by: .seconds(1))
        await waitUntil { editor.state.saveStatus == .saved }

        #expect(editor.state.isManualSave == false)
        #expect(editor.repository.notes.map(\.title) == ["Otro"])
    }

    // MARK: - canSave y estado (RF-15 a RF-17)

    @Test("given a saved note when it opens then there is nothing to save")
    func savedNoteOpensWithoutChanges() {
        expectNoChanges(ManualSaveHarness(note))
    }

    @Test("given a new note when it opens then there is nothing to save and no status")
    func newNoteOpensWithoutChanges() {
        let editor = ManualSaveHarness()

        #expect(editor.state.saveStatus == .idle)
        #expect(editor.state.canSave == false)
    }

    @Test("given a change when undone back to the saved version then there is nothing to save (CL-2)")
    func undoingToSavedVersionClearsChanges() {
        let editor = ManualSaveHarness(note)
        editor.setTitle("Otro")
        expectUnsaved(editor, canSave: true)

        editor.send(.undoRequested)

        #expect(editor.state.title == "Compras")
        expectNoChanges(editor)
    }

    @Test(
        "given a saved note when pinned and unpinned then there is nothing to save, however its blocks are split (CL-3)",
        arguments: [
            [NoteBlock.text("Leche")],
            [.text("Leche"), .text("Pan")],
            [.text("Lista"), .task(NoteTask(text: "Leche"))],
        ])
    func pinningTwiceClearsChanges(blocks: [NoteBlock]) {
        let editor = ManualSaveHarness(.fixture(blocks: blocks))
        editor.send(.pinTapped)
        expectUnsaved(editor, canSave: true)

        editor.send(.pinTapped)

        expectNoChanges(editor)
    }

    @Test("given a saved note when emptied then it has unsaved changes that cannot be saved (CL-6)")
    func emptiedNoteCannotBeSaved() async {
        let editor = ManualSaveHarness(note)
        editor.setTitle("")
        editor.setText("")

        editor.send(.saveTapped)
        await yieldMany()

        expectUnsaved(editor, canSave: false)
        #expect(editor.repository.notes == [note])
        #expect(editor.repository.operations.isEmpty)
    }

    @Test("given a note created and saved here when emptied then save does not delete it (CL-7)")
    func emptiedCreatedNoteIsNotDeleted() async throws {
        let editor = ManualSaveHarness()
        editor.setTitle("Compras")
        await editor.saveAndWait()
        let saved = try #require(editor.repository.notes.first)
        editor.setTitle("")

        editor.send(.saveTapped)
        await yieldMany()

        expectUnsaved(editor, canSave: false)
        #expect(editor.repository.notes == [saved])
        #expect(editor.repository.deletedIDs.isEmpty)
    }

    @Test(
        "given a new empty note when only color, category or pin change then there is nothing to save (CL-4)",
        arguments: [EditorChange.color, .category, .pin])
    func newEmptyNoteWithAttributesHasNoChanges(change: EditorChange) async {
        let editor = ManualSaveHarness()

        await editor.apply(change)

        #expect(editor.state.saveStatus == .idle)
        #expect(editor.state.canSave == false)
    }

    @Test("given a new note when it only has an image then it can be saved (CL-5)")
    func newNoteWithOnlyImageCanBeSaved() async throws {
        let editor = ManualSaveHarness()

        await editor.addImage()
        expectUnsaved(editor, canSave: true)
        await editor.saveAndWait()

        let saved = try #require(editor.repository.notes.first)
        #expect(NoteImages.images(in: NoteContent(blocks: saved.blocks)) == [editor.addedImage])
        expectNoChanges(editor)
    }

    @Test("given a new note with content and no title when saved then it is stored without title (CL-8)")
    func contentWithoutTitleIsSaved() async throws {
        let editor = ManualSaveHarness()

        editor.setText("Leche")
        expectUnsaved(editor, canSave: true)
        await editor.saveAndWait()

        let saved = try #require(editor.repository.notes.first)
        #expect(saved.title.isEmpty)
        #expect(saved.blocks == [.text("Leche")])
        expectNoChanges(editor)
    }
}
