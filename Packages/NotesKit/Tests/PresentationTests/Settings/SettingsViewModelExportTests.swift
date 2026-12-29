import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Fila "Exportar notas" y su aviso en "Ajustes" (spec 015, RF-1, RF-2, RF-32, RF-62; plan D-25).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SettingsViewModelExportTests {
    private let clock = ManualClock()

    private func makeViewModel() -> SettingsViewModel {
        let settings = FakeSettingsRepository()
        return SettingsViewModel(
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: settings),
            setDefaultNoteColor: SetDefaultNoteColorUseCase(settings: settings),
            getThemeMode: GetThemeModeUseCase(settings: settings),
            setThemeMode: SetThemeModeUseCase(settings: settings),
            observeThemeMode: ObserveThemeModeUseCase(settings: settings),
            getNotesViewMode: GetNotesViewModeUseCase(settings: settings),
            setNotesViewMode: SetNotesViewModeUseCase(settings: settings),
            observeNotesViewMode: ObserveNotesViewModeUseCase(settings: settings),
            getAutosave: GetAutosaveUseCase(settings: settings),
            setAutosave: SetAutosaveUseCase(settings: settings),
            observeAutosave: ObserveAutosaveUseCase(settings: settings),
            observeTrash: ObserveTrashUseCase(repository: FakeNoteRepository()),
            getTrashRetention: GetTrashRetentionUseCase(settings: settings),
            dateProvider: FixedDateProvider(),
            clock: clock,
            appVersion: "1.0"
        )
    }

    /// Entrega la exportación y espera a que empiece a contar el tiempo del aviso.
    private func finish(_ summary: NoteExportSummary, in viewModel: SettingsViewModel) async {
        viewModel.send(.exportFinished(summary))
        await waitUntil { clock.sleeperCount == 1 }
    }

    @Test("given settings when the export row is tapped then emits open export, also after subscribing again (RF-2)")
    func exportRowEmitsOpenExport() async {
        let viewModel = makeViewModel()
        _ = viewModel.effects()
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.exportRowTapped)

        #expect(await effects.next() == .openExport)
        #expect(viewModel.state.exportBanner == nil)
    }

    @Test(
        "given a finished export when received then the banner has its text (RF-32, RF-62)",
        arguments: [
            (1, false, "1 nota exportada"), (3, false, "3 notas exportadas"),
            (1, true, "1 nota exportada\nAlgunas imágenes no se pudieron incluir"),
            (3, true, "3 notas exportadas\nAlgunas imágenes no se pudieron incluir"),
        ])
    func banner(count: Int, hasMissingImages: Bool, expected: String) async throws {
        let viewModel = makeViewModel()
        let summary = NoteExportSummary(noteCount: count, hasMissingImages: hasMissingImages)

        await finish(summary, in: viewModel)

        #expect(viewModel.state.exportBanner == summary)
        #expect(ExportStrings.finished(try #require(viewModel.state.exportBanner)) == expected)
    }

    @Test("given the banner when five seconds pass then it hides, not before (D-25)")
    func bannerDuration() async {
        let viewModel = makeViewModel()
        await finish(NoteExportSummary(noteCount: 1, hasMissingImages: false), in: viewModel)

        clock.advance(by: .milliseconds(4_999))
        await yieldMany()
        #expect(viewModel.state.exportBanner != nil)

        clock.advance(by: .milliseconds(1))
        await waitUntil { viewModel.state.exportBanner == nil }
    }

    @Test("given a banner still visible when another export finishes then shows the new one for its own five seconds")
    func secondExportRestartsBanner() async {
        let viewModel = makeViewModel()
        let second = NoteExportSummary(noteCount: 2, hasMissingImages: true)
        await finish(NoteExportSummary(noteCount: 1, hasMissingImages: false), in: viewModel)
        clock.advance(by: .seconds(4))

        await finish(second, in: viewModel)
        clock.advance(by: .seconds(4))
        await yieldMany()

        #expect(viewModel.state.exportBanner == second)

        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.exportBanner == nil }
    }

    @Test("given two equal exports with different ids when the second finishes then it shows its own banner")
    func equalExportsWithDifferentID() async {
        let viewModel = makeViewModel()
        let first = NoteExportSummary(noteCount: 1, hasMissingImages: false)
        let second = NoteExportSummary(noteCount: 1, hasMissingImages: false)
        await finish(first, in: viewModel)
        #expect(viewModel.state.exportBanner == first)
        clock.advance(by: .seconds(5))
        await waitUntil { viewModel.state.exportBanner == nil }

        await finish(second, in: viewModel)

        #expect(viewModel.state.exportBanner == second)
    }

    @Test("given an export already shown when received again then neither extends nor repeats the banner")
    func sameExportTwice() async {
        let viewModel = makeViewModel()
        let summary = NoteExportSummary(noteCount: 1, hasMissingImages: false)
        await finish(summary, in: viewModel)
        clock.advance(by: .seconds(4))

        viewModel.send(.exportFinished(summary))
        await yieldMany()
        clock.advance(by: .seconds(1))
        await waitUntil { viewModel.state.exportBanner == nil }
        viewModel.send(.exportFinished(summary))
        await yieldMany()

        #expect(viewModel.state.exportBanner == nil)
        #expect(clock.sleeperCount == 0)
    }
}
