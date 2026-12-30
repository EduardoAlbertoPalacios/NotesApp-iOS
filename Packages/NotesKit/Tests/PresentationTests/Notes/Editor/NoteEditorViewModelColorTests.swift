import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Color de la nota en el editor: predeterminado de una nota nueva y hoja "Color de la nota"
/// (spec 005, RF-28 a RF-31, RF-37 a RF-41, RF-43 a RF-52).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelColorTests {
    private let clock = ManualClock()
    private let repository = FakeNoteRepository()
    /// Fecha que `SaveNoteUseCase` pone a lo que guarda; distinta de la apertura del editor (`Date.fixture`).
    private let savedAt = Date.fixture.addingTimeInterval(120)

    private func makeViewModel(
        _ destination: NoteEditorTarget = .newNote(category: nil),
        settings: FakeSettingsRepository = FakeSettingsRepository()
    ) -> NoteEditorViewModel {
        NoteEditorViewModel(
            destination: destination,
            saveNote: SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(savedAt)),
            deleteNote: DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(.fixture)),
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

    /// Abre la hoja, marca `color` y lo aplica.
    private func apply(_ color: NoteColor, in viewModel: NoteEditorViewModel) {
        viewModel.send(.colorButtonTapped)
        viewModel.send(.colorOptionTapped(color))
        viewModel.send(.applyColorTapped)
    }

    // MARK: - Color inicial (RF-50, RF-51)

    @Test("given a stored default color when opening a new note then the note uses that color")
    func newNoteUsesStoredDefault() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(defaultNoteColor: .lavender))

        #expect(viewModel.state.color == .lavender)
        #expect(viewModel.state.colorSheet == nil)
    }

    @Test("given no stored default color when opening a new note then the note uses sky")
    func newNoteWithoutDefaultUsesSky() {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(defaultNoteColor: nil))

        #expect(viewModel.state.color == .aqua)
    }

    @Test("given a stored default color when opening an existing note then the note keeps its own color")
    func existingNoteKeepsItsColor() {
        let viewModel = makeViewModel(
            .note(.fixture(color: .peach)),
            settings: FakeSettingsRepository(defaultNoteColor: .lavender)
        )

        #expect(viewModel.state.color == .peach)
    }

    // MARK: - Hoja (RF-28 a RF-31, RF-37 a RF-41)

    @Test("given an existing note when color button tapped then the sheet opens marking the note color")
    func colorButtonOpensSheetWithCurrentColor() {
        let viewModel = makeViewModel(.note(.fixture(color: .mint)))

        viewModel.send(.colorButtonTapped)

        #expect(viewModel.state.colorSheet == NoteColorSheetState(selected: .mint))
    }

    @Test("given the sheet open when options tapped then only the marked option changes and nothing is saved")
    func optionTappedOnlyMarksOption() async {
        let note = Note.fixture(color: .mint)
        let viewModel = makeViewModel(.note(note))
        viewModel.send(.colorButtonTapped)

        viewModel.send(.colorOptionTapped(.pink))
        viewModel.send(.colorOptionTapped(.sand))
        await yieldMany()

        #expect(viewModel.state.colorSheet == NoteColorSheetState(selected: .sand))
        #expect(viewModel.state.color == .mint)
        #expect(viewModel.state.saveStatus == .saved)
        #expect(clock.sleeperCount == 0)
    }

    @Test("given the sheet closed when an option is tapped then the sheet stays closed")
    func optionTappedWithoutSheetDoesNothing() {
        let viewModel = makeViewModel(.note(.fixture(color: .mint)))
        let initial = viewModel.state

        viewModel.send(.colorOptionTapped(.pink))

        #expect(viewModel.state == initial)
    }

    @Test("given another option marked when the sheet is dismissed then it closes without changing the color or saving")
    func dismissClosesWithoutChanges() async {
        let viewModel = makeViewModel(.note(.fixture(color: .mint)))
        viewModel.send(.colorButtonTapped)
        viewModel.send(.colorOptionTapped(.pink))

        viewModel.send(.colorSheetDismissed)
        await yieldMany()

        #expect(viewModel.state.colorSheet == nil)
        #expect(viewModel.state.color == .mint)
        #expect(clock.sleeperCount == 0)
        #expect(repository.saveCallCount == 0)
    }

    @Test("given the sheet dismissed with another option marked when reopened then it marks the current color")
    func reopenMarksCurrentColor() {
        let viewModel = makeViewModel(.note(.fixture(color: .mint)))
        viewModel.send(.colorButtonTapped)
        viewModel.send(.colorOptionTapped(.pink))
        viewModel.send(.colorSheetDismissed)

        viewModel.send(.colorButtonTapped)

        #expect(viewModel.state.colorSheet == NoteColorSheetState(selected: .mint))
    }

    @Test("given the sheet closed when apply tapped then nothing changes and no save is scheduled")
    func applyWithoutSheetDoesNothing() async {
        let viewModel = makeViewModel(.note(.fixture(color: .mint)))
        let initial = viewModel.state

        viewModel.send(.applyColorTapped)
        await yieldMany()

        #expect(viewModel.state == initial)
        #expect(clock.sleeperCount == 0)
    }

    // MARK: - Aplicar (RF-43 a RF-49)

    @Test("given another color marked when apply tapped then the sheet closes and the note shows that color")
    func applyOtherColorUpdatesState() async {
        let viewModel = makeViewModel(.note(.fixture(color: .mint)))

        apply(.sand, in: viewModel)

        #expect(viewModel.state.colorSheet == nil)
        #expect(viewModel.state.color == .sand)
        #expect(viewModel.state.saveStatus == .idle)
        await waitUntil { clock.sleeperCount == 1 }
    }

    @Test("given another color applied when one second passes then saves the note with that color and updates the header date")
    func applyOtherColorSavesAfterOneSecond() async throws {
        let note = Note.fixture(title: "Ideas sueltas", color: .mint)
        let viewModel = makeViewModel(.note(note))
        apply(.sand, in: viewModel)
        await waitUntil { clock.sleeperCount == 1 }

        clock.advance(by: .milliseconds(999))
        await yieldMany()
        #expect(repository.saveCallCount == 0)

        clock.advance(by: .milliseconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }

        let saved = try #require(repository.notes.first)
        #expect(repository.saveCallCount == 1)
        #expect(saved.id == note.id)
        #expect(saved.color == .sand)
        #expect(saved.updatedAt == savedAt)
        #expect(viewModel.state.headerDate == savedAt)
    }

    @Test("given the current color marked when apply tapped then the sheet closes and no save is scheduled")
    func applySameColorOnlyCloses() async {
        let note = Note.fixture(color: .mint)
        let viewModel = makeViewModel(.note(note))
        viewModel.send(.colorButtonTapped)
        viewModel.send(.colorOptionTapped(.pink))
        viewModel.send(.colorOptionTapped(.mint))

        viewModel.send(.applyColorTapped)
        await yieldMany()

        #expect(viewModel.state.colorSheet == nil)
        #expect(viewModel.state.color == .mint)
        #expect(viewModel.state.saveStatus == .saved)
        #expect(viewModel.state.headerDate == note.updatedAt)
        #expect(clock.sleeperCount == 0)
        #expect(repository.saveCallCount == 0)
    }

    @Test("given save fails when another color is applied then the color is kept and status is failed")
    func failedSaveKeepsAppliedColor() async {
        repository.failSaves(with: .storageUnavailable)
        let viewModel = makeViewModel(.note(.fixture(color: .mint)))
        apply(.lavender, in: viewModel)
        await waitUntil { clock.sleeperCount == 1 }

        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .failed }

        #expect(viewModel.state.color == .lavender)
        #expect(repository.notes.isEmpty)
    }

    @Test("given another color applied when back tapped before one second then saves the color and closes")
    func backAfterApplySavesColor() async throws {
        let note = Note.fixture(color: .mint)
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        apply(.pink, in: viewModel)

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        let saved = try #require(repository.notes.first)
        #expect(repository.saveCallCount == 1)
        #expect(saved.id == note.id)
        #expect(saved.color == .pink)
    }

    @Test(
        "given another color applied and not saved yet when delete tapped then the note enters the trash with that color"
    )
    func deleteAfterApplyKeepsColor() async {
        let note = Note.fixture(color: .mint, sequence: 3)
        let viewModel = makeViewModel(.note(note))
        var effects = viewModel.effects().makeAsyncIterator()
        apply(.pink, in: viewModel)

        viewModel.send(.deleteTapped)

        let expected = Note.fixture(id: note.id, color: .pink, sequence: 3)
        #expect(await effects.next() == .deleted(expected))
        #expect(repository.trash.map(\.note) == [expected])
        #expect(repository.saveCallCount == 0)
    }

    @Test("given a new note with the default color when typing and saving then the note is created with that color")
    func newNoteSavedWithDefaultColor() async throws {
        let viewModel = makeViewModel(settings: FakeSettingsRepository(defaultNoteColor: .plain))
        viewModel.send(.titleChanged("Compras"))
        // El guardado y el cierre del paso de deshacer (spec 008, D-5).
        await waitUntil { clock.sleeperCount == 2 }

        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }

        let saved = try #require(repository.notes.first)
        #expect(saved.color == .plain)
    }

    @Test("given an empty new note when only a color is applied then nothing is saved after one second or on back")
    func emptyNewNoteWithColorIsNotSaved() async {
        let viewModel = makeViewModel()
        var effects = viewModel.effects().makeAsyncIterator()
        apply(.yellow, in: viewModel)
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: .seconds(1))
        await yieldMany()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(repository.saveCallCount == 0)
        #expect(repository.nextSequenceCallCount == 0)
        #expect(repository.notes.isEmpty)
    }
}
