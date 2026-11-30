import Common
import Domain
import Synchronization

final class FakeSettingsRepository: SettingsRepository {
    private struct State {
        var hasSeededSampleNotes: Bool
        var defaultNoteColor: NoteColor?
        var failsColorWrites: Bool
        var setDefaultNoteColorCalls: [NoteColor] = []
    }

    private let state: Mutex<State>

    /// `failsColorWrites: true` hace que `setDefaultNoteColor` fije el color en memoria y luego
    /// lance `AppError.storageUnavailable`, como el contrato de `SettingsRepository` (spec 005, RF-58).
    init(
        hasSeededSampleNotes: Bool = false,
        defaultNoteColor: NoteColor? = nil,
        failsColorWrites: Bool = false
    ) {
        state = Mutex(
            State(
                hasSeededSampleNotes: hasSeededSampleNotes,
                defaultNoteColor: defaultNoteColor,
                failsColorWrites: failsColorWrites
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
}
