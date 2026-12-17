import Foundation

/// Vista vigente de "Mis notas" y sus cambios (spec 012, RF-7, RF-14). Lo usan "Mis notas" y
/// "Ajustes", para que siempre coincidan.
public struct ObserveNotesViewModeUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    /// Un stream nuevo en cada llamada: emite la vista vigente ("Cuadrícula" si no hay ninguna) y
    /// después cada vista que se fije. Termina cuando se cancela la tarea que lo consume.
    public func callAsFunction() -> AsyncStream<NotesViewMode> {
        // Primero la suscripción y después la lectura: así no se pierde un cambio entre las dos.
        let updates = settings.notesViewModeUpdates()
        let current = settings.notesViewMode ?? GetNotesViewModeUseCase.fallback
        return AsyncStream { continuation in
            continuation.yield(current)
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
