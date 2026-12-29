import Foundation

/// Si el guardado automático está activado (spec 016, RF-2, RF-5, RF-6).
public struct GetAutosaveUseCase: Sendable {
    /// Sin valor guardado, o si no se puede leer: activado (RF-5, RF-6).
    static let fallback = true

    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction() -> Bool {
        settings.isAutosaveEnabled ?? Self.fallback
    }
}
