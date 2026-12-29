import Common
import Domain
import Foundation
import Synchronization

final class FakeNoteImageRepository: NoteImageRepository {
    private struct State {
        var images: [NoteImageID: Data]
        var importResult: NoteImage
        var importFailure: NoteImageError?
        var readFailure: NoteImageError?
        var deleteFailure: AppError?
        var storedIDsFailure: AppError?
        var importedData: [Data] = []
        var deletedBatches: [Set<NoteImageID>] = []
        var storedIDsCallCount = 0
        var isHoldingStoredIDs = false
        var heldStoredIDs: [CheckedContinuation<Void, Never>] = []
        var readFailuresByID: [NoteImageID: NoteImageError] = [:]
        var imageDataCallCount = 0
        var isHoldingImageData = false
        var heldImageData: [CheckedContinuation<Void, Never>] = []
        var isHoldingImports = false
        var heldImports: [CheckedContinuation<Void, Never>] = []
    }

    private let state: Mutex<State>

    /// - `images`: imágenes guardadas, con sus bytes.
    /// - `importResult`: lo que devuelve `importImage(_:)` si no falla.
    /// - `importFailure`, `readFailure`, `deleteFailure`, `storedIDsFailure`: el método
    ///   correspondiente lanza ese error sin cambiar nada.
    init(
        images: [NoteImageID: Data] = [:],
        importResult: NoteImage = .fixture(),
        importFailure: NoteImageError? = nil,
        readFailure: NoteImageError? = nil,
        deleteFailure: AppError? = nil,
        storedIDsFailure: AppError? = nil
    ) {
        state = Mutex(
            State(
                images: images,
                importResult: importResult,
                importFailure: importFailure,
                readFailure: readFailure,
                deleteFailure: deleteFailure,
                storedIDsFailure: storedIDsFailure
            ))
    }

    /// Los bytes recibidos por cada `importImage(_:)` que terminó bien, en orden.
    var importedData: [Data] {
        state.withLock { $0.importedData }
    }

    /// Cada conjunto pasado a `delete(_:)` que terminó bien, en orden.
    var deletedBatches: [Set<NoteImageID>] {
        state.withLock { $0.deletedBatches }
    }

    /// Veces que se llamó a `storedIDs()`, haya fallado o no.
    var storedIDsCallCount: Int {
        state.withLock { $0.storedIDsCallCount }
    }

    /// Llamadas a `storedIDs()` suspendidas por `holdStoredIDs()`.
    var heldStoredIDsCount: Int {
        state.withLock { $0.heldStoredIDs.count }
    }

    /// A partir de ahora cada `storedIDs()` queda suspendido hasta `releaseStoredIDs()`.
    func holdStoredIDs() {
        state.withLock { $0.isHoldingStoredIDs = true }
    }

    /// Deja de suspender y reanuda los `storedIDs()` retenidos.
    func releaseStoredIDs() {
        let held = state.withLock { state in
            state.isHoldingStoredIDs = false
            defer { state.heldStoredIDs = [] }
            return state.heldStoredIDs
        }
        for continuation in held { continuation.resume() }
    }

    /// Veces que se llamó a `imageData(for:)`, haya fallado o no.
    var imageDataCallCount: Int {
        state.withLock { $0.imageDataCallCount }
    }

    /// Llamadas a `imageData(for:)` suspendidas por `holdImageData()`.
    var heldImageDataCount: Int {
        state.withLock { $0.heldImageData.count }
    }

    /// `imageData(for: id)` lanza `error` (o deja de fallar con `nil`); el resto de ids no cambia.
    func failReads(of id: NoteImageID, with error: NoteImageError?) {
        state.withLock { $0.readFailuresByID[id] = error }
    }

    /// A partir de ahora cada `imageData(for:)` queda suspendido hasta `releaseImageData()`.
    func holdImageData() {
        state.withLock { $0.isHoldingImageData = true }
    }

    /// Deja de suspender y reanuda los `imageData(for:)` retenidos.
    func releaseImageData() {
        let held = state.withLock { state in
            state.isHoldingImageData = false
            defer { state.heldImageData = [] }
            return state.heldImageData
        }
        for continuation in held { continuation.resume() }
    }

    /// Llamadas a `importImage(_:)` suspendidas por `holdImports()`.
    var heldImportCount: Int {
        state.withLock { $0.heldImports.count }
    }

    /// A partir de ahora cada `importImage(_:)` queda suspendido hasta que se reanude.
    func holdImports() {
        state.withLock { $0.isHoldingImports = true }
    }

    /// Reanuda solo el último `importImage(_:)` retenido; los demás siguen esperando.
    func releaseLastImport() {
        state.withLock { $0.heldImports.popLast() }?.resume()
    }

    /// Deja de suspender y reanuda los `importImage(_:)` retenidos.
    func releaseImports() {
        let held = state.withLock { state in
            state.isHoldingImports = false
            defer { state.heldImports = [] }
            return state.heldImports
        }
        for continuation in held { continuation.resume() }
    }

    func failImports(with error: NoteImageError?) {
        state.withLock { $0.importFailure = error }
    }

    /// Lo que devolverá cada `importImage(_:)` que termine a partir de ahora.
    func setImportResult(_ image: NoteImage) {
        state.withLock { $0.importResult = image }
    }

    /// Las imágenes que siguen guardadas.
    var currentIDs: Set<NoteImageID> {
        state.withLock { Set($0.images.keys) }
    }

    func importImage(_ data: Data) async throws(NoteImageError) -> NoteImage {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let holds = state.withLock { state in
                if state.isHoldingImports { state.heldImports.append(continuation) }
                return state.isHoldingImports
            }
            if !holds { continuation.resume() }
        }
        return try state.withLock { (state) throws(NoteImageError) -> NoteImage in
            if let failure = state.importFailure { throw failure }
            state.importedData.append(data)
            state.images[state.importResult.id] = data
            return state.importResult
        }
    }

    func imageData(for id: NoteImageID) async throws(NoteImageError) -> Data {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let holds = state.withLock { state in
                state.imageDataCallCount += 1
                if state.isHoldingImageData { state.heldImageData.append(continuation) }
                return state.isHoldingImageData
            }
            if !holds { continuation.resume() }
        }
        return try state.withLock { (state) throws(NoteImageError) -> Data in
            if let failure = state.readFailure { throw failure }
            if let failure = state.readFailuresByID[id] { throw failure }
            guard let data = state.images[id] else { throw .notFound }
            return data
        }
    }

    func delete(_ ids: Set<NoteImageID>) async throws(AppError) {
        try state.withLock { (state) throws(AppError) in
            if let failure = state.deleteFailure { throw failure }
            for id in ids { state.images[id] = nil }
            state.deletedBatches.append(ids)
        }
    }

    func storedIDs() async throws(AppError) -> Set<NoteImageID> {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let holds = state.withLock { state in
                state.storedIDsCallCount += 1
                if state.isHoldingStoredIDs { state.heldStoredIDs.append(continuation) }
                return state.isHoldingStoredIDs
            }
            if !holds { continuation.resume() }
        }
        return try state.withLock { (state) throws(AppError) -> Set<NoteImageID> in
            if let failure = state.storedIDsFailure { throw failure }
            return Set(state.images.keys)
        }
    }
}
