import Common
import Domain
import Foundation
import Synchronization

final class FakeSettingsRepository: SettingsRepository {
    private struct State {
        var hasSeededSampleNotes: Bool
        var defaultNoteColor: NoteColor?
        var failsColorWrites: Bool
        var setDefaultNoteColorCalls: [NoteColor] = []
        var themeMode: ThemeMode?
        var failsThemeWrites: Bool
        var setThemeModeCalls: [ThemeMode] = []
        var themeModeSubscribers: [UUID: AsyncStream<ThemeMode>.Continuation] = [:]
        var notesViewMode: NotesViewMode?
        var failsNotesViewWrites: Bool
        var setNotesViewModeCalls: [NotesViewMode] = []
        var notesViewModeSubscribers: [UUID: AsyncStream<NotesViewMode>.Continuation] = [:]
        var trashRetention: TrashRetention?
        var trashRetentionReadFailure: AppError?
        var failsTrashRetentionWrites: Bool
        var setTrashRetentionCalls: [TrashRetention] = []
        var isAutosaveEnabled: Bool?
        var failsAutosaveWrites: Bool
        var setAutosaveEnabledCalls: [Bool] = []
        var autosaveSubscribers: [UUID: AsyncStream<Bool>.Continuation] = [:]
    }

    private let state: Mutex<State>

    /// `failsColorWrites: true` hace que `setDefaultNoteColor` fije el color en memoria y luego
    /// lance `AppError.storageUnavailable`, como el contrato de `SettingsRepository` (spec 005, RF-58).
    /// `failsThemeWrites: true` hace lo mismo con `setThemeMode`: fija el tema, avisa a los
    /// suscriptores y luego lanza `AppError.storageUnavailable` (spec 011, RF-29).
    /// `failsNotesViewWrites: true` hace lo mismo con `setNotesViewMode` (spec 012, RF-43).
    /// `trashRetentionReadFailure`: leer el plazo lanza ese error hasta que se guarde otro (spec 014, RF-61).
    /// `failsTrashRetentionWrites: true` hace que `setTrashRetention` lance `AppError.storageUnavailable`
    /// y, al contrario que los demás ajustes, conserve el plazo anterior (spec 014, RF-62).
    /// `failsAutosaveWrites: true` hace con `setAutosaveEnabled` lo mismo que `failsThemeWrites` (spec 016, RF-7).
    init(
        hasSeededSampleNotes: Bool = false,
        defaultNoteColor: NoteColor? = nil,
        failsColorWrites: Bool = false,
        themeMode: ThemeMode? = nil,
        failsThemeWrites: Bool = false,
        notesViewMode: NotesViewMode? = nil,
        failsNotesViewWrites: Bool = false,
        trashRetention: TrashRetention? = nil,
        trashRetentionReadFailure: AppError? = nil,
        failsTrashRetentionWrites: Bool = false,
        isAutosaveEnabled: Bool? = nil,
        failsAutosaveWrites: Bool = false
    ) {
        state = Mutex(
            State(
                hasSeededSampleNotes: hasSeededSampleNotes,
                defaultNoteColor: defaultNoteColor,
                failsColorWrites: failsColorWrites,
                themeMode: themeMode,
                failsThemeWrites: failsThemeWrites,
                notesViewMode: notesViewMode,
                failsNotesViewWrites: failsNotesViewWrites,
                trashRetention: trashRetention,
                trashRetentionReadFailure: trashRetentionReadFailure,
                failsTrashRetentionWrites: failsTrashRetentionWrites,
                isAutosaveEnabled: isAutosaveEnabled,
                failsAutosaveWrites: failsAutosaveWrites
            ))
    }

    var hasSeededSampleNotes: Bool {
        state.withLock { $0.hasSeededSampleNotes }
    }

    func markSampleNotesSeeded() {
        state.withLock { $0.hasSeededSampleNotes = true }
    }

    var defaultNoteColor: NoteColor? {
        state.withLock { $0.defaultNoteColor }
    }

    /// Colores recibidos por `setDefaultNoteColor`, en orden.
    var setDefaultNoteColorCalls: [NoteColor] {
        state.withLock { $0.setDefaultNoteColorCalls }
    }

    func failColorWrites(_ fails: Bool) {
        state.withLock { $0.failsColorWrites = fails }
    }

    func setDefaultNoteColor(_ color: NoteColor) throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            state.setDefaultNoteColorCalls.append(color)
            state.defaultNoteColor = color
            if state.failsColorWrites { throw AppError.storageUnavailable }
        }
    }

    var themeMode: ThemeMode? {
        state.withLock { $0.themeMode }
    }

    /// Temas recibidos por `setThemeMode`, en orden.
    var setThemeModeCalls: [ThemeMode] {
        state.withLock { $0.setThemeModeCalls }
    }

    /// Número de streams de `themeModeUpdates()` que siguen abiertos.
    var themeModeSubscriberCount: Int {
        state.withLock { $0.themeModeSubscribers.count }
    }

    func failThemeWrites(_ fails: Bool) {
        state.withLock { $0.failsThemeWrites = fails }
    }

    func setThemeMode(_ mode: ThemeMode) throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            state.setThemeModeCalls.append(mode)
            state.themeMode = mode
            state.themeModeSubscribers.values.forEach { $0.yield(mode) }
            if state.failsThemeWrites { throw AppError.storageUnavailable }
        }
    }

    func themeModeUpdates() -> AsyncStream<ThemeMode> {
        let (stream, continuation) = AsyncStream.makeStream(of: ThemeMode.self)
        let id = UUID()
        state.withLock { $0.themeModeSubscribers[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { _ = $0.themeModeSubscribers.removeValue(forKey: id) }
        }
        return stream
    }

    var notesViewMode: NotesViewMode? {
        state.withLock { $0.notesViewMode }
    }

    /// Vistas recibidas por `setNotesViewMode`, en orden.
    var setNotesViewModeCalls: [NotesViewMode] {
        state.withLock { $0.setNotesViewModeCalls }
    }

    /// Número de streams de `notesViewModeUpdates()` que siguen abiertos.
    var notesViewModeSubscriberCount: Int {
        state.withLock { $0.notesViewModeSubscribers.count }
    }

    func failNotesViewWrites(_ fails: Bool) {
        state.withLock { $0.failsNotesViewWrites = fails }
    }

    func setNotesViewMode(_ mode: NotesViewMode) throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            state.setNotesViewModeCalls.append(mode)
            state.notesViewMode = mode
            state.notesViewModeSubscribers.values.forEach { $0.yield(mode) }
            if state.failsNotesViewWrites { throw AppError.storageUnavailable }
        }
    }

    func notesViewModeUpdates() -> AsyncStream<NotesViewMode> {
        let (stream, continuation) = AsyncStream.makeStream(of: NotesViewMode.self)
        let id = UUID()
        state.withLock { $0.notesViewModeSubscribers[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { _ = $0.notesViewModeSubscribers.removeValue(forKey: id) }
        }
        return stream
    }

    var trashRetention: TrashRetention? {
        get throws(AppError) {
            try state.withLock { (state) throws(AppError) -> TrashRetention? in
                if let failure = state.trashRetentionReadFailure { throw failure }
                return state.trashRetention
            }
        }
    }

    /// Plazos recibidos por `setTrashRetention`, en orden, haya fallado o no.
    var setTrashRetentionCalls: [TrashRetention] {
        state.withLock { $0.setTrashRetentionCalls }
    }

    func failTrashRetentionWrites(_ fails: Bool) {
        state.withLock { $0.failsTrashRetentionWrites = fails }
    }

    func setTrashRetention(_ retention: TrashRetention) throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            state.setTrashRetentionCalls.append(retention)
            if state.failsTrashRetentionWrites { throw AppError.storageUnavailable }
            state.trashRetention = retention
            state.trashRetentionReadFailure = nil
        }
    }

    var isAutosaveEnabled: Bool? {
        state.withLock { $0.isAutosaveEnabled }
    }

    /// Valores recibidos por `setAutosaveEnabled`, en orden.
    var setAutosaveEnabledCalls: [Bool] {
        state.withLock { $0.setAutosaveEnabledCalls }
    }

    /// Número de streams de `autosaveUpdates()` que siguen abiertos.
    var autosaveSubscriberCount: Int {
        state.withLock { $0.autosaveSubscribers.count }
    }

    func failAutosaveWrites(_ fails: Bool) {
        state.withLock { $0.failsAutosaveWrites = fails }
    }

    func setAutosaveEnabled(_ isEnabled: Bool) throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            state.setAutosaveEnabledCalls.append(isEnabled)
            state.isAutosaveEnabled = isEnabled
            state.autosaveSubscribers.values.forEach { $0.yield(isEnabled) }
            if state.failsAutosaveWrites { throw AppError.storageUnavailable }
        }
    }

    func autosaveUpdates() -> AsyncStream<Bool> {
        let (stream, continuation) = AsyncStream.makeStream(of: Bool.self)
        let id = UUID()
        state.withLock { $0.autosaveSubscribers[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { _ = $0.autosaveSubscribers.removeValue(forKey: id) }
        }
        return stream
    }
}
