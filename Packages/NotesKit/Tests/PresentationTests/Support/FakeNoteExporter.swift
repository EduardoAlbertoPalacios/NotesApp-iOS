import Domain
import Foundation
import Synchronization

/// Exportador en memoria que se puede retener a medias. No mira si la tarea se canceló, así la prueba
/// decide qué llega después de cancelar.
final class FakeNoteExporter: NoteExporter {
    enum Outcome {
        case export(hasMissingImages: Bool)
        /// Devuelve `nil`, como el real al cancelarse.
        case cancelled
        case failure(NoteExportError)
    }

    struct Request: Equatable {
        let documents: [NoteExportDocument]
        let archiveName: String
    }

    private struct State {
        var outcome: Outcome
        var requests: [Request] = []
        var prepared: [NoteExport] = []
        var discarded: [NoteExport] = []
        var cancellations: [Bool] = []
        var isHolding = false
        var held: [CheckedContinuation<Void, Never>] = []
    }

    private let state: Mutex<State>

    init(outcome: Outcome = .export(hasMissingImages: false)) {
        state = Mutex(State(outcome: outcome))
    }

    /// Cada llamada a `prepare`, en orden.
    var requests: [Request] {
        state.withLock { $0.requests }
    }

    /// Cada exportación devuelta por `prepare`, con una URL distinta.
    var prepared: [NoteExport] {
        state.withLock { $0.prepared }
    }

    /// Cada exportación pasada a `discard`, en orden.
    var discarded: [NoteExport] {
        state.withLock { $0.discarded }
    }

    /// Por cada `prepare` a punto de terminar, si su tarea estaba cancelada.
    var cancellations: [Bool] {
        state.withLock { $0.cancellations }
    }

    /// Llamadas a `prepare` suspendidas por `hold()`.
    var heldCount: Int {
        state.withLock { $0.held.count }
    }

    /// Lo que harán los `prepare` que terminen a partir de ahora, también los retenidos.
    func respond(with outcome: Outcome) {
        state.withLock { $0.outcome = outcome }
    }

    /// A partir de ahora cada `prepare` queda suspendido hasta `release()`.
    func hold() {
        state.withLock { $0.isHolding = true }
    }

    /// Deja de suspender y reanuda los `prepare` retenidos.
    func release() {
        let held = state.withLock { state in
            state.isHolding = false
            defer { state.held = [] }
            return state.held
        }
        for continuation in held { continuation.resume() }
    }

    func prepare(
        _ documents: [NoteExportDocument], archiveName: String
    ) async throws(NoteExportError) -> NoteExport? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let holds = state.withLock { state in
                state.requests.append(Request(documents: documents, archiveName: archiveName))
                if state.isHolding { state.held.append(continuation) }
                return state.isHolding
            }
            if !holds { continuation.resume() }
        }
        let isCancelled = Task.isCancelled
        let outcome = state.withLock { state in
            state.cancellations.append(isCancelled)
            return state.outcome
        }
        switch outcome {
        case .cancelled:
            return nil
        case .failure(let error):
            throw error
        case .export(let hasMissingImages):
            return state.withLock { state in
                let export = NoteExport(
                    url: URL(filePath: "/exports/\(state.prepared.count)/archivo"), noteCount: documents.count,
                    hasMissingImages: hasMissingImages)
                state.prepared.append(export)
                return export
            }
        }
    }

    func discard(_ export: NoteExport) async {
        state.withLock { $0.discarded.append(export) }
    }
}
