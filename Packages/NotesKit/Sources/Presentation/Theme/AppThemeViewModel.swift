import Domain
import Observation

/// Tema de una ventana de la app (spec 011, plan D-7). Empieza con el tema resuelto al arrancar y
/// sigue cada cambio, venga de "Ajustes" de esta ventana o de otra.
@MainActor
@Observable
final class AppThemeViewModel {
    private(set) var theme: ThemeMode

    private let observeThemeMode: ObserveThemeModeUseCase

    init(initialTheme: ThemeMode, observeThemeMode: ObserveThemeModeUseCase) {
        theme = initialTheme
        self.observeThemeMode = observeThemeMode
    }

    /// Se llama desde `.task`: termina al cancelarse, y cada arranque pide un stream nuevo.
    func observe() async {
        for await mode in observeThemeMode() where mode != theme {
            theme = mode
        }
    }
}
