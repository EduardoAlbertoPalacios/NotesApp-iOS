import Common
import Foundation

/// Ajustes que afectan reglas de negocio.
public protocol SettingsRepository: Sendable {
    /// `true` cuando las notas de ejemplo ya se guardaron alguna vez.
    var hasSeededSampleNotes: Bool { get }

    func markSampleNotesSeeded()

    /// Color predeterminado de las notas nuevas, o `nil` si no hay ninguno guardado
    /// o el guardado no se puede leer (spec 005, RF-54 a RF-57).
    var defaultNoteColor: NoteColor? { get }

    /// Establece el color predeterminado. El color queda vigente durante la sesión aunque no se
    /// pueda guardar en el dispositivo; en ese caso lanza el error después de fijarlo (spec 005, RF-58).
    func setDefaultNoteColor(_ color: NoteColor) throws(AppError)

    /// Tema de la app, o `nil` si no hay ninguno guardado o el guardado no se puede leer
    /// (spec 011, RF-24, RF-25, RF-28).
    var themeMode: ThemeMode? { get }

    /// Establece el tema. Queda vigente durante la sesión y se avisa a los suscriptores de
    /// `themeModeUpdates()` aunque no se pueda guardar en el dispositivo; en ese caso lanza el
    /// error después de fijarlo (spec 011, RF-29).
    func setThemeMode(_ mode: ThemeMode) throws(AppError)

    /// Un stream nuevo en cada llamada que emite cada tema fijado con `setThemeMode(_:)` después
    /// de suscribirse (no el vigente). Termina cuando se cancela la tarea que lo consume.
    func themeModeUpdates() -> AsyncStream<ThemeMode>
}
