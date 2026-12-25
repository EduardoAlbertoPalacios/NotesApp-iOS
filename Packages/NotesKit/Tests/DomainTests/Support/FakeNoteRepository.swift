import Common
import Domain
import Foundation
import Synchronization

final class FakeNoteRepository: NoteRepository {
    /// Llamada a `moveToTrash(_:at:)`.
    struct MoveToTrashCall: Equatable {
        let note: Note
        let date: Date
    }

    private struct State {
        var notes: [Note]
        var readFailure: AppError?
        var saveFailure: AppError?
        var deleteFailure: AppError?
        var sequenceFailure: AppError?
        var fixedNextSequence: Int?
        var deletedIDs: [UUID] = []
        var nextSequenceCallCount = 0
        var savedBatches: [[Note]] = []
        var continuations: [UUID: AsyncStream<Result<[Note], AppError>>.Continuation] = [:]
        var trash: [TrashedNote]
        var trashReadFailure: AppError?
        var moveToTrashFailure: AppError?
        var restoreFailure: AppError?
        var deleteFromTrashFailure: AppError?
        var scriptedTrashReads: [Result<[TrashedNote], AppError>]
        var moveToTrashCalls: [MoveToTrashCall] = []
        var restoreCalls: [UUID] = []
        var deleteFromTrashCalls: [Set<UUID>] = []
        var trashContinuations: [UUID: AsyncStream<Result<[TrashedNote], AppError>>.Continuation] = [:]

        /// El mayor `sequence` guardado más uno, también en la papelera, o 0 si no hay notas (como el real).
        var derivedNextSequence: Int {
            ((notes + trash.map(\.note)).map(\.sequence).max() ?? -1) + 1
        }

        var currentResult: Result<[Note], AppError> {
            if let readFailure { return .failure(readFailure) }
            return .success(notes)
        }

        var currentTrashResult: Result<[TrashedNote], AppError> {
            if let trashReadFailure { return .failure(trashReadFailure) }
            return .success(trash)
        }

        /// Como el repositorio real: cualquier cambio reemite en los dos streams.
        func emitChange() {
            let result = currentResult
            for continuation in continuations.values { continuation.yield(result) }
            let trashResult = currentTrashResult
            for continuation in trashContinuations.values { continuation.yield(trashResult) }
        }
    }

    private let state: Mutex<State>

    /// - `readFailure`: cada stream nuevo emite `.failure` en lugar de las notas.
    /// - `saveFailure`: `save(_:)` lanza ese error sin guardar nada.
    /// - `deleteFailure`: `delete(id:)` lanza ese error sin borrar nada.
    /// - `sequenceFailure`: `nextSequence()` lanza ese error.
    /// - `nextSequence`: valor fijo para `nextSequence()`; si es `nil`, se deriva de las notas guardadas.
    /// - `trash`: notas que ya están en la papelera.
    /// - `trashReadFailure`: cada stream nuevo de la papelera emite `.failure`.
    /// - `moveToTrashFailure`, `restoreFailure`, `deleteFromTrashFailure`: el método
    ///   correspondiente lanza ese error sin cambiar nada.
    /// - `scriptedTrashReads`: cada llamada a `observeTrash()` emite primero el siguiente de estos
    ///   resultados, en lugar del actual, hasta agotarlos: simula cambios entre dos lecturas.
    init(
        notes: [Note] = [],
        readFailure: AppError? = nil,
        saveFailure: AppError? = nil,
        deleteFailure: AppError? = nil,
        sequenceFailure: AppError? = nil,
        nextSequence: Int? = nil,
        trash: [TrashedNote] = [],
        trashReadFailure: AppError? = nil,
        moveToTrashFailure: AppError? = nil,
        restoreFailure: AppError? = nil,
        deleteFromTrashFailure: AppError? = nil,
        scriptedTrashReads: [Result<[TrashedNote], AppError>] = []
    ) {
        state = Mutex(State(
            notes: notes,
            readFailure: readFailure,
            saveFailure: saveFailure,
            deleteFailure: deleteFailure,
            sequenceFailure: sequenceFailure,
            fixedNextSequence: nextSequence,
            trash: trash,
            trashReadFailure: trashReadFailure,
            moveToTrashFailure: moveToTrashFailure,
            restoreFailure: restoreFailure,
            deleteFromTrashFailure: deleteFromTrashFailure,
            scriptedTrashReads: scriptedTrashReads
        ))
    }

    /// Cada llamada a `save(_:)` que terminó bien, en orden.
    var savedBatches: [[Note]] {
        state.withLock { $0.savedBatches }
    }

    /// Cada `id` pasado a `delete(id:)` que terminó bien, en orden.
    var deletedIDs: [UUID] {
        state.withLock { $0.deletedIDs }
    }

    /// Veces que se llamó a `nextSequence()`, haya fallado o no.
    var nextSequenceCallCount: Int {
        state.withLock { $0.nextSequenceCallCount }
    }

    func observeNotes() -> AsyncStream<Result<[Note], AppError>> {
        let (stream, continuation) = AsyncStream.makeStream(of: Result<[Note], AppError>.self)
        let id = UUID()
        state.withLock { state in
            continuation.yield(state.currentResult)
            state.continuations[id] = continuation
        }
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { $0.continuations[id] = nil }
        }
        return stream
    }

    func delete(id: UUID) async throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            if let failure = state.deleteFailure { throw failure }
            state.notes.removeAll { $0.id == id }
            state.trash.removeAll { $0.id == id }
            state.deletedIDs.append(id)
            state.emitChange()
        }
    }

    func nextSequence() async throws(AppError) -> Int {
        try state.withLock { (state) throws(AppError) -> Int in
            state.nextSequenceCallCount += 1
            if let failure = state.sequenceFailure { throw failure }
            return state.fixedNextSequence ?? state.derivedNextSequence
        }
    }

    func save(_ notes: [Note]) async throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            if let failure = state.saveFailure { throw failure }
            for note in notes {
                // Un guardado tardío actualiza la nota, pero no la saca de la papelera.
                if let index = state.trash.firstIndex(where: { $0.id == note.id }) {
                    state.trash[index] = TrashedNote(note: note, deletedAt: state.trash[index].deletedAt)
                    continue
                }
                state.notes.removeAll { $0.id == note.id }
                state.notes.append(note)
            }
            state.savedBatches.append(notes)
            state.emitChange()
        }
    }

    /// Simula un fallo de lectura posterior: lo emite a los streams abiertos.
    func emitReadFailure(_ error: AppError) {
        state.withLock { state in
            state.continuations.values.forEach { $0.yield(.failure(error)) }
        }
    }

    // MARK: - Papelera

    /// Notas que están ahora mismo en la papelera.
    var trash: [TrashedNote] {
        state.withLock { $0.trash }
    }

    /// Cada llamada a `moveToTrash(_:at:)`, en orden, haya fallado o no.
    var moveToTrashCalls: [MoveToTrashCall] {
        state.withLock { $0.moveToTrashCalls }
    }

    /// Cada `id` pasado a `restore(id:)`, en orden, haya fallado o no.
    var restoreCalls: [UUID] {
        state.withLock { $0.restoreCalls }
    }

    /// Cada conjunto pasado a `deleteFromTrash(ids:)`, en orden, haya fallado o no.
    var deleteFromTrashCalls: [Set<UUID>] {
        state.withLock { $0.deleteFromTrashCalls }
    }

    /// Simula un fallo de lectura posterior de la papelera: lo emite a los streams abiertos.
    func emitTrashReadFailure(_ error: AppError) {
        state.withLock { state in
            for continuation in state.trashContinuations.values { continuation.yield(.failure(error)) }
        }
    }

    func observeTrash() -> AsyncStream<Result<[TrashedNote], AppError>> {
        let (stream, continuation) = AsyncStream.makeStream(of: Result<[TrashedNote], AppError>.self)
        let id = UUID()
        state.withLock { state in
            if state.scriptedTrashReads.isEmpty {
                continuation.yield(state.currentTrashResult)
            } else {
                continuation.yield(state.scriptedTrashReads.removeFirst())
            }
            state.trashContinuations[id] = continuation
        }
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { $0.trashContinuations[id] = nil }
        }
        return stream
    }

    func moveToTrash(_ note: Note, at date: Date) async throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            state.moveToTrashCalls.append(MoveToTrashCall(note: note, date: date))
            if let failure = state.moveToTrashFailure { throw failure }
            state.notes.removeAll { $0.id == note.id }
            state.trash.removeAll { $0.id == note.id }
            state.trash.append(TrashedNote(note: note, deletedAt: date))
            state.emitChange()
        }
    }

    func restore(id: UUID) async throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            state.restoreCalls.append(id)
            if let failure = state.restoreFailure { throw failure }
            if let index = state.trash.firstIndex(where: { $0.id == id }) {
                state.notes.append(state.trash.remove(at: index).note)
            } else if !state.notes.contains(where: { $0.id == id }) {
                throw AppError.notFound
            }
            state.emitChange()
        }
    }

    func deleteFromTrash(ids: Set<UUID>) async throws(AppError) -> Set<UUID> {
        try state.withLock { (state) throws(AppError) -> Set<UUID> in
            state.deleteFromTrashCalls.append(ids)
            if let failure = state.deleteFromTrashFailure { throw failure }
            let deleted = ids.intersection(state.trash.map(\.id))
            guard !deleted.isEmpty else { return [] }
            state.trash.removeAll { deleted.contains($0.id) }
            state.emitChange()
            return deleted
        }
    }
}
