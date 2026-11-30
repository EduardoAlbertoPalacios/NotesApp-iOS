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
}
