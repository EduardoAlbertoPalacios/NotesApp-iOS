import Common
import Foundation

/// Activa o desactiva el guardado automático (spec 016, RF-3, RF-4). Si lanza, el valor elegido
/// sigue vigente hasta que se cierre la app (RF-7, ver `SettingsRepository`).
public struct SetAutosaveUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction(_ isEnabled: Bool) throws(AppError) {
        try settings.setAutosaveEnabled(isEnabled)
    }
}
