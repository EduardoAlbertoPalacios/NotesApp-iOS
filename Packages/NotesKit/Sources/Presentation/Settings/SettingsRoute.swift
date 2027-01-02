import Common
import Domain
import SwiftUI

/// Pantalla "Ajustes" (spec 005). Es lo único público de la feature.
public struct SettingsRoute: View {
    @State private var viewModel: SettingsViewModel
    private let finishedExport: NoteExportSummary?
    private let onOpenTrash: @MainActor () -> Void
    private let onOpenExport: @MainActor () -> Void
    private let onOpenHelp: @MainActor () -> Void
    private let onClose: @MainActor () -> Void

    /// - Parameters:
    ///   - appVersion: versión instalada de la app, para el pie (RF-8). La lee `NotesApp` (D-14).
    ///   - finishedExport: última exportación terminada, para su aviso (spec 015, RF-32).
    ///   - onOpenTrash: abre la papelera (spec 014, RF-20).
    ///   - onOpenExport: abre "Exportar notas" (spec 015, RF-2).
    ///   - onOpenHelp: abre "Ayuda y comentarios" (spec 017, RF-2).
    ///   - onClose: vuelve a "Mis notas" (RF-2).
    public init(
        getDefaultNoteColor: GetDefaultNoteColorUseCase,
        setDefaultNoteColor: SetDefaultNoteColorUseCase,
        getThemeMode: GetThemeModeUseCase,
        setThemeMode: SetThemeModeUseCase,
        observeThemeMode: ObserveThemeModeUseCase,
        getNotesViewMode: GetNotesViewModeUseCase,
        setNotesViewMode: SetNotesViewModeUseCase,
        observeNotesViewMode: ObserveNotesViewModeUseCase,
        getAutosave: GetAutosaveUseCase,
        setAutosave: SetAutosaveUseCase,
        observeAutosave: ObserveAutosaveUseCase,
        observeTrash: ObserveTrashUseCase,
        getTrashRetention: GetTrashRetentionUseCase,
        dateProvider: any DateProvider = SystemDateProvider(),
        clock: any Clock<Duration> = ContinuousClock(),
        appVersion: String,
        finishedExport: NoteExportSummary? = nil,
        onOpenTrash: @escaping @MainActor () -> Void,
        onOpenExport: @escaping @MainActor () -> Void,
        onOpenHelp: @escaping @MainActor () -> Void,
        onClose: @escaping @MainActor () -> Void
    ) {
        _viewModel = State(
            initialValue: SettingsViewModel(
                getDefaultNoteColor: getDefaultNoteColor,
                setDefaultNoteColor: setDefaultNoteColor,
                getThemeMode: getThemeMode,
                setThemeMode: setThemeMode,
                observeThemeMode: observeThemeMode,
                getNotesViewMode: getNotesViewMode,
                setNotesViewMode: setNotesViewMode,
                observeNotesViewMode: observeNotesViewMode,
                getAutosave: getAutosave,
                setAutosave: setAutosave,
                observeAutosave: observeAutosave,
                observeTrash: observeTrash,
                getTrashRetention: getTrashRetention,
                dateProvider: dateProvider,
                clock: clock,
                appVersion: appVersion
            )
        )
        self.finishedExport = finishedExport
        self.onOpenTrash = onOpenTrash
        self.onOpenExport = onOpenExport
        self.onOpenHelp = onOpenHelp
        self.onClose = onClose
    }

    public var body: some View {
        SettingsScreen(state: viewModel.state, onIntent: { viewModel.send($0) })
            // Cabecera propia con ← (Figma 40:1211); el gesto de volver del sistema sigue activo.
            .toolbar(.hidden, for: .navigationBar)
            // Sin `initial`: una exportación anterior no repite su aviso al volver a entrar en "Ajustes".
            .onChange(of: finishedExport) { _, summary in
                if let summary { viewModel.send(.exportFinished(summary)) }
            }
            .task {
                for await effect in viewModel.effects() {
                    switch effect {
                    case .close:
                        onClose()
                    case .openTrash:
                        onOpenTrash()
                    case .openExport:
                        onOpenExport()
                    case .openHelp:
                        onOpenHelp()
                    }
                }
            }
            .task { await viewModel.observeTheme() }
            .task { await viewModel.observeNotesView() }
            .task { await viewModel.observeAutosaveSetting() }
            .task { await viewModel.observeTrashCount() }
    }
}
