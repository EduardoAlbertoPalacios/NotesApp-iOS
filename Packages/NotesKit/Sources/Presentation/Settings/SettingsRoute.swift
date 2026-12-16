import Domain
import SwiftUI

/// Pantalla "Ajustes" (spec 005). Es lo único público de la feature.
public struct SettingsRoute: View {
    @State private var viewModel: SettingsViewModel
    private let onClose: @MainActor () -> Void

    /// - Parameters:
    ///   - appVersion: versión instalada de la app, para el pie (RF-8). La lee `NotesApp` (D-14).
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
        appVersion: String,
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
                appVersion: appVersion
            )
        )
        self.onClose = onClose
    }

    public var body: some View {
        SettingsScreen(state: viewModel.state, onIntent: { viewModel.send($0) })
            // Cabecera propia con ← (Figma 40:1211); el gesto de volver del sistema sigue activo.
            .toolbar(.hidden, for: .navigationBar)
            .task {
                for await effect in viewModel.effects() {
                    switch effect {
                    case .close:
                        onClose()
                    }
                }
            }
            .task { await viewModel.observeTheme() }
            .task { await viewModel.observeNotesView() }
    }
}
