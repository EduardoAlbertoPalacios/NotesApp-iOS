import Common
import Domain
import Foundation
import Testing
import UniformTypeIdentifiers

@testable import Data

/// Archivos de imagen en disco (spec 010, plan D-8, D-9, D-11; T-11). Cada prueba usa un
/// directorio temporal propio que no existe hasta la primera importación y se borra al terminar.
@Suite(.timeLimit(.minutes(1)))
final class NoteImageFileStoreTests {
    private let directory = URL.temporaryDirectory.appending(
        path: "NoteImageFileStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    deinit {
        // `try?` justificado: si la prueba nunca creó el directorio, no hay nada que borrar.
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeStore() -> NoteImageFileStore {
        NoteImageFileStore(directory: directory)
    }

    /// Nombres de los archivos del directorio.
    private func storedFileNames() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))
    }

    // MARK: - Importar

    @Test("given a PNG when importing then stores the original bytes as <uuid>.png with its pixel size")
    func importsPNG() async throws {
        let data = try #require(TestImages.png(width: 30, height: 20))
        let store = makeStore()

        let image = try await store.importImage(data)

        #expect(image.pixelWidth == 30)
        #expect(image.pixelHeight == 20)
        #expect(try storedFileNames() == ["\(image.id.rawValue.uuidString).png"])
        #expect(try await store.imageData(for: image.id) == data)
    }

    @Test("given a JPEG when importing then stores the original bytes as <uuid>.jpeg with its pixel size")
    func importsJPEG() async throws {
        let data = try #require(TestImages.jpeg(width: 40, height: 25))
        let store = makeStore()

        let image = try await store.importImage(data)

        #expect(image.pixelWidth == 40)
        #expect(image.pixelHeight == 25)
        #expect(try storedFileNames() == ["\(image.id.rawValue.uuidString).jpeg"])
        #expect(try await store.imageData(for: image.id) == data)
    }

    @Test(
        "given a HEIC when importing then stores the original bytes as <uuid>.heic with its pixel size",
        .enabled(if: TestImages.canEncodeHEIC, "El simulador no codifica HEIC")
    )
    func importsHEIC() async throws {
        let data = try #require(TestImages.heic(width: 64, height: 48))
        let store = makeStore()

        let image = try await store.importImage(data)

        #expect(image.pixelWidth == 64)
        #expect(image.pixelHeight == 48)
        #expect(try storedFileNames() == ["\(image.id.rawValue.uuidString).heic"])
        #expect(try await store.imageData(for: image.id) == data)
    }

    @Test("given a JPEG with EXIF orientation 6 when importing then width and height are swapped")
    func exifOrientationSwapsSize() async throws {
        let data = try #require(TestImages.jpeg(width: 40, height: 20, orientation: 6))

        let image = try await makeStore().importImage(data)

        #expect(image.pixelWidth == 20)
        #expect(image.pixelHeight == 40)
    }

    @Test("given a JPEG with EXIF orientation 3 (180°) when importing then the size is not swapped")
    func exifUpsideDownKeepsSize() async throws {
        let data = try #require(TestImages.jpeg(width: 40, height: 20, orientation: 3))

        let image = try await makeStore().importImage(data)

        #expect(image.pixelWidth == 40)
        #expect(image.pixelHeight == 20)
    }

    @Test("given an animated GIF when importing then stores only its first frame as a single-frame PNG (RF-29)")
    func animatedGIFStoredAsFirstFramePNG() async throws {
        let data = try #require(TestImages.gif(width: 30, height: 10, frames: 2))
        #expect(TestImages.inspect(data)?.frameCount == 2)
        let store = makeStore()

        let image = try await store.importImage(data)
        let stored = try await store.imageData(for: image.id)
        let inspected = try #require(TestImages.inspect(stored))

        #expect(image.pixelWidth == 30)
        #expect(image.pixelHeight == 10)
        #expect(inspected.frameCount == 1)
        #expect(inspected.type == .png)
        #expect(try storedFileNames() == ["\(image.id.rawValue.uuidString).png"])
    }

    @Test("given a single-frame GIF when importing then stores the original bytes as <uuid>.gif")
    func singleFrameGIFStoredUnchanged() async throws {
        let data = try #require(TestImages.gif(width: 12, height: 8, frames: 1))
        let store = makeStore()

        let image = try await store.importImage(data)

        #expect(try await store.imageData(for: image.id) == data)
        #expect(try storedFileNames() == ["\(image.id.rawValue.uuidString).gif"])
    }

    @Test(
        "given data that is not an image when importing then throws unreadable and stores nothing (RF-52)",
        arguments: [Data(), Data("no soy una imagen".utf8), Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])]
    )
    func garbageIsUnreadable(data: Data) async throws {
        let store = makeStore()

        await #expect(throws: NoteImageError.unreadable) {
            try await store.importImage(data)
        }
        #expect(try await store.storedIDs().isEmpty)
    }

    @Test("given two imports of the same bytes when importing then each gets its own id and file")
    func eachImportHasItsOwnID() async throws {
        let data = try #require(TestImages.png(width: 4, height: 4))
        let store = makeStore()

        let first = try await store.importImage(data)
        let second = try await store.importImage(data)

        #expect(first.id != second.id)
        #expect(try await store.storedIDs() == [first.id, second.id])
    }

    @Test("given the directory path is taken by a file when importing then throws storage")
    func importIntoBlockedDirectoryIsStorageError() async throws {
        try Data("ocupado".utf8).write(to: directory)
        let data = try #require(TestImages.png(width: 4, height: 4))
        let store = makeStore()

        await #expect(throws: NoteImageError.storage) {
            try await store.importImage(data)
        }
    }

    // MARK: - Leer

    @Test("given an id that was never imported when reading then throws notFound")
    func missingIDIsNotFound() async throws {
        let data = try #require(TestImages.png(width: 4, height: 4))
        let store = makeStore()
        _ = try await store.importImage(data)

        await #expect(throws: NoteImageError.notFound) {
            try await store.imageData(for: NoteImageID())
        }
    }

    @Test("given the directory does not exist yet when reading then throws notFound")
    func missingDirectoryIsNotFound() async {
        let store = makeStore()

        await #expect(throws: NoteImageError.notFound) {
            try await store.imageData(for: NoteImageID())
        }
    }

    // MARK: - Borrar

    @Test("given stored images when deleting some ids and an unknown one then removes those and ignores the unknown")
    func deleteRemovesGivenIDsAndIgnoresMissing() async throws {
        let data = try #require(TestImages.png(width: 4, height: 4))
        let store = makeStore()
        let kept = try await store.importImage(data)
        let removed = try await store.importImage(data)

        try await store.delete([removed.id, NoteImageID()])

        #expect(try await store.storedIDs() == [kept.id])
        #expect(try storedFileNames() == ["\(kept.id.rawValue.uuidString).png"])
        await #expect(throws: NoteImageError.notFound) {
            try await store.imageData(for: removed.id)
        }
    }

    @Test("given the directory does not exist when deleting then does nothing and does not throw")
    func deleteWithMissingDirectoryDoesNothing() async throws {
        let store = makeStore()

        try await store.delete([NoteImageID()])

        #expect(FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)) == false)
    }

    @Test("given stored images when deleting an empty set then keeps all")
    func deleteEmptySetKeepsAll() async throws {
        let data = try #require(TestImages.png(width: 4, height: 4))
        let store = makeStore()
        let image = try await store.importImage(data)

        try await store.delete([])

        #expect(try await store.storedIDs() == [image.id])
    }

    // MARK: - Listar

    @Test("given the directory does not exist when listing then returns no ids")
    func storedIDsWithMissingDirectoryIsEmpty() async throws {
        #expect(try await makeStore().storedIDs().isEmpty)
    }

    @Test("given files whose names are not UUIDs when listing then ignores them")
    func storedIDsIgnoresForeignFiles() async throws {
        let data = try #require(TestImages.png(width: 4, height: 4))
        let store = makeStore()
        let image = try await store.importImage(data)
        try Data("x".utf8).write(to: directory.appending(path: "notas.txt"))
        try Data("x".utf8).write(to: directory.appending(path: ".dat.nosync1234.tmp"))
        try Data("x".utf8).write(to: directory.appending(path: "123-no-uuid.png"))

        #expect(try await store.storedIDs() == [image.id])
    }

    @Test("given the directory path is taken by a file when listing then throws storageUnavailable")
    func storedIDsOnBlockedDirectoryIsStorageUnavailable() async throws {
        try Data("ocupado".utf8).write(to: directory)
        let store = makeStore()

        await #expect(throws: AppError.storageUnavailable) {
            try await store.storedIDs()
        }
    }

    // MARK: - DataAssembly

    @Test("given DataAssembly with a directory when importing then the repository stores the image there (D-11)")
    func assemblyUsesGivenDirectory() async throws {
        let data = try #require(TestImages.jpeg(width: 8, height: 6))
        let repository = DataAssembly.makeNoteImageRepository(directory: directory)

        let image = try await repository.importImage(data)

        #expect(try storedFileNames() == ["\(image.id.rawValue.uuidString).jpeg"])
        #expect(try await repository.imageData(for: image.id) == data)
        #expect(try await repository.storedIDs() == [image.id])
    }
}

/// Traducción de errores de Foundation como función pura (plan 010, D-9): la falta de espacio
/// no se puede provocar en una prueba.
struct NoteImageFileStoreErrorMappingTests {
    private static let enospc = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))
    private static let enoent = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOENT))

    @Test(
        "given an out of space error when translating then is notEnoughSpace (RF-54)",
        arguments: [
            NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError),
            enospc,
            NSError(
                domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError, userInfo: [NSUnderlyingErrorKey: enospc]),
            NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteUnknownError,
                userInfo: [
                    NSUnderlyingErrorKey: NSError(
                        domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError,
                        userInfo: [NSUnderlyingErrorKey: enospc])
                ]
            ),
        ]
    )
    func outOfSpace(error: NSError) {
        #expect(NoteImageFileStore.noteImageError(from: error) == .notEnoughSpace)
    }

    @Test("given a Swift CocoaError fileWriteOutOfSpace when translating then is notEnoughSpace")
    func cocoaErrorOutOfSpace() {
        #expect(NoteImageFileStore.noteImageError(from: CocoaError(.fileWriteOutOfSpace)) == .notEnoughSpace)
    }

    @Test(
        "given a no such file error when translating then is notFound",
        arguments: [
            enoent,
            NSError(domain: NSCocoaErrorDomain, code: NSFileNoSuchFileError),
            NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoSuchFileError),
            NSError(domain: NSCocoaErrorDomain, code: NSFileReadUnknownError, userInfo: [NSUnderlyingErrorKey: enoent]),
        ]
    )
    func noSuchFile(error: NSError) {
        #expect(NoteImageFileStore.noteImageError(from: error) == .notFound)
    }

    @Test(
        "given any other error when translating then is storage",
        arguments: [
            NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError),
            NSError(domain: NSPOSIXErrorDomain, code: Int(EACCES)),
            NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError),
            NSError(domain: "OtroDominio", code: Int(ENOSPC)),
            NSError(domain: "OtroDominio", code: Int(ENOENT)),
        ]
    )
    func otherErrors(error: NSError) {
        #expect(NoteImageFileStore.noteImageError(from: error) == .storage)
    }

    @Test("given a Swift error that is not from Foundation when translating then is storage")
    func swiftError() {
        struct Unexpected: Error {}

        #expect(NoteImageFileStore.noteImageError(from: Unexpected()) == .storage)
    }
}
