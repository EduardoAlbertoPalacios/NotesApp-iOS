import Common
import Foundation

/// Establece el color predeterminado de las notas nuevas (spec 005, RF-42, RF-53, RF-58).
/// Si lanza, el color sigue vigente hasta que se cierre la app (ver `SettingsRepository`).
public struct SetDefaultNoteColorUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction(_ color: NoteColor) throws(AppError) {
        try settings.setDefaultNoteColor(color)
    }
}
