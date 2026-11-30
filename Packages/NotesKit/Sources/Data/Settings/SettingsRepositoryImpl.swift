import Common
import Domain
import Foundation
import Synchronization

/// Única fuente de claves de `UserDefaults`.
enum SettingsKey: String {
    case hasSeededSampleNotes
    case defaultNoteColor
}

final class SettingsRepositoryImpl: SettingsRepository {
    // `UserDefaults` no se marca `Sendable` en el SDK, pero Apple documenta que es seguro
    // usarlo desde varios hilos; por eso se excluye de la comprobación de aislamiento.
    nonisolated(unsafe) private let defaults: UserDefaults

    /// Color predeterminado fijado en esta sesión. Tiene prioridad sobre lo guardado para que
    /// el color siga vigente aunque no se haya podido persistir (spec 005, RF-58).
    private let sessionDefaultNoteColor = Mutex<NoteColor?>(nil)

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var hasSeededSampleNotes: Bool {
        defaults.bool(forKey: SettingsKey.hasSeededSampleNotes.rawValue)
    }

    func markSampleNotesSeeded() {
        defaults.set(true, forKey: SettingsKey.hasSeededSampleNotes.rawValue)
    }

    var defaultNoteColor: NoteColor? {
        if let color = sessionDefaultNoteColor.withLock({ $0 }) {
            return color
        }
        // Un valor ausente o desconocido se lee como `nil` (spec 005, RF-57).
        guard let rawValue = defaults.string(forKey: SettingsKey.defaultNoteColor.rawValue) else {
            return nil
        }
        return NoteColor(rawValue: rawValue)
    }

    func setDefaultNoteColor(_ color: NoteColor) throws(AppError) {
        // Primero en memoria: así el color queda vigente aunque falle la escritura.
        sessionDefaultNoteColor.withLock { $0 = color }

        let key = SettingsKey.defaultNoteColor.rawValue
        defaults.set(color.rawValue, forKey: key)
        // `UserDefaults` no informa de fallos al escribir; se comprueba releyendo la clave.
        guard defaults.string(forKey: key) == color.rawValue else {
            throw .storageUnavailable
        }
    }
}
