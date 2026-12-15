import Common
import Foundation

/// Establece el tema que elige el usuario (spec 011, RF-9, RF-23). Si lanza, el tema sigue
/// vigente hasta que se cierre la app (RF-29, ver `SettingsRepository`).
public struct SetThemeModeUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction(_ mode: ThemeMode) throws(AppError) {
        try settings.setThemeMode(mode)
    }
}
