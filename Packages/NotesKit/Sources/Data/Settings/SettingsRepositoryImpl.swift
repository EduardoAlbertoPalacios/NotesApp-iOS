import Common
import Domain
import Foundation
import Synchronization

/// Única fuente de claves de `UserDefaults`.
enum SettingsKey: String {
    case hasSeededSampleNotes
    case defaultNoteColor
    case themeMode
    case notesViewMode
    case trashRetention
    case isAutosaveEnabled
}

final class SettingsRepositoryImpl: SettingsRepository {
    // `UserDefaults` no se marca `Sendable` en el SDK, pero Apple documenta que es seguro
    // usarlo desde varios hilos; por eso se excluye de la comprobación de aislamiento.
    nonisolated(unsafe) private let defaults: UserDefaults

    /// Color predeterminado fijado en esta sesión. Tiene prioridad sobre lo guardado para que
    /// el color siga vigente aunque no se haya podido persistir (spec 005, RF-58).
    private let sessionDefaultNoteColor = Mutex<NoteColor?>(nil)

    /// Tema fijado en esta sesión. Tiene prioridad sobre lo guardado para que el tema siga
    /// vigente aunque no se haya podido persistir (spec 011, RF-29).
    private let sessionThemeMode = Mutex<ThemeMode?>(nil)

    /// Suscriptores de `themeModeUpdates()`, uno por stream; cada uno se quita al terminar.
    private let themeModeSubscribers = Mutex<[UUID: AsyncStream<ThemeMode>.Continuation]>([:])

    /// Vista de "Mis notas" fijada en esta sesión. Tiene prioridad sobre lo guardado para que siga
    /// vigente aunque no se haya podido persistir (spec 012, RF-43).
    private let sessionNotesViewMode = Mutex<NotesViewMode?>(nil)

    /// Suscriptores de `notesViewModeUpdates()`, uno por stream; cada uno se quita al terminar.
    private let notesViewModeSubscribers = Mutex<[UUID: AsyncStream<NotesViewMode>.Continuation]>([:])

    /// Guardado automático fijado en esta sesión. Tiene prioridad sobre lo guardado para que siga
    /// vigente aunque no se haya podido persistir (spec 016, RF-7).
    private let sessionAutosave = Mutex<Bool?>(nil)

    /// Suscriptores de `autosaveUpdates()`, uno por stream; cada uno se quita al terminar.
    private let autosaveSubscribers = Mutex<[UUID: AsyncStream<Bool>.Continuation]>([:])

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

    var themeMode: ThemeMode? {
        if let mode = sessionThemeMode.withLock({ $0 }) {
            return mode
        }
        // Un valor ausente o desconocido se lee como `nil` (spec 011, RF-28).
        guard let rawValue = defaults.string(forKey: SettingsKey.themeMode.rawValue) else {
            return nil
        }
        return ThemeMode(rawValue: rawValue)
    }

    func setThemeMode(_ mode: ThemeMode) throws(AppError) {
        // Primero en memoria y a los suscriptores: así el tema se aplica aunque falle la escritura (RF-29).
        sessionThemeMode.withLock { $0 = mode }
        let subscribers = themeModeSubscribers.withLock { Array($0.values) }
        for subscriber in subscribers {
            subscriber.yield(mode)
        }

        let key = SettingsKey.themeMode.rawValue
        defaults.set(mode.rawValue, forKey: key)
        // `UserDefaults` no informa de fallos al escribir; se comprueba releyendo la clave.
        guard defaults.string(forKey: key) == mode.rawValue else {
            throw .storageUnavailable
        }
    }

    func themeModeUpdates() -> AsyncStream<ThemeMode> {
        let (stream, continuation) = AsyncStream.makeStream(of: ThemeMode.self)
        let id = UUID()
        themeModeSubscribers.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.themeModeSubscribers.withLock { _ = $0.removeValue(forKey: id) }
        }
        return stream
    }

    var notesViewMode: NotesViewMode? {
        if let mode = sessionNotesViewMode.withLock({ $0 }) {
            return mode
        }
        // Un valor ausente o desconocido se lee como `nil` (spec 012, RF-42).
        guard let rawValue = defaults.string(forKey: SettingsKey.notesViewMode.rawValue) else {
            return nil
        }
        return NotesViewMode(rawValue: rawValue)
    }

    func setNotesViewMode(_ mode: NotesViewMode) throws(AppError) {
        // Primero en memoria y a los suscriptores: así la vista cambia aunque falle la escritura (RF-43).
        sessionNotesViewMode.withLock { $0 = mode }
        let subscribers = notesViewModeSubscribers.withLock { Array($0.values) }
        for subscriber in subscribers {
            subscriber.yield(mode)
        }

        let key = SettingsKey.notesViewMode.rawValue
        defaults.set(mode.rawValue, forKey: key)
        // `UserDefaults` no informa de fallos al escribir; se comprueba releyendo la clave.
        guard defaults.string(forKey: key) == mode.rawValue else {
            throw .storageUnavailable
        }
    }

    func notesViewModeUpdates() -> AsyncStream<NotesViewMode> {
        let (stream, continuation) = AsyncStream.makeStream(of: NotesViewMode.self)
        let id = UUID()
        notesViewModeSubscribers.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.notesViewModeSubscribers.withLock { _ = $0.removeValue(forKey: id) }
        }
        return stream
    }

    var trashRetention: TrashRetention? {
        get throws(AppError) {
            // `object` y no `string`: un valor de otro tipo también es ilegible, no ausente (spec 014, RF-61).
            guard let stored = defaults.object(forKey: SettingsKey.trashRetention.rawValue) else {
                return nil
            }
            guard let rawValue = stored as? String, let retention = TrashRetention(rawValue: rawValue) else {
                throw .corruptedData
            }
            return retention
        }
    }

    func setTrashRetention(_ retention: TrashRetention) throws(AppError) {
        let key = SettingsKey.trashRetention.rawValue
        let previous = defaults.object(forKey: key)
        defaults.set(retention.rawValue, forKey: key)
        // `UserDefaults` no informa de fallos al escribir; se comprueba releyendo la clave.
        guard defaults.string(forKey: key) == retention.rawValue else {
            // Sigue vigente el anterior, también si la escritura quedó a medias (RF-62).
            defaults.set(previous, forKey: key)
            throw .storageUnavailable
        }
    }

    var isAutosaveEnabled: Bool? {
        if let isEnabled = sessionAutosave.withLock({ $0 }) {
            return isEnabled
        }
        // `object` y no `bool(forKey:)`: un valor ausente o de otro tipo se lee como `nil`, no como
        // desactivado (spec 016, RF-5, RF-6).
        return defaults.object(forKey: SettingsKey.isAutosaveEnabled.rawValue) as? Bool
    }

    func setAutosaveEnabled(_ isEnabled: Bool) throws(AppError) {
        // Primero en memoria y a los suscriptores: así queda vigente aunque falle la escritura (RF-7).
        sessionAutosave.withLock { $0 = isEnabled }
        let subscribers = autosaveSubscribers.withLock { Array($0.values) }
        for subscriber in subscribers {
            subscriber.yield(isEnabled)
        }

        let key = SettingsKey.isAutosaveEnabled.rawValue
        defaults.set(isEnabled, forKey: key)
        // `UserDefaults` no informa de fallos al escribir; se comprueba releyendo la clave.
        guard defaults.object(forKey: key) as? Bool == isEnabled else {
            throw .storageUnavailable
        }
    }

    func autosaveUpdates() -> AsyncStream<Bool> {
        let (stream, continuation) = AsyncStream.makeStream(of: Bool.self)
        let id = UUID()
        autosaveSubscribers.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.autosaveSubscribers.withLock { _ = $0.removeValue(forKey: id) }
        }
        return stream
    }
}
