import Foundation

/// Vista vigente de "Mis notas" (spec 012, RF-2, RF-7, RF-40 a RF-42).
public struct GetNotesViewModeUseCase: Sendable {
    /// Sin vista guardada, o si no se puede leer: "Cuadrícula" (RF-41, RF-42).
    static let fallback = NotesViewMode.grid

    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction() -> NotesViewMode {
        settings.notesViewMode ?? Self.fallback
    }
}
