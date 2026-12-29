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

    /// Vista de "Mis notas", o `nil` si no hay ninguna guardada o la guardada no se puede leer
    /// (spec 012, RF-40 a RF-42).
    var notesViewMode: NotesViewMode? { get }

    /// Establece la vista. Queda vigente durante la sesión y se avisa a los suscriptores de
    /// `notesViewModeUpdates()` aunque no se pueda guardar en el dispositivo; en ese caso lanza el
    /// error después de fijarla (spec 012, RF-43).
    func setNotesViewMode(_ mode: NotesViewMode) throws(AppError)

    /// Un stream nuevo en cada llamada que emite cada vista fijada con `setNotesViewMode(_:)`
    /// después de suscribirse (no la vigente). Termina cuando se cancela la tarea que lo consume.
    func notesViewModeUpdates() -> AsyncStream<NotesViewMode>

    /// Plazo de la papelera, o `nil` si nunca se eligió uno. Lanza `.corruptedData` si hay uno
    /// guardado que no se puede leer: no es lo mismo que no haberlo elegido (spec 014, RF-60, RF-61).
    var trashRetention: TrashRetention? { get throws(AppError) }

    /// Guarda el plazo. Si no se puede guardar, lanza el error y sigue vigente el anterior
    /// (spec 014, RF-62), al contrario que el tema y la vista.
    func setTrashRetention(_ retention: TrashRetention) throws(AppError)

    /// Si el guardado automático está activado, o `nil` si no hay nada guardado o no se puede leer
    /// (spec 016, RF-5, RF-6).
    var isAutosaveEnabled: Bool? { get }

    /// Activa o desactiva el guardado automático. Queda vigente durante la sesión y se avisa a los
    /// suscriptores de `autosaveUpdates()` aunque no se pueda guardar en el dispositivo; en ese caso
    /// lanza el error después de fijarlo (spec 016, RF-7).
    func setAutosaveEnabled(_ isEnabled: Bool) throws(AppError)

    /// Un stream nuevo en cada llamada que emite cada valor fijado con `setAutosaveEnabled(_:)`
    /// después de suscribirse (no el vigente). Termina cuando se cancela la tarea que lo consume.
    func autosaveUpdates() -> AsyncStream<Bool>
}
