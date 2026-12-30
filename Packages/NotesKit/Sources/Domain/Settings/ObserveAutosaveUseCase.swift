import Foundation

/// Estado vigente del guardado automático y sus cambios (spec 016, RF-2), para que "Ajustes" lo
/// muestre bien aunque cambie en otra ventana.
public struct ObserveAutosaveUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    /// Un stream nuevo en cada llamada: emite el estado vigente (activado si no hay ninguno) y
    /// después cada cambio. Termina cuando se cancela la tarea que lo consume.
    public func callAsFunction() -> AsyncStream<Bool> {
        // Primero la suscripción y después la lectura: así no se pierde un cambio entre las dos.
        let updates = settings.autosaveUpdates()
        let current = settings.isAutosaveEnabled ?? GetAutosaveUseCase.fallback
        return AsyncStream { continuation in
            continuation.yield(current)
            let forwarding = Task {
                for await isEnabled in updates {
                    continuation.yield(isEnabled)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in forwarding.cancel() }
        }
    }
}
