import Domain
import Foundation
import Synchronization

final class FakeNoteExporter: NoteExporter {
    struct Request: Equatable {
        let documents: [NoteExportDocument]
        let archiveName: String
    }

    private struct State {
        var requests: [Request] = []
        var discarded: [NoteExport] = []
    }

    private let state = Mutex(State())
    private let result: NoteExport?
    private let failure: NoteExportError?

    /// - `result`: lo que devuelve `prepare`; `nil` es una exportación cancelada.
    /// - `failure`: si no es `nil`, `prepare` lanza ese error.
    init(result: NoteExport? = nil, failure: NoteExportError? = nil) {
        self.result = result
        self.failure = failure
    }

    /// Cada llamada a `prepare`, en orden.
    var requests: [Request] {
        state.withLock { $0.requests }
    }

    /// Cada exportación pasada a `discard`, en orden.
    var discarded: [NoteExport] {
        state.withLock { $0.discarded }
    }

    func prepare(
        _ documents: [NoteExportDocument], archiveName: String
    ) async throws(NoteExportError) -> NoteExport? {
        state.withLock { $0.requests.append(Request(documents: documents, archiveName: archiveName)) }
        if let failure { throw failure }
        return result
    }

    func discard(_ export: NoteExport) async {
        state.withLock { $0.discarded.append(export) }
    }
}
