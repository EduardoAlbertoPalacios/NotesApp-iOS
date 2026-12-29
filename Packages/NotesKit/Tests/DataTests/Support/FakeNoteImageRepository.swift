import Common
import Domain
import Foundation
import Synchronization

/// Imágenes en memoria para las pruebas de exportación: exportar solo lee.
final class FakeNoteImageRepository: NoteImageRepository {
    private let images: [NoteImageID: Data]
    private let failsFromRead: Int
    private let onRead: @Sendable (Int) async -> Void
    private let reads = Mutex(0)

    /// - `images`: imágenes guardadas, con sus bytes. Leer cualquier otra lanza `.notFound`.
    /// - `failsFromRead`: a partir de esa lectura (la primera es la 1) lanza `.storage`.
    /// - `onRead`: se ejecuta en cada lectura, con su número, antes de devolver los bytes.
    init(
        images: [NoteImageID: Data] = [:],
        failsFromRead: Int = .max,
        onRead: @escaping @Sendable (Int) async -> Void = { _ in }
    ) {
        self.images = images
        self.failsFromRead = failsFromRead
        self.onRead = onRead
    }

    var readCount: Int {
        reads.withLock { $0 }
    }

    func imageData(for id: NoteImageID) async throws(NoteImageError) -> Data {
        let number = reads.withLock { reads in
            reads += 1
            return reads
        }
        await onRead(number)
        if number >= failsFromRead { throw .storage }
        guard let data = images[id] else { throw .notFound }
        return data
    }

    func importImage(_ data: Data) async throws(NoteImageError) -> NoteImage {
        throw .storage
    }

    func delete(_ ids: Set<NoteImageID>) async throws(AppError) {
        throw .storageUnavailable
    }

    func storedIDs() async throws(AppError) -> Set<NoteImageID> {
        Set(images.keys)
    }
}
