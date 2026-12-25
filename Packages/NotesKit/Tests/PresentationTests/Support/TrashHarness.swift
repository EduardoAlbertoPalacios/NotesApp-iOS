import Domain
import Foundation
import Testing

@testable import Presentation

/// `TrashViewModel` con sus casos de uso reales sobre los fakes.
@MainActor
struct TrashHarness {
    let repository: FakeNoteRepository
    let images: FakeNoteImageRepository
    let settings: FakeSettingsRepository
    let date = MutableDateProvider(.trashNow)
    let clock = ManualClock()
    let viewModel: TrashViewModel

    init(
        trash: [TrashedNote] = [],
        repository: FakeNoteRepository? = nil,
        settings: FakeSettingsRepository = FakeSettingsRepository()
    ) {
        let repository = repository ?? FakeNoteRepository(trash: trash)
        let imageIDs = trash.reduce(into: Set<NoteImageID>()) { $0.formUnion($1.note.imageIDs) }
        let images = FakeNoteImageRepository(
            images: Dictionary(uniqueKeysWithValues: imageIDs.map { ($0, Data.imageFixture) }))
        self.repository = repository
        self.images = images
        self.settings = settings
        viewModel = TrashViewModel(
            observeTrash: ObserveTrashUseCase(repository: repository),
            restoreNote: RestoreNoteUseCase(repository: repository),
            deleteTrashedNotes: DeleteTrashedNotesUseCase(notes: repository, images: images),
            getRetention: GetTrashRetentionUseCase(settings: settings),
            setRetention: SetTrashRetentionUseCase(settings: settings),
            dateProvider: date,
            clock: clock
        )
    }

    var state: TrashState { viewModel.state }
    var titles: [String] { state.items.map(\.trashed.note.title) }

    /// Empieza a observar y espera la primera lectura. Quien llama cancela la tarea.
    func start() async -> Task<Void, Never> {
        let viewModel = viewModel
        let task = Task { await viewModel.start() }
        await waitUntil { !viewModel.state.isLoading }
        return task
    }

    /// Abre la hoja de acciones de la nota y toca "Restaurar"; la hoja termina de cerrarse.
    func restore(_ note: TrashedNote) {
        viewModel.send(.noteTapped(note))
        viewModel.send(.restoreTapped)
        viewModel.send(.sheetClosed)
    }

    /// Llega hasta la confirmación de "Eliminar definitivamente".
    func askToDelete(_ note: TrashedNote) {
        viewModel.send(.noteTapped(note))
        viewModel.send(.deleteTapped)
        viewModel.send(.sheetClosed)
    }

    /// Elige un plazo en su hoja; la hoja termina de cerrarse.
    func choose(_ retention: TrashRetention) {
        viewModel.send(.retentionButtonTapped)
        viewModel.send(.retentionOptionTapped(retention))
        viewModel.send(.sheetClosed)
    }

    /// Cierra `stream` pidiendo uno nuevo y devuelve los efectos que recibió.
    func drain(_ stream: AsyncStream<TrashEffect>) async -> [TrashEffect] {
        _ = viewModel.effects()
        var received: [TrashEffect] = []
        for await effect in stream { received.append(effect) }
        return received
    }
}
