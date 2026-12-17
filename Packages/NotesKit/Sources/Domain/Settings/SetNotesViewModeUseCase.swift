import Common
import Foundation

/// Establece la vista que elige el usuario (spec 012, RF-3, RF-11, RF-39). Si lanza, la vista
/// sigue vigente hasta que se cierre la app (RF-43, ver `SettingsRepository`).
public struct SetNotesViewModeUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction(_ mode: NotesViewMode) throws(AppError) {
        try settings.setNotesViewMode(mode)
    }
}
