import Common
import Domain
import Foundation
import Testing
@testable import Presentation

/// Aviso "Nota movida a la papelera" + "Deshacer" y estado vacío de "Mis notas"
/// (spec 003, RF-10 a RF-26, RF-30, RF-31; spec 014, RF-10 a RF-15).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteListViewModelBannerTests {
    private let clock = ManualClock()

    private func makeViewModel(
        repository: FakeNoteRepository = FakeNoteRepository(finishesStreams: true),
        settings: FakeSettingsRepository = FakeSettingsRepository(hasSeededSampleNotes: true)
    ) -> NoteListViewModel {
        NoteListViewModel(
            observeNotes: ObserveNotesUseCase(repository: repository),
            seedSampleNotes: SeedSampleNotesUseCase(
                notes: repository,
                settings: settings,
                dateProvider: FixedDateProvider()
            ),
            restoreNote: RestoreNoteUseCase(repository: repository),
            imagePurge: NoteImagePurge(purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase(notes: repository, images: FakeNoteImageRepository(), drafts: FakeNoteDraftRepository())),
            getNotesViewMode: GetNotesViewModeUseCase(settings: settings),
            setNotesViewMode: SetNotesViewModeUseCase(settings: settings),
            observeNotesViewMode: ObserveNotesViewModeUseCase(settings: settings),
            clock: clock
        )
    }

    /// Espera a que la caducidad del aviso esté dormida en el reloj antes de avanzarlo.
    private func waitForBannerTimeout() async {
        await waitUntil { clock.sleeperCount == 1 }
    }

    /// Lista cuya papelera ya contiene `note`, con el aviso de su eliminación visible y su caducidad en marcha.
    private func makeViewModelShowingBanner(
        of note: Note,
        repository: FakeNoteRepository
    ) async -> NoteListViewModel {
        let viewModel = makeViewModel(repository: repository)
        viewModel.send(.noteDeleted(NoteDeletion(note: note)))
        await waitForBannerTimeout()
        return viewModel
    }

    /// Comprueba que ocultar el aviso no tocó el repositorio: la nota sigue en la papelera y,
    /// sin aviso, "Deshacer" no hace nada (spec 014, RF-11).
    private func expectOnlyInTrash(
        _ trashed: TrashedNote,
        in repository: FakeNoteRepository,
        of viewModel: NoteListViewModel,
        sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        viewModel.send(.undoTapped)
        await yieldMany()

        #expect(repository.trash == [trashed], sourceLocation: sourceLocation)
        #expect(repository.notes.isEmpty, sourceLocation: sourceLocation)
        #expect(repository.operations.isEmpty, sourceLocation: sourceLocation)
        #expect(repository.restoreCalls.isEmpty, sourceLocation: sourceLocation)
    }

    // MARK: - Aparición y caducidad (RF-10, RF-12, RF-14)

    @Test("given note deleted when intent sent then shows deleted banner with that note")
    func noteDeletedShowsBanner() {
        let note = Note.fixture(title: "La compra")
        let viewModel = makeViewModel()

        viewModel.send(.noteDeleted(NoteDeletion(note: note)))

        #expect(viewModel.state.banner == .deleted(note))
    }

    @Test("given deleted banner visible when 4.9 seconds pass then it stays and at 5 seconds it hides")
    func bannerHidesExactlyAfterFiveSeconds() async {
        let note = Note.fixture()
        let viewModel = makeViewModel()
        viewModel.send(.noteDeleted(NoteDeletion(note: note)))
        await waitForBannerTimeout()

        clock.advance(by: .milliseconds(4_900))
        await yieldMany()

        #expect(viewModel.state.banner == .deleted(note))

        clock.advance(by: .milliseconds(100))
        await waitUntil { viewModel.state.banner == nil }

        #expect(viewModel.state.banner == nil)
    }

    @Test("given deleted banner expired when undo tapped then nothing is restored and the note stays in the trash")
    func expiredBannerKeepsNoteInTrash() async {
        let trashed = TrashedNote.fixture()
        let repository = FakeNoteRepository(finishesStreams: true, trash: [trashed])
        let viewModel = await makeViewModelShowingBanner(of: trashed.note, repository: repository)

        clock.advance(by: NoteListViewModel.bannerDuration)
        await waitUntil { viewModel.state.banner == nil }

        await expectOnlyInTrash(trashed, in: repository, of: viewModel)
        #expect(viewModel.state.banner == nil)
    }

    @Test("given deleted banner visible when another deletion arrives then the 5 second wait restarts")
    func secondDeletionRestartsTimeout() async {
        let first = Note.fixture(title: "Primera")
        let second = Note.fixture(title: "Segunda")
        let viewModel = makeViewModel()
        viewModel.send(.noteDeleted(NoteDeletion(note: first)))
        await waitForBannerTimeout()
        clock.advance(by: .seconds(3))

        viewModel.send(.noteDeleted(NoteDeletion(note: second)))
        await waitForBannerTimeout()
        clock.advance(by: .milliseconds(4_900))
        await yieldMany()

        #expect(viewModel.state.banner == .deleted(second))

        clock.advance(by: .milliseconds(100))
        await waitUntil { viewModel.state.banner == nil }

        #expect(viewModel.state.banner == nil)
    }

    @Test(
        "given deleted banner visible when another deletion replaces it then both notes stay in the trash and undo restores the last"
    )
    func secondDeletionKeepsBothInTrash() async {
        let first = TrashedNote.fixture(.fixture(title: "Primera"))
        let second = TrashedNote.fixture(.fixture(title: "Segunda"))
        let repository = FakeNoteRepository(finishesStreams: true, trash: [first, second])
        let viewModel = await makeViewModelShowingBanner(of: first.note, repository: repository)

        viewModel.send(.noteDeleted(NoteDeletion(note: second.note)))
        await yieldMany()

        #expect(viewModel.state.banner == .deleted(second.note))
        #expect(repository.trash == [first, second])
        #expect(repository.operations.isEmpty)

        viewModel.send(.undoTapped)
        await waitUntil { !repository.operations.isEmpty }

        #expect(repository.operations == [.restore(second.id)])
        #expect(repository.trash == [first])
    }

    // MARK: - Deshacer (RF-15 a RF-19, RF-30, RF-31; spec 014, RF-13 a RF-15)

    @Test(
        "given deleted banner visible when undo tapped then restores the note by id as it is in the trash and hides the banner"
    )
    func undoRestoresByIDAndHides() async {
        let note = Note.fixture(
            title: "Escapada",
            blocks: [.text("Sin guardar")],
            color: .pink,
            category: .personal,
            isPinned: true,
            sequence: 7
        )
        let other = TrashedNote.fixture(.fixture(title: "Otra"))
        let repository = FakeNoteRepository(finishesStreams: true, trash: [other, .fixture(note)])
        // El aviso lleva otra versión: la que vuelve es la de la papelera, no la del aviso.
        let viewModel = await makeViewModelShowingBanner(
            of: .fixture(id: note.id, title: "Versión del aviso"), repository: repository)

        viewModel.send(.undoTapped)

        #expect(viewModel.state.banner == nil)
        await waitUntil { !repository.operations.isEmpty }
        #expect(repository.operations == [.restore(note.id)])
        #expect(repository.notes == [note])
        #expect(repository.trash == [other])
        #expect(repository.saveCallCount == 0)
        #expect(clock.sleeperCount == 0)
    }

    @Test("given no banner when undo tapped then nothing is restored")
    func undoWithoutBannerDoesNothing() async {
        let repository = FakeNoteRepository(finishesStreams: true)
        let viewModel = makeViewModel(repository: repository)

        viewModel.send(.undoTapped)
        await yieldMany()

        #expect(repository.restoreCalls.isEmpty)
        #expect(viewModel.state.banner == nil)
    }

    @Test(
        "given restore fails when undo tapped then the note stays in the trash and the restore failed banner hides after 5 seconds",
        arguments: [AppError.storageUnavailable, .notFound]
    )
    func restoreFailureShowsBannerThatExpires(error: AppError) async {
        let trashed = TrashedNote.fixture()
        let repository = FakeNoteRepository(finishesStreams: true, trash: [trashed], restoreFailure: error)
        let viewModel = await makeViewModelShowingBanner(of: trashed.note, repository: repository)

        viewModel.send(.undoTapped)
        await waitUntil { viewModel.state.banner == .restoreFailed }
        await waitForBannerTimeout()
        clock.advance(by: .milliseconds(4_900))
        await yieldMany()

        #expect(viewModel.state.banner == .restoreFailed)

        clock.advance(by: .milliseconds(100))
        await waitUntil { viewModel.state.banner == nil }

        #expect(viewModel.state.banner == nil)
        #expect(repository.restoreCalls == [trashed.id])
        #expect(repository.trash == [trashed])
        #expect(repository.notes.isEmpty)
    }

    @Test("given the note no longer exists when undo tapped then shows restore failed banner")
    func undoOfMissingNoteShowsRestoreFailed() async {
        let note = Note.fixture()
        let repository = FakeNoteRepository(finishesStreams: true)
        let viewModel = await makeViewModelShowingBanner(of: note, repository: repository)

        viewModel.send(.undoTapped)
        await waitUntil { viewModel.state.banner == .restoreFailed }

        #expect(viewModel.state.banner == .restoreFailed)
        #expect(repository.restoreCalls == [note.id])
        #expect(repository.notes.isEmpty)
    }

    @Test("given restore failed banner when undo tapped again then does not retry and the note stays in the trash")
    func restoreFailureIsNotRetried() async {
        let trashed = TrashedNote.fixture()
        let repository = FakeNoteRepository(
            finishesStreams: true, trash: [trashed], restoreFailure: .storageUnavailable)
        let viewModel = await makeViewModelShowingBanner(of: trashed.note, repository: repository)
        viewModel.send(.undoTapped)
        await waitUntil { viewModel.state.banner == .restoreFailed }

        viewModel.send(.undoTapped)
        await yieldMany()

        #expect(repository.restoreCalls == [trashed.id])
        #expect(repository.trash == [trashed])
        #expect(viewModel.state.banner == .restoreFailed)
    }

    // MARK: - VoiceOver (RF-12, RF-13)

    @Test("given VoiceOver on when banner shown then it never expires and after turning VoiceOver off it hides 5 seconds later")
    func voiceOverOnBeforeBannerKeepsItUntilTurnedOff() async {
        let note = Note.fixture()
        let viewModel = makeViewModel()
        viewModel.send(.voiceOverChanged(true))
        viewModel.send(.noteDeleted(NoteDeletion(note: note)))

        clock.advance(by: .seconds(3_600))
        await yieldMany()

        #expect(viewModel.state.banner == .deleted(note))
        #expect(clock.sleeperCount == 0)

        viewModel.send(.voiceOverChanged(false))
        await waitForBannerTimeout()
        clock.advance(by: .milliseconds(4_900))
        await yieldMany()

        #expect(viewModel.state.banner == .deleted(note))

        clock.advance(by: .milliseconds(100))
        await waitUntil { viewModel.state.banner == nil }

        #expect(viewModel.state.banner == nil)
    }

    @Test("given deleted banner counting down when VoiceOver turns on then the timeout is cancelled")
    func voiceOverOnWhileVisibleCancelsTimeout() async {
        let note = Note.fixture()
        let viewModel = makeViewModel()
        viewModel.send(.noteDeleted(NoteDeletion(note: note)))
        await waitForBannerTimeout()

        viewModel.send(.voiceOverChanged(true))
        await waitUntil { clock.sleeperCount == 0 }
        clock.advance(by: .seconds(3_600))
        await yieldMany()

        #expect(viewModel.state.banner == .deleted(note))
    }

    @Test("given no banner when VoiceOver changes then no timeout is scheduled and no banner appears")
    func voiceOverWithoutBannerDoesNothing() async {
        let viewModel = makeViewModel()

        viewModel.send(.voiceOverChanged(true))
        viewModel.send(.voiceOverChanged(false))
        await yieldMany()

        #expect(viewModel.state.banner == nil)
        #expect(clock.sleeperCount == 0)
    }

    // MARK: - Acciones que ocultan el aviso (spec 003, RF-20 a RF-23; spec 014, RF-11, RF-12)

    @Test(
        "given deleted banner visible when note tapped then hides banner, opens the note and the note stays in the trash"
    )
    func noteTappedHidesBanner() async {
        let trashed = TrashedNote.fixture()
        let repository = FakeNoteRepository(finishesStreams: true, trash: [trashed])
        let viewModel = await makeViewModelShowingBanner(of: trashed.note, repository: repository)
        let other = Note.fixture(title: "Otra")
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.noteTapped(other))

        #expect(viewModel.state.banner == nil)
        #expect(await effects.next() == .open(.note(other)))
        #expect(clock.sleeperCount == 0)

        await expectOnlyInTrash(trashed, in: repository, of: viewModel)
    }

    @Test(
        "given deleted banner visible when new note tapped then hides banner, opens new note and the note stays in the trash"
    )
    func newNoteTappedHidesBanner() async {
        let trashed = TrashedNote.fixture()
        let repository = FakeNoteRepository(finishesStreams: true, trash: [trashed])
        let viewModel = await makeViewModelShowingBanner(of: trashed.note, repository: repository)
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.newNoteTapped)

        #expect(viewModel.state.banner == nil)
        #expect(await effects.next() == .open(.newNote(category: nil)))
        #expect(clock.sleeperCount == 0)

        await expectOnlyInTrash(trashed, in: repository, of: viewModel)
    }

    @Test(
        "given deleted banner visible when settings tapped then hides banner, opens settings and the note stays in the trash"
    )
    func settingsTappedHidesBanner() async {
        let trashed = TrashedNote.fixture()
        let repository = FakeNoteRepository(finishesStreams: true, trash: [trashed])
        let viewModel = await makeViewModelShowingBanner(of: trashed.note, repository: repository)
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.settingsTapped)

        #expect(viewModel.state.banner == nil)
        #expect(await effects.next() == .open(.settings))
        #expect(clock.sleeperCount == 0)

        await expectOnlyInTrash(trashed, in: repository, of: viewModel)
    }

    @Test("given first effects subscription cancelled when resubscribing then settings tapped reaches the new stream")
    func settingsTappedSurvivesResubscription() async {
        let viewModel = makeViewModel()
        let first = viewModel.effects()
        let consumer = Task { for await _ in first {} }
        consumer.cancel()
        await consumer.value
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.settingsTapped)

        #expect(await effects.next() == .open(.settings))
    }

    @Test("given deleted banner visible when app moves to background then hides banner and the note stays in the trash")
    func movedToBackgroundHidesBanner() async {
        let trashed = TrashedNote.fixture()
        let repository = FakeNoteRepository(finishesStreams: true, trash: [trashed])
        let viewModel = await makeViewModelShowingBanner(of: trashed.note, repository: repository)

        viewModel.send(.movedToBackground)

        #expect(viewModel.state.banner == nil)
        #expect(clock.sleeperCount == 0)

        await expectOnlyInTrash(trashed, in: repository, of: viewModel)
    }

    // MARK: - Eliminación repetida

    @Test("given banner of a deletion already hidden when the same deletion is sent again then banner is not shown")
    func sameDeletionDoesNotShowBannerTwice() async {
        let deletion = NoteDeletion(note: .fixture())
        let viewModel = makeViewModel()
        viewModel.send(.noteDeleted(deletion))
        await waitForBannerTimeout()
        clock.advance(by: NoteListViewModel.bannerDuration)
        await waitUntil { viewModel.state.banner == nil }

        viewModel.send(.noteDeleted(deletion))
        await yieldMany()

        #expect(viewModel.state.banner == nil)
        #expect(clock.sleeperCount == 0)
    }

    @Test("given banner of a deletion already hidden when a new deletion is sent then banner is shown again")
    func newDeletionShowsBannerAgain() async {
        let note = Note.fixture()
        let viewModel = makeViewModel()
        viewModel.send(.noteDeleted(NoteDeletion(note: note)))
        viewModel.send(.movedToBackground)

        viewModel.send(.noteDeleted(NoteDeletion(note: note)))

        #expect(viewModel.state.banner == .deleted(note))
    }

    // MARK: - Estado vacío (RF-24, RF-26)

    @Test("given no notes stored when starting then state is empty")
    func noNotesShowsEmptyState() async {
        let viewModel = makeViewModel()

        await viewModel.start()

        #expect(viewModel.state.isEmpty)
    }

    @Test("given the only note was deleted when undo tapped then the note returns and state is no longer empty")
    func undoOnlyNoteLeavesEmptyState() async {
        let note = Note.fixture()
        let repository = FakeNoteRepository(trash: [.fixture(note)])
        let viewModel = makeViewModel(repository: repository)
        let observation = Task { await viewModel.start() }
        await waitUntil { viewModel.state.isEmpty }
        viewModel.send(.noteDeleted(NoteDeletion(note: note)))

        viewModel.send(.undoTapped)
        await waitUntil { viewModel.state.notes == [note] }

        #expect(viewModel.state.isEmpty == false)
        observation.cancel()
        await observation.value
    }

    // MARK: - Re-suscripción a efectos

    @Test("given effects resubscribed after a cancelled subscription when hiding intents sent then new stream receives effects and banner hides")
    func effectsSurviveResubscriptionWithBanner() async {
        let note = Note.fixture()
        let viewModel = makeViewModel()
        let firstStream = viewModel.effects()
        let firstConsumer = Task {
            var effects = firstStream.makeAsyncIterator()
            return await effects.next()
        }
        firstConsumer.cancel()
        #expect(await firstConsumer.value == nil)
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.noteDeleted(NoteDeletion(note: .fixture())))
        viewModel.send(.noteTapped(note))

        #expect(viewModel.state.banner == nil)
        #expect(await effects.next() == .open(.note(note)))

        viewModel.send(.noteDeleted(NoteDeletion(note: .fixture())))
        viewModel.send(.movedToBackground)
        viewModel.send(.noteDeleted(NoteDeletion(note: .fixture())))
        viewModel.send(.newNoteTapped)

        #expect(viewModel.state.banner == nil)
        #expect(await effects.next() == .open(.newNote(category: nil)))
    }
}
