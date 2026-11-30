import Foundation

/// Color con el que se crean las notas nuevas (spec 005, RF-50 y RF-54 a RF-57).
public struct GetDefaultNoteColorUseCase: Sendable {
    /// Predeterminado cuando no hay ninguno guardado o no se puede leer: Cielo (RF-56, RF-57).
    public static let fallback = NoteColor.aqua

    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction() -> NoteColor {
        settings.defaultNoteColor ?? Self.fallback
    }
}
