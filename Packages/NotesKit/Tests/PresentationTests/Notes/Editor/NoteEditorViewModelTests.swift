import Common
import Domain
import Foundation
import Testing

@testable import Presentation

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelTests {
    private let clock = ManualClock()
    private let repository = FakeNoteRepository()
    /// Sin predeterminado guardado: las notas nuevas usan Cielo (`GetDefaultNoteColorUseCase.fallback`).
    private let settings = FakeSettingsRepository()
    /// Fecha que `SaveNoteUseCase` pone a lo que guarda; distinta de la apertura del editor (`Date.fixture`).
    private let savedAt = Date.fixture.addingTimeInterval(120)
    /// Fecha de entrada en la papelera, y de edición de una nota que nunca se guardó (`DeleteNoteUseCase`).
    private let deletedAt = Date.fixture.addingTimeInterval(300)

    private func makeViewModel(_ destination: NoteEditorTarget = .newNote(category: nil)) -> NoteEditorViewModel {
        NoteEditorViewModel(
            destination: destination,
            saveNote: SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(savedAt)),
            deleteNote: DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(deletedAt)),
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: settings),
            getAutosave: GetAutosaveUseCase(settings: FakeSettingsRepository(isAutosaveEnabled: true)),
            keepDraft: KeepNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            discardDraft: DiscardNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            importImage: ImportNoteImageUseCase(repository: FakeNoteImageRepository()),
            loadImageData: LoadNoteImageDataUseCase(repository: FakeNoteImageRepository()),
            cameraAccess: FakeCameraAccess(),
            clock: clock,
            dateProvider: FixedDateProvider(.fixture)
        )
    }

    /// Espera a que el guardado automático esté programado (su `sleep` registrado en el reloj).
    /// Un cambio de texto programa además el cierre del paso de deshacer, con su propio `sleep`
    /// de la misma duración (spec 008, plan D-5); la categoría y la fijada, no.
    private func waitForScheduledSave(afterTextChange: Bool = true) async {
        await waitUntil { clock.sleeperCount == (afterTextChange ? 2 : 1) }
    }

    /// Cierra `stream` pidiendo uno nuevo y comprueba que no llegó ningún efecto.
    private func expectNoEffect(in stream: AsyncStream<NoteEditorEffect>, of viewModel: NoteEditorViewModel) async {
        _ = viewModel.effects()
        var effects = stream.makeAsyncIterator()
        #expect(await effects.next() == nil)
    }

    // MARK: - Guardado automático

    @Test("given a change when less than one second passes then does not save")
    func doesNotSaveBeforeOneSecond() async {
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("Compras"))
        await waitForScheduledSave()

        clock.advance(by: .milliseconds(999))
        await yieldMany()

        #expect(repository.saveCallCount == 0)
        #expect(clock.sleeperCount == 2)
        #expect(viewModel.state.saveStatus == .idle)
    }

    @Test("given a change when one second passes without changes then saves the note")
    func savesAfterOneSecond() async throws {
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("Compras"))
        viewModel.send(.contentChanged(plainText: "Leche", selection: 5..<5))
        await waitForScheduledSave()

        clock.advance(by: .seconds(1))
        await waitUntil { repository.saveCallCount == 1 }

        let saved = try #require(repository.notes.first)
        #expect(repository.notes.count == 1)
        #expect(saved.title == "Compras")
        #expect(saved.blocks == [.text("Leche")])
    }

    @Test(
        "given several changes less than one second apart when one second passes then saves once with the last content")
    func debouncesConsecutiveChanges() async throws {
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("C"))
        await waitForScheduledSave()
        clock.advance(by: .milliseconds(600))
        viewModel.send(.titleChanged("Compras"))
        await waitForScheduledSave()
        clock.advance(by: .milliseconds(600))
        viewModel.send(.contentChanged(plainText: "Leche", selection: 5..<5))
        await waitForScheduledSave()
        clock.advance(by: .milliseconds(999))
        await yieldMany()
        #expect(repository.saveCallCount == 0)

        clock.advance(by: .milliseconds(1))
        await waitUntil { repository.saveCallCount == 1 }
        await yieldMany()

        let saved = try #require(repository.notes.first)
        #expect(repository.saveCallCount == 1)
        #expect(saved.title == "Compras")
        #expect(saved.blocks == [.text("Leche")])
    }

    @Test("given autosave when it finishes then status is saved and header shows the save date")
    func savedStatusAndHeaderDateAfterSave() async {
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("Compras"))
        await waitForScheduledSave()

        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }

        #expect(viewModel.state.headerDate == savedAt)
        #expect(viewModel.state.title == "Compras")
    }

    // MARK: - Categoría y fijar

    @Test("given a category tapped when not selected then selects it and schedules a save")
    func categoryTappedSelectsCategory() async {
        let viewModel = makeViewModel(.note(.fixture(category: .work)))

        viewModel.send(.categoryTapped(.personal))

        #expect(viewModel.state.category == .personal)
        #expect(viewModel.state.saveStatus == .idle)
        await waitForScheduledSave(afterTextChange: false)
    }

    @Test("given the selected category tapped then nothing changes and no save is scheduled")
    func tappingSelectedCategoryDoesNothing() async {
        let note = Note.fixture(category: .work)
        let viewModel = makeViewModel(.note(note))
        let initial = viewModel.state

        viewModel.send(.categoryTapped(.work))
        await yieldMany()

        #expect(viewModel.state == initial)
        #expect(clock.sleeperCount == 0)
    }

    @Test("given pin tapped twice then toggles pinned on and off")
    func pinTappedToggles() async {
        let viewModel = makeViewModel(.note(.fixture(isPinned: false)))

        viewModel.send(.pinTapped)
        let afterFirstTap = viewModel.state.isPinned
        viewModel.send(.pinTapped)

        #expect(afterFirstTap == true)
        #expect(viewModel.state.isPinned == false)
        await waitForScheduledSave(afterTextChange: false)
    }

    // MARK: - Volver

    @Test("given pending changes when back tapped then saves without waiting and closes")
    func backWithPendingChangesSavesAndCloses() async throws {
        let note = Note.fixture(title: "Compras")
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Compras del sábado"))

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        let saved = try #require(repository.notes.first)
        #expect(repository.saveCallCount == 1)
        #expect(saved.id == note.id)
        #expect(saved.title == "Compras del sábado")
        #expect(saved.updatedAt == savedAt)
    }

    @Test("given existing note without changes when back tapped then closes without saving")
    func backWithoutChangesClosesWithoutSaving() async {
        let viewModel = makeViewModel(.note(.fixture()))
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(repository.saveCallCount == 0)
        #expect(repository.notes.isEmpty)
    }

    @Test("given edits reverted to the saved content when back tapped then closes without saving")
    func backWithRevertedChangesClosesWithoutSaving() async {
        let note = Note.fixture(title: "Compras", blocks: [.task(NoteTask(text: "Leche"))])
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Otra cosa"))
        viewModel.send(.titleChanged("Compras"))

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(repository.saveCallCount == 0)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test("given empty new note when back tapped then closes without creating a note")
    func backOnEmptyNewNoteClosesWithoutSaving() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(repository.saveCallCount == 0)
        #expect(repository.nextSequenceCallCount == 0)
    }

    @Test("given new note saved and then emptied when back tapped then deletes it and closes")
    func backOnEmptiedNewNoteDeletesIt() async throws {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Compras"))
        await waitForScheduledSave()
        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }
        let saved = try #require(repository.notes.first)
        viewModel.send(.titleChanged(""))

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(repository.deletedIDs == [saved.id])
        #expect(repository.notes.isEmpty)
    }

    // MARK: - Errores al guardar

    @Test("given save fails when autosaving then status is failed and the text stays in the editor")
    func failedSaveKeepsText() async {
        repository.failSaves(with: .storageUnavailable)
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("Compras"))
        await waitForScheduledSave()

        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .failed }

        #expect(viewModel.state.title == "Compras")
        #expect(repository.notes.isEmpty)
    }

    @Test("given a failed save when a later change saves successfully then status becomes saved")
    func laterChangeRetriesAfterFailure() async throws {
        repository.failSaves(with: .storageUnavailable)
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("Compras"))
        await waitForScheduledSave()
        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .failed }
        repository.failSaves(with: nil)

        viewModel.send(.contentChanged(plainText: "Leche", selection: 5..<5))
        await waitForScheduledSave()
        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }

        let saved = try #require(repository.notes.first)
        #expect(saved.title == "Compras")
        #expect(saved.blocks == [.text("Leche")])
    }

    @Test("given save fails when back tapped then presents discard dialog and does not close")
    func backWithFailedSavePresentsDialog() async {
        repository.failSaves(with: .storageUnavailable)
        let viewModel = makeViewModel(.note(.fixture()))
        let stream = viewModel.effects()
        viewModel.send(.titleChanged("Compras"))

        viewModel.send(.backTapped)
        await waitUntil { viewModel.state.isDiscardDialogPresented }

        #expect(viewModel.state.saveStatus == .failed)
        await expectNoEffect(in: stream, of: viewModel)
    }

    @Test("given discard dialog when discard confirmed then closes and dismisses the dialog")
    func discardConfirmedCloses() async {
        repository.failSaves(with: .storageUnavailable)
        let viewModel = makeViewModel(.note(.fixture()))
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Compras"))
        viewModel.send(.backTapped)
        await waitUntil { viewModel.state.isDiscardDialogPresented }

        viewModel.send(.discardConfirmed)

        #expect(await effects.next() == .close)
        #expect(viewModel.state.isDiscardDialogPresented == false)
    }

    @Test("given discard dialog when keep editing tapped then dismisses the dialog, keeps the text and does not close")
    func keepEditingDismissesDialog() async {
        repository.failSaves(with: .storageUnavailable)
        let viewModel = makeViewModel(.note(.fixture()))
        let stream = viewModel.effects()
        viewModel.send(.titleChanged("Compras"))
        viewModel.send(.backTapped)
        await waitUntil { viewModel.state.isDiscardDialogPresented }

        viewModel.send(.keepEditingTapped)

        #expect(viewModel.state.isDiscardDialogPresented == false)
        #expect(viewModel.state.title == "Compras")
        await expectNoEffect(in: stream, of: viewModel)
    }

    // MARK: - Efectos

    @Test("given first effects subscription cancelled when resubscribing then new stream receives close")
    func effectsSurviveResubscription() async {
        let viewModel = makeViewModel()
        let first = viewModel.effects()
        let consumer = Task { for await _ in first {} }
        consumer.cancel()
        await consumer.value
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }
    // MARK: - Eliminar (spec 003; spec 014, RF-1 a RF-9)

    @Test(
        "given existing note with unsaved changes when delete tapped then it enters the trash as written and emits deleted"
    )
    func deleteExistingNoteEmitsDeletedCopy() async {
        let note = Note.fixture(
            title: "Compras", blocks: [.text("Leche")], color: .lavender, category: .work, sequence: 7)
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Compras del sábado"))
        viewModel.send(.pinTapped)

        viewModel.send(.deleteTapped)

        let expected = Note(
            id: note.id,
            title: "Compras del sábado",
            blocks: [.text("Leche")],
            color: .lavender,
            category: .work,
            isPinned: true,
            updatedAt: note.updatedAt,
            sequence: 7
        )
        #expect(await effects.next() == .deleted(expected))
        #expect(repository.trash == [TrashedNote(note: expected, deletedAt: deletedAt)])
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.saveCallCount == 0)
    }

    @Test("given new note with text never saved when delete tapped then it enters the trash and emits deleted")
    func deleteUnsavedNewNoteEmitsCopy() async throws {
        let repository = FakeNoteRepository(nextSequence: 4)
        let viewModel = NoteEditorViewModel(
            destination: .newNote(category: nil),
            saveNote: SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(savedAt)),
            deleteNote: DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(deletedAt)),
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: settings),
            getAutosave: GetAutosaveUseCase(settings: FakeSettingsRepository(isAutosaveEnabled: true)),
            keepDraft: KeepNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            discardDraft: DiscardNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            importImage: ImportNoteImageUseCase(repository: FakeNoteImageRepository()),
            loadImageData: LoadNoteImageDataUseCase(repository: FakeNoteImageRepository()),
            cameraAccess: FakeCameraAccess(),
            clock: clock,
            dateProvider: FixedDateProvider(.fixture)
        )
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Compras"))
        viewModel.send(.contentChanged(plainText: "Leche", selection: 5..<5))

        viewModel.send(.deleteTapped)

        let effect = try #require(await effects.next())
        guard case .deleted(let copy) = effect else {
            Issue.record("Se esperaba .deleted y llegó \(effect)")
            return
        }
        #expect(copy.title == "Compras")
        #expect(copy.blocks == [.text("Leche")])
        #expect(copy.color == .aqua)
        #expect(copy.updatedAt == deletedAt)
        #expect(copy.sequence == 4)
        #expect(repository.trash == [TrashedNote(note: copy, deletedAt: deletedAt)])
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.saveCallCount == 0)
    }

    @Test("given empty new note when delete tapped then closes without deleted effect or entering the trash")
    func deleteEmptyNewNoteCloses() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.deleteTapped)

        #expect(await effects.next() == .close)
        #expect(repository.moveToTrashCalls.isEmpty)
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.saveCallCount == 0)
    }

    @Test(
        "given new note autosaved and then emptied when delete tapped then closes and it is deleted without entering the trash"
    )
    func deleteEmptiedNewNoteDiscards() async throws {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Compras"))
        await waitForScheduledSave()
        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }
        let created = try #require(repository.notes.first)
        viewModel.send(.titleChanged(""))

        viewModel.send(.deleteTapped)

        #expect(await effects.next() == .close)
        #expect(repository.operations == [.save([created.id]), .delete(created.id)])
        #expect(repository.notes.isEmpty)
        #expect(repository.trash.isEmpty)
    }

    @Test("given existing note emptied when delete tapped then its last saved version enters the trash")
    func deleteEmptiedExistingNoteKeepsLastSaved() async {
        let note = Note.fixture(title: "Compras", blocks: [.text("Leche")], color: .lavender)
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged(""))
        viewModel.send(.contentChanged(plainText: "", selection: 0..<0))

        viewModel.send(.deleteTapped)

        #expect(await effects.next() == .deleted(note))
        #expect(repository.trash == [TrashedNote(note: note, deletedAt: deletedAt)])
        #expect(repository.saveCallCount == 0)
    }

    @Test("given autosave pending when delete tapped then no save happens after the delete even if the clock advances")
    func deleteCancelsPendingAutosave() async {
        let note = Note.fixture(title: "Compras")
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Compras del sábado"))
        await waitForScheduledSave()

        viewModel.send(.deleteTapped)
        #expect(await effects.next() == .deleted(.fixture(id: note.id, title: "Compras del sábado")))
        viewModel.send(.titleChanged("Otra cosa"))
        // Solo queda el cierre del paso de deshacer (spec 008, D-5): no hay guardado programado.
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: .seconds(1))
        await yieldMany()

        #expect(repository.operations == [.moveToTrash(note.id)])
        #expect(repository.saveCallCount == 0)
        #expect(clock.sleeperCount == 0)
    }

    @Test("given a save in progress when delete tapped then it enters the trash only after the save finishes")
    func deleteWaitsForSaveInProgress() async {
        let note = Note.fixture(title: "Compras")
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        repository.holdSaves()
        viewModel.send(.titleChanged("Compras del sábado"))
        await waitForScheduledSave()
        clock.advance(by: .seconds(1))
        await waitUntil { repository.heldSaveCount == 1 }

        viewModel.send(.deleteTapped)
        await yieldMany()
        let movedWhileSaving = repository.moveToTrashCalls
        repository.releaseSaves()

        #expect(await effects.next() == .deleted(.fixture(id: note.id, title: "Compras del sábado", updatedAt: savedAt)))
        #expect(movedWhileSaving.isEmpty)
        #expect(repository.operations == [.save([note.id]), .moveToTrash(note.id)])
    }

    @Test(
        "given moving to the trash fails when delete tapped then keeps the note and the content, presents error and emits nothing"
    )
    func deleteFailurePresentsError() async throws {
        let note = Note.fixture(title: "Compras", blocks: [.text("Leche")])
        try await repository.save([note])
        repository.failMoveToTrash(with: .storageUnavailable)
        let viewModel = makeViewModel(.note(note))
        let stream = viewModel.effects()
        viewModel.send(.titleChanged("Compras del sábado"))

        viewModel.send(.deleteTapped)
        await waitUntil { viewModel.state.isDeleteErrorPresented }

        #expect(viewModel.state.title == "Compras del sábado")
        #expect(viewModel.state.content.blocks == [.text("Leche")])
        #expect(repository.notes == [note])
        #expect(repository.trash.isEmpty)
        #expect(repository.deletedIDs.isEmpty)
        await expectNoEffect(in: stream, of: viewModel)
    }

    @Test("given delete failed with unsaved changes when one second passes then autosave saves them")
    func autosaveResumesAfterDeleteFailure() async throws {
        repository.failMoveToTrash(with: .storageUnavailable)
        let note = Note.fixture(title: "Compras")
        let viewModel = makeViewModel(.note(note))
        viewModel.send(.titleChanged("Compras del sábado"))
        viewModel.send(.deleteTapped)
        await waitUntil { viewModel.state.isDeleteErrorPresented }
        await waitForScheduledSave()

        clock.advance(by: .seconds(1))
        await waitUntil { repository.saveCallCount == 1 }

        let saved = try #require(repository.notes.first)
        #expect(saved.id == note.id)
        #expect(saved.title == "Compras del sábado")
    }

    @Test("given delete error presented when dismissed then hides the error")
    func deleteErrorDismissedHidesError() async {
        repository.failMoveToTrash(with: .storageUnavailable)
        let viewModel = makeViewModel(.note(.fixture()))
        viewModel.send(.deleteTapped)
        await waitUntil { viewModel.state.isDeleteErrorPresented }

        viewModel.send(.deleteErrorDismissed)

        #expect(viewModel.state.isDeleteErrorPresented == false)
    }

    @Test("given delete tapped twice in a row then moves it to the trash only once")
    func doubleDeleteTapDeletesOnce() async {
        let note = Note.fixture()
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.deleteTapped)
        viewModel.send(.deleteTapped)

        #expect(await effects.next() == .deleted(note))
        await yieldMany()
        #expect(repository.operations == [.moveToTrash(note.id)])
        _ = viewModel.effects()
        #expect(await effects.next() == nil)
    }

    @Test("given delete in progress when back tapped then back is ignored")
    func backIgnoredWhileDeleting() async {
        let note = Note.fixture(title: "Compras")
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.titleChanged("Compras del sábado"))

        viewModel.send(.deleteTapped)
        viewModel.send(.backTapped)

        #expect(await effects.next() == .deleted(.fixture(id: note.id, title: "Compras del sábado")))
        await yieldMany()
        #expect(repository.saveCallCount == 0)
        #expect(repository.operations == [.moveToTrash(note.id)])
        _ = viewModel.effects()
        #expect(await effects.next() == nil)
    }

    @Test("given back in progress when delete tapped then delete is ignored")
    func deleteIgnoredWhileLeaving() async {
        let note = Note.fixture(title: "Compras")
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        repository.holdSaves()
        viewModel.send(.titleChanged("Compras del sábado"))
        viewModel.send(.backTapped)
        await waitUntil { repository.heldSaveCount == 1 }

        viewModel.send(.deleteTapped)
        repository.releaseSaves()

        #expect(await effects.next() == .close)
        await yieldMany()
        #expect(repository.operations == [.save([note.id])])
        _ = viewModel.effects()
        #expect(await effects.next() == nil)
    }

    @Test("given first effects subscription cancelled when resubscribing then new stream receives deleted")
    func deletedEffectSurvivesResubscription() async {
        let note = Note.fixture()
        let viewModel = makeViewModel(.note(note))
        let first = viewModel.effects()
        let consumer = Task { for await _ in first {} }
        consumer.cancel()
        await consumer.value
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.deleteTapped)

        #expect(await effects.next() == .deleted(note))
    }

}
