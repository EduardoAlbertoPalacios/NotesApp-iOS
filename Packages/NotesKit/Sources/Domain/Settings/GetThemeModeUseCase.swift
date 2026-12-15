import Foundation

/// Tema vigente de la app (spec 011, RF-2, RF-5).
public struct GetThemeModeUseCase: Sendable {
    /// Solo se usa si el tema nunca se resolvió, lo que no pasa después del arranque
    /// (`ResolveThemeModeUseCase`).
    public static let fallback = ThemeMode.light

    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction() -> ThemeMode {
        settings.themeMode ?? Self.fallback
    }
}
