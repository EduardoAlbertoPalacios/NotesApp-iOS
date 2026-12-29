import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// `ExportViewModel` con sus casos de uso reales sobre los fakes.
@MainActor
struct ExportHarness {
    let repository: FakeNoteRepository
    let exporter: FakeNoteExporter
    let clock = ManualClock()
    let viewModel: ExportViewModel

    init(
        notes: [Note] = [],
        repository: FakeNoteRepository? = nil,
        outcome: FakeNoteExporter.Outcome = .export(hasMissingImages: false),
        now: Date = .fixture,
        calendar: Calendar = .fixtureUTC,
        hourCycle: Locale.HourCycle = .zeroToTwentyThree
    ) {
        let repository = repository ?? FakeNoteRepository(notes: notes)
        let exporter = FakeNoteExporter(outcome: outcome)
        self.repository = repository
        self.exporter = exporter
        viewModel = ExportViewModel(
            observeNotes: ObserveNotesUseCase(repository: repository),
            prepareExport: PrepareNoteExportUseCase(exporter: exporter),
            discardExport: DiscardNoteExportUseCase(exporter: exporter),
            dateProvider: FixedDateProvider(now),
            dateFormatter: NoteDateFormatter(calendar: calendar, locale: .spanish(hourCycle: hourCycle)),
            clock: clock
        )
    }

    var state: ExportState { viewModel.state }

    /// Empieza a observar y espera la primera lectura. Quien llama cancela la tarea.
    func start() async -> Task<Void, Never> {
        let viewModel = viewModel
        let task = Task { await viewModel.start() }
        await waitUntil { !viewModel.state.isLoading }
        return task
    }

    /// Selecciona todas y toca "Exportar"; el exportador queda retenido a medias.
    func beginHeldExport() async {
        exporter.hold()
        viewModel.send(.toggleAllTapped)
        viewModel.send(.exportTapped)
        await waitUntil { exporter.heldCount == 1 }
    }

    /// Selecciona todas, toca "Exportar" y espera a que se abra el selector del sistema.
    func exportUntilSaving() async throws -> NoteExport {
        viewModel.send(.toggleAllTapped)
        viewModel.send(.exportTapped)
        await waitUntil { state.phase != .preparing }
        guard case .saving(let export) = state.phase else {
            throw UnexpectedPhase()
        }
        return export
    }

    /// Selecciona todas, toca "Exportar" con un exportador que falla y espera el aviso.
    func exportUntilFailure() async {
        viewModel.send(.toggleAllTapped)
        viewModel.send(.exportTapped)
        await waitUntil { state.isFailureBannerVisible }
        await waitUntil { clock.sleeperCount == 1 }
    }

    /// Cierra `stream` pidiendo uno nuevo y devuelve todos los efectos que recibió.
    func received(from stream: AsyncStream<ExportEffect>) async -> [ExportEffect] {
        _ = viewModel.effects()
        var effects: [ExportEffect] = []
        for await effect in stream { effects.append(effect) }
        return effects
    }

    private struct UnexpectedPhase: Error {}
}
