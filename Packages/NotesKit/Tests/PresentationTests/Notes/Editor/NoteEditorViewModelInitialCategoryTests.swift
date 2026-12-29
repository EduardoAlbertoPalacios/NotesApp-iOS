import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Nota nueva abierta con una categoría inicial desde un filtro de "Mis notas" (spec 009,
/// RF-26 a RF-31; plan D-7, D-8). El editor solo recibe la categoría: no sabe nada del filtro.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelInitialCategoryTests {
    private let clock = ManualClock()
    private let repository = FakeNoteRepository()
    /// Fecha que `SaveNoteUseCase` pone a lo que guarda; distinta de la apertura del editor (`Date.fixture`).
    private let savedAt = Date.fixture.addingTimeInterval(120)

    private func makeViewModel(category: NoteCategory?) -> NoteEditorViewModel {
        NoteEditorViewModel(
            destination: .newNote(category: category),
            saveNote: SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(savedAt)),
            deleteNote: DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(.fixture)),
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: FakeSettingsRepository()),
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

    /// Escribe `text` en el título una pulsación cada vez, con el cursor tras el carácter.
    private func typeInTitle(_ text: String, _ viewModel: NoteEditorViewModel) {
        viewModel.send(.fieldFocused(.title))
        for character in text {
            let title = viewModel.state.title as NSString
            let selection = viewModel.state.titleSelection ?? title.length..<title.length
            let typed = String(character)
            let result = title.replacingCharacters(in: NSRange(selection), with: typed)
            let cursor = selection.lowerBound + typed.utf16.count
            viewModel.send(.titleChanged(result, selection: cursor..<cursor))
        }
    }

    /// Escribe `text` en el contenido una pulsación cada vez, sustituyendo la selección.
    private func typeInContent(_ text: String, _ viewModel: NoteEditorViewModel) {
        viewModel.send(.fieldFocused(.content))
        if viewModel.state.selection == nil {
            let length = (viewModel.state.content.text.plainText as NSString).length
            viewModel.send(.selectionChanged(length..<length))
        }
        for character in text {
            guard let selection = viewModel.state.selection else {
                Issue.record("El contenido no tiene el cursor")
                return
            }
            let typed = String(character)
            let plain = viewModel.state.content.text.plainText as NSString
            let result = plain.replacingCharacters(in: NSRange(selection), with: typed)
            let cursor = selection.lowerBound + typed.utf16.count
            viewModel.send(.contentChanged(plainText: result, selection: cursor..<cursor))
        }
    }

    // MARK: - Estado inicial (RF-26 a RF-28)

    @Test(
        "given new note opened with an initial category when the editor starts then shows that category and nothing to undo",
        arguments: [NoteCategory.work, .personal, nil])
    func startsWithInitialCategory(category: NoteCategory?) {
        let viewModel = makeViewModel(category: category)

        #expect(viewModel.state.category == category)
        #expect(viewModel.state.title.isEmpty)
        #expect(viewModel.state.isContentEmpty)
        #expect(viewModel.state.saveStatus == .idle)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given new note opened with work when a title is typed and back tapped then saves it with work")
    func savesWithInitialCategory() async throws {
        let viewModel = makeViewModel(category: .work)
        var effects = viewModel.effects().makeAsyncIterator()
        typeInTitle("Compras", viewModel)

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        let saved = try #require(repository.notes.first)
        #expect(repository.notes.count == 1)
        #expect(saved.title == "Compras")
        #expect(saved.category == .work)
    }

    // MARK: - Cambiar la categoría (RF-29)

    @Test(
        "given new note opened with work when personal is tapped and back tapped then saves it with personal (RF-29)")
    func changingInitialCategorySavesNewOne() async throws {
        let viewModel = makeViewModel(category: .work)
        var effects = viewModel.effects().makeAsyncIterator()
        typeInTitle("Compras", viewModel)

        viewModel.send(.categoryTapped(.personal))
        let categoryAfterTap = viewModel.state.category
        viewModel.send(.backTapped)

        #expect(categoryAfterTap == .personal)
        #expect(await effects.next() == .close)
        let saved = try #require(repository.notes.first)
        #expect(repository.notes.count == 1)
        #expect(saved.category == .personal)
    }

    @Test("given new note opened with work when personal is tapped then autosave saves it with personal (RF-29)")
    func changingInitialCategoryIsAutosaved() async throws {
        let viewModel = makeViewModel(category: .work)
        typeInTitle("Compras", viewModel)
        viewModel.send(.categoryTapped(.personal))
        // El guardado automático y el cierre del paso de escritura duran 1 s cada uno.
        await waitUntil { clock.sleeperCount == 2 }

        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }

        let saved = try #require(repository.notes.first)
        #expect(repository.saveCallCount == 1)
        #expect(saved.category == .personal)
    }

    // MARK: - Deshacer (RF-30)

    @Test(
        "given new note opened with personal and text typed in title and content when every step is undone then keeps personal (RF-30)"
    )
    func undoingEverythingKeepsInitialCategory() async throws {
        let viewModel = makeViewModel(category: .personal)
        typeInTitle("Compras", viewModel)
        // Deja pasar 1 s: se guarda la nota y se cierra el paso de escritura del título.
        await waitUntil { clock.sleeperCount == 2 }
        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.saveStatus == .saved }
        let firstSave = try #require(repository.notes.first)
        typeInContent("Leche", viewModel)
        let canUndoAfterTyping = viewModel.state.canUndo

        var undoCount = 0
        while viewModel.state.canUndo, undoCount < 10 {
            viewModel.send(.undoRequested)
            undoCount += 1
        }

        #expect(canUndoAfterTyping)
        #expect(firstSave.category == .personal)
        #expect(undoCount >= 2)
        #expect(viewModel.state.canUndo == false)
        #expect(viewModel.state.title.isEmpty)
        #expect(viewModel.state.isContentEmpty)
        #expect(viewModel.state.category == .personal)
    }

    // MARK: - Descartar (RF-31)

    @Test(
        "given new note opened with an initial category and no title or content when back tapped then closes without saving (RF-31)",
        arguments: [NoteCategory.work, .personal])
    func emptyNewNoteWithCategoryIsDiscarded(category: NoteCategory) async {
        let viewModel = makeViewModel(category: category)
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(repository.saveCallCount == 0)
        #expect(repository.nextSequenceCallCount == 0)
        #expect(repository.notes.isEmpty)
    }

    @Test(
        "given new note opened with work and no title or content when delete tapped then closes without deleted effect (RF-31)"
    )
    func deletingEmptyNewNoteWithCategoryCloses() async {
        let viewModel = makeViewModel(category: .work)
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.deleteTapped)

        #expect(await effects.next() == .close)
        #expect(repository.saveCallCount == 0)
        #expect(repository.deletedIDs.isEmpty)
        #expect(repository.moveToTrashCalls.isEmpty)
    }
}
