import Common
import Domain
import Foundation
import Synchronization

/// Borradores en memoria, del más reciente al más antiguo (spec 016, plan D-9).
final class FakeNoteDraftRepository: NoteDraftRepository {
    /// Llamada recibida, se registra al empezar, haya fallado o no.
    enum Call: Equatable {
        case read
        case readImageIDs
        case save(NoteDraft)
        case delete(UUID)
    }

    private struct State {
        var drafts: [NoteDraft]
        var readFailure: AppError?
        var saveFailure: AppError?
        var deleteFailure: AppError?
        var calls: [Call] = []
        var isHoldingReads = false
        var heldReads: [CheckedContinuation<Void, Never>] = []
        var isHoldingSaves = false
        var heldSaves: [CheckedContinuation<Void, Never>] = []
    }

    private let state: Mutex<State>

    /// - `drafts`: los ya conservados, del más reciente al más antiguo.
    /// - `readFailure`, `saveFailure`, `deleteFailure`: el método correspondiente lanza ese error
    ///   sin cambiar nada. `readFailure` vale para `drafts()` y para `imageIDs()`.
    init(
        _ drafts: [NoteDraft] = [],
        readFailure: AppError? = nil,
        saveFailure: AppError? = nil,
        deleteFailure: AppError? = nil
    ) {
        state = Mutex(
            State(
                drafts: drafts, readFailure: readFailure, saveFailure: saveFailure, deleteFailure: deleteFailure))
    }

    /// Los borradores conservados ahora mismo.
    var stored: [NoteDraft] {
        state.withLock { $0.drafts }
    }

    /// Todas las llamadas, en orden.
    var calls: [Call] {
        state.withLock { $0.calls }
    }

    /// Llamadas a `drafts()` suspendidas por `holdReads()`.
    var heldReadCount: Int {
        state.withLock { $0.heldReads.count }
    }

    /// A partir de ahora cada `drafts()` queda suspendido hasta `releaseReads()`.
    func holdReads() {
        state.withLock { $0.isHoldingReads = true }
    }

    /// Deja de suspender y reanuda los `drafts()` retenidos.
    func releaseReads() {
        let held = state.withLock { state in
            state.isHoldingReads = false
            defer { state.heldReads = [] }
            return state.heldReads
        }
        for continuation in held { continuation.resume() }
    }

    /// Llamadas a `save(_:)` suspendidas por `holdSaves()`.
    var heldSaveCount: Int {
        state.withLock { $0.heldSaves.count }
    }

    /// A partir de ahora cada `save(_:)` queda suspendido hasta `releaseSaves()`.
    func holdSaves() {
        state.withLock { $0.isHoldingSaves = true }
    }

    /// Deja de suspender y reanuda los `save(_:)` retenidos.
    func releaseSaves() {
        let held = state.withLock { state in
            state.isHoldingSaves = false
            defer { state.heldSaves = [] }
            return state.heldSaves
        }
        for continuation in held { continuation.resume() }
    }

    func failSaves(with error: AppError?) {
        state.withLock { $0.saveFailure = error }
    }

    func drafts() async throws(AppError) -> [NoteDraft] {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let holds = state.withLock { state in
                state.calls.append(.read)
                if state.isHoldingReads { state.heldReads.append(continuation) }
                return state.isHoldingReads
            }
            if !holds { continuation.resume() }
        }
        return try state.withLock { (state) throws(AppError) -> [NoteDraft] in
            if let failure = state.readFailure { throw failure }
            return state.drafts
        }
    }

    func imageIDs() async throws(AppError) -> Set<NoteImageID> {
        try state.withLock { (state) throws(AppError) -> Set<NoteImageID> in
            state.calls.append(.readImageIDs)
            if let failure = state.readFailure { throw failure }
            return state.drafts.reduce(into: []) { $0.formUnion($1.imageIDs) }
        }
    }

    func save(_ draft: NoteDraft) async throws(AppError) {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let holds = state.withLock { state in
                state.calls.append(.save(draft))
                if state.isHoldingSaves { state.heldSaves.append(continuation) }
                return state.isHoldingSaves
            }
            if !holds { continuation.resume() }
        }
        try state.withLock { (state) throws(AppError) in
            if let failure = state.saveFailure { throw failure }
            state.drafts.removeAll { $0.id == draft.id }
            state.drafts.insert(draft, at: 0)
        }
    }

    func delete(id: UUID) async throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            state.calls.append(.delete(id))
            if let failure = state.deleteFailure { throw failure }
            state.drafts.removeAll { $0.id == id }
        }
    }
}
