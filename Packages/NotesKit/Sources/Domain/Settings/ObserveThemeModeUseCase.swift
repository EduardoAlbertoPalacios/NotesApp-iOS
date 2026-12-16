import Foundation

/// Tema vigente y sus cambios (spec 011, RF-9, RF-14 a RF-16). Lo usan la raíz de cada ventana
/// para aplicarlo y "Ajustes" para mostrarlo en la fila "Tema".
public struct ObserveThemeModeUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    /// Un stream nuevo en cada llamada: emite el tema vigente (si ya hay uno) y después cada
    /// tema que se fije. Termina cuando se cancela la tarea que lo consume.
    public func callAsFunction() -> AsyncStream<ThemeMode> {
        // Primero la suscripción y después la lectura: así no se pierde un cambio entre las dos.
        let updates = settings.themeModeUpdates()
        let current = settings.themeMode
        return AsyncStream { continuation in
            if let current {
                continuation.yield(current)
            }
            let forwarding = Task {
                for await mode in updates {
                    continuation.yield(mode)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in forwarding.cancel() }
        }
    }
}
