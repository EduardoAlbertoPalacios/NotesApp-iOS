import Foundation

/// Tema con el que arranca la app (spec 011, RF-24 a RF-28). Se llama una vez, antes de crear
/// ninguna ventana.
public struct ResolveThemeModeUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    /// - Parameter systemMode: modo claro u oscuro del dispositivo en este momento.
    /// - Returns: el tema guardado o, si no hay ninguno (o no se puede leer), `systemMode`, que
    ///   queda guardado como elección para que la app ya no siga al dispositivo (RF-25 a RF-27).
    public func callAsFunction(systemMode: ThemeMode) -> ThemeMode {
        if let saved = settings.themeMode {
            return saved
        }
        // Un fallo al guardar se descarta a propósito: el tema no lo eligió el usuario, así que no
        // hay aviso (RF-30 habla del tema elegido), y el repositorio lo deja vigente en memoria
        // durante la sesión, igual que con cualquier fallo de escritura.
        try? settings.setThemeMode(systemMode)
        return systemMode
    }
}
