import Domain
import Foundation
import PDFKit
import Testing

@testable import Data

/// Archivos de una exportación (spec 015, RF-21, RF-27, RF-28, RF-35, RF-37; plan D-16 a D-18).
@Suite(.timeLimit(.minutes(1)))
final class NoteExportFileStoreTests {
    /// Carpeta de la prueba; las exportaciones van dentro.
    private let root = URL.temporaryDirectory.appending(
        path: "NoteExportFileStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private let archiveName = "Notas 2026-12-28 16.05.zip"

    private var directory: URL {
        root.appending(path: "NoteExports", directoryHint: .isDirectory)
    }

    init() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        // `try?` justificado: es limpieza de un directorio temporal único de esta prueba.
        try? FileManager.default.removeItem(at: root)
    }

    private func makeStore(images: FakeNoteImageRepository = FakeNoteImageRepository()) -> NoteExportFileStore {
        NoteExportFileStore(directory: directory, images: images)
    }

    /// Todo lo que queda en la carpeta de las exportaciones, también dentro de subcarpetas.
    private func remainingItems() throws -> [String] {
        guard exists(directory) else { return [] }
        return try FileManager.default.subpathsOfDirectory(atPath: directory.path(percentEncoded: false))
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    // MARK: - Una nota

    @Test("given one note when preparing then the file is its PDF, with its name (RF-27)")
    func singlePDF() async throws {
        let export = try #require(
            try await makeStore().prepare(
                [.fixture(fileName: "Canción 🎵.pdf", title: "Canción 🎵")], archiveName: archiveName))

        #expect(export.url.lastPathComponent == "Canción 🎵.pdf")
        #expect(export.noteCount == 1)
        #expect(!export.hasMissingImages)
        #expect(PDFDocument(url: export.url)?.pageCount == 1)
        #expect(
            try FileManager.default.contentsOfDirectory(
                atPath: export.url.deletingLastPathComponent().path(percentEncoded: false)) == ["Canción 🎵.pdf"])
    }

    @Test("given an unreadable image in one note when preparing then the export reports it (RF-62)")
    func reportsMissingImages() async throws {
        let broken = NoteExportDocument.fixture(
            fileName: "B.pdf", blocks: [.image(NoteImage(pixelWidth: 10, pixelHeight: 10))])
        let store = makeStore()

        let single = try await store.prepare([broken], archiveName: archiveName)
        // No es la última: las demás no lo ocultan.
        let several = try await store.prepare(
            [.fixture(fileName: "A.pdf"), broken, .fixture(fileName: "C.pdf")], archiveName: archiveName)

        #expect(single?.hasMissingImages == true)
        #expect(several?.hasMissingImages == true)
    }

    // MARK: - .zip

    @Test("given several notes when preparing then the file is a zip with one PDF each (RF-28)")
    func zip() async throws {
        let names = ["Compra.pdf", "Canción ñandú.pdf", "👨‍👩‍👧‍👦 familia.pdf"]

        let export = try #require(
            try await makeStore().prepare(names.map { .fixture(fileName: $0) }, archiveName: archiveName))

        #expect(export.url.lastPathComponent == archiveName)
        #expect(export.noteCount == 3)
        #expect(!export.hasMissingImages)
        let data = try Data(contentsOf: export.url)
        #expect(data.prefix(2) == Data("PK".utf8))
        for name in names {
            // iOS guarda en el .zip las tildes separadas de su letra: es el mismo nombre.
            #expect(data.range(of: Data(name.decomposedStringWithCanonicalMapping.utf8)) != nil)
        }
        let entries = try #require(ZipListing.entryNames(of: data))
        #expect(Set(entries.filter { $0.hasSuffix(".pdf") }) == Set(names.map { "Notas 2026-12-28 16.05/\($0)" }))
        #expect(entries.filter { $0.hasSuffix(".pdf") }.count == 3)
        // Los PDF sueltos ya no hacen falta.
        #expect(
            try FileManager.default.contentsOfDirectory(
                atPath: export.url.deletingLastPathComponent().path(percentEncoded: false)) == [archiveName])
    }

    @Test("given a prepared zip when reading its entries then all say their names are in UTF-8 (D-16)")
    func zipNamesAreMarkedAsUTF8() async throws {
        let names = ["Compra.pdf", "Canción ñandú.pdf", "👨‍👩‍👧‍👦 familia.pdf"]

        let export = try #require(
            try await makeStore().prepare(names.map { .fixture(fileName: $0) }, archiveName: archiveName))

        let entries = try #require(ZipListing.entries(of: try Data(contentsOf: export.url)))
        #expect(entries.count >= 3)
        for entry in entries {
            #expect(entry.indexFlags & 0x800 == 0x800, "\(entry.name)")
            #expect(entry.headerFlags & 0x800 == 0x800, "\(entry.name)")
        }
    }

    // MARK: - Fallos

    @Test("given no notes when preparing then throws failed and leaves nothing")
    func noDocuments() async throws {
        let store = makeStore()

        await #expect(throws: NoteExportError.failed) {
            try await store.prepare([], archiveName: "Notas.zip")
        }
        #expect(try remainingItems().isEmpty)
    }

    @Test(
        "given a note whose PDF cannot be written when preparing then all fails and leaves nothing (RF-35)",
        arguments: 0..<3)
    func oneNoteFails(position: Int) async throws {
        // Más de lo que admite el sistema de archivos.
        let tooLong = String(repeating: "a", count: 300) + ".pdf"
        let documents = (0..<3).map {
            NoteExportDocument.fixture(fileName: $0 == position ? tooLong : "\($0).pdf")
        }
        let store = makeStore()

        await #expect(throws: NoteExportError.failed) {
            try await store.prepare(documents, archiveName: "Notas.zip")
        }
        #expect(try remainingItems().isEmpty)
    }

    @Test("given a zip that cannot be written when preparing then fails and leaves nothing (RF-37)")
    func zipFails() async throws {
        let store = makeStore()

        await #expect(throws: NoteExportError.failed) {
            try await store.prepare(
                [.fixture(fileName: "A.pdf"), .fixture(fileName: "B.pdf")], archiveName: "no-existe/Notas.zip")
        }
        #expect(try remainingItems().isEmpty)
    }

    @Test("given a folder that cannot be created when preparing then throws failed")
    func blockedDirectory() async throws {
        let file = root.appending(path: "ocupado")
        try Data("ocupado".utf8).write(to: file)
        let store = NoteExportFileStore(directory: file.appending(path: "dentro"), images: FakeNoteImageRepository())

        await #expect(throws: NoteExportError.failed) {
            try await store.prepare([.fixture()], archiveName: "Notas.zip")
        }
    }

    @Test("given a Foundation error when translating then only the lack of space is told apart (CL-17)")
    func errorTranslation() {
        let noSpace = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))

        #expect(NoteExportFileStore.exportError(from: CocoaError(.fileWriteOutOfSpace)) == .notEnoughSpace)
        #expect(NoteExportFileStore.exportError(from: noSpace) == .notEnoughSpace)
        #expect(NoteExportFileStore.exportError(from: CocoaError(.fileWriteNoPermission)) == .failed)
        #expect(NoteExportFileStore.exportError(from: CocoaError(.fileNoSuchFile)) == .failed)
    }

    // MARK: - Cancelar

    @Test("given a cancelled task when preparing then returns nil and leaves nothing (RF-21)", arguments: [1, 2])
    func cancelledBeforeStarting(count: Int) async throws {
        let store = makeStore()
        let documents = (0..<count).map { NoteExportDocument.fixture(fileName: "\($0).pdf") }

        let export = try await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await store.prepare(documents, archiveName: "Notas.zip")
        }.value

        #expect(export == nil)
        #expect(try remainingItems().isEmpty)
    }

    /// Cada nota lee su imagen dos veces: al comprobarla y al dibujarla.
    @Test(
        "given an export in progress when cancelling at any image then returns nil and leaves nothing (RF-21, D-18)",
        arguments: [(1, 1), (1, 2), (2, 1), (2, 2), (2, 3), (2, 4)]
    )
    func cancelledInProgress(noteCount: Int, read: Int) async throws {
        let image = NoteImage(pixelWidth: 10, pixelHeight: 10)
        let repository = FakeNoteImageRepository(
            images: [image.id: try #require(TestImages.png(width: 10, height: 10))],
            onRead: { number in
                if number == read { withUnsafeCurrentTask { $0?.cancel() } }
            })
        let store = makeStore(images: repository)
        let documents = (0..<noteCount).map {
            NoteExportDocument.fixture(fileName: "\($0).pdf", blocks: [.image(image)])
        }

        let export = try await Task { try await store.prepare(documents, archiveName: "Notas.zip") }.value

        #expect(export == nil)
        #expect(repository.readCount == read)
        #expect(try remainingItems().isEmpty)
    }

    @Test("given a cancelled export when preparing again then works")
    func exportAfterCancelling() async throws {
        let store = makeStore()
        _ = try await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await store.prepare([.fixture()], archiveName: "Notas.zip")
        }.value

        let export = try #require(try await store.prepare([.fixture()], archiveName: archiveName))

        #expect(exists(export.url))
    }

    // MARK: - Borrar

    @Test("given two prepared exports when discarding one then only its files are removed (RF-37)")
    func discard() async throws {
        let store = makeStore()
        let pdf = try #require(try await store.prepare([.fixture()], archiveName: archiveName))
        let zip = try #require(
            try await store.prepare(
                [.fixture(fileName: "A.pdf"), .fixture(fileName: "B.pdf")], archiveName: archiveName))

        await store.discard(pdf)

        #expect(!exists(pdf.url))
        #expect(exists(zip.url))

        await store.discard(zip)
        // Dos veces no falla.
        await store.discard(zip)

        #expect(try remainingItems().isEmpty)
    }

    @Test("given files from another launch when preparing then only the first export removes them (D-17)")
    func removesLeftovers() async throws {
        let old = directory.appending(path: "vieja", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: old.appending(path: "Nota.pdf"))
        let store = makeStore()

        let first = try #require(try await store.prepare([.fixture()], archiveName: archiveName))

        #expect(!exists(old))

        let second = try #require(try await store.prepare([.fixture()], archiveName: archiveName))

        #expect(exists(first.url))
        #expect(exists(second.url))
    }

    // MARK: - A la vez

    @Test("given two exports with the same names at the same time when preparing then each has its own files (D-17)")
    func simultaneousExports() async throws {
        let image = NoteImage(pixelWidth: 10, pixelHeight: 10)
        // Ninguna sigue hasta que las dos están a medias.
        let rendezvous = Rendezvous(count: 2)
        let store = makeStore(
            images: FakeNoteImageRepository(
                images: [image.id: try #require(TestImages.png(width: 10, height: 10))],
                onRead: { _ in await rendezvous.arrive() }))

        async let first = store.prepare(
            [.fixture(title: "Primera", blocks: [.image(image)])], archiveName: "Notas.zip")
        async let second = store.prepare(
            [.fixture(title: "Segunda", blocks: [.image(image)])], archiveName: "Notas.zip")
        let exports = try await (#require(first), #require(second))

        #expect(exports.0.url != exports.1.url)
        #expect(PDFDocument(url: exports.0.url)?.string?.contains("Primera") == true)
        #expect(PDFDocument(url: exports.1.url)?.string?.contains("Segunda") == true)
    }

    // MARK: - DataAssembly

    @Test("given DataAssembly with a directory when preparing then the export is inside it")
    func assembly() async throws {
        let image = NoteImage(pixelWidth: 10, pixelHeight: 10)
        let images = FakeNoteImageRepository(images: [image.id: try #require(TestImages.png(width: 10, height: 10))])
        let exporter = DataAssembly.makeNoteExporter(images: images, directory: directory)

        let export = try #require(
            try await exporter.prepare([.fixture(blocks: [.image(image)])], archiveName: archiveName))

        #expect(try remainingItems().contains { $0.hasSuffix("/Nota.pdf") })
        #expect(!export.hasMissingImages)

        await exporter.discard(export)

        #expect(try remainingItems().isEmpty)
    }
}
