import Foundation
import Testing

@testable import Data

/// Indicador de nombres en UTF-8 de un .zip (spec 015, plan D-16).
final class ZipFileNamesTests {
    private static let utf8Flag = 0x800

    /// Carpeta de la prueba.
    private let root = URL.temporaryDirectory.appending(
        path: "ZipFileNamesTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    init() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        // `try?` justificado: es limpieza de un directorio temporal único de esta prueba.
        try? FileManager.default.removeItem(at: root)
    }

    /// Un .zip tal como lo crea el sistema, sin pasar por `ZipFileNames`.
    private func systemZip() throws -> Data {
        let folder = root.appending(path: "Notas", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in ["Canción.txt", "🎵.txt", "Lista.txt"] {
            try Data(repeating: 65, count: 500).write(to: folder.appending(path: name))
        }
        var coordinationError: NSError?
        var result: Result<Data, any Error>?
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &coordinationError) {
            url in
            result = Result { try Data(contentsOf: url) }
        }
        if let coordinationError { throw coordinationError }
        return try #require(result).get()
    }

    private func write(_ data: Data) throws -> URL {
        let url = root.appending(path: "archivo.zip")
        try data.write(to: url)
        return url
    }

    private func expectUntouched(_ data: Data, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let url = try write(data)

        #expect(try !ZipFileNames.markAsUTF8(url), sourceLocation: sourceLocation)
        #expect(try Data(contentsOf: url) == data, sourceLocation: sourceLocation)
    }

    @Test("given a zip when marking then only that flag changes, in the index and in the header of every entry")
    func marksEveryEntry() throws {
        let original = try systemZip()
        let entries = try #require(ZipListing.entries(of: original))
        #expect(entries.count >= 3)
        var expected = original
        for entry in entries {
            // El bit 11 está en el segundo byte de las marcas.
            expected[entry.indexFlagsOffset + 1] |= UInt8(Self.utf8Flag >> 8)
            expected[entry.headerFlagsOffset + 1] |= UInt8(Self.utf8Flag >> 8)
        }
        let url = try write(original)

        #expect(try ZipFileNames.markAsUTF8(url))

        let marked = try Data(contentsOf: url)
        #expect(marked == expected)
        #expect(ZipListing.entryNames(of: marked) == entries.map(\.name))
    }

    @Test("given a zip already marked when marking again then stays the same")
    func markingTwice() throws {
        let url = try write(try systemZip())
        try ZipFileNames.markAsUTF8(url)
        let once = try Data(contentsOf: url)

        #expect(try ZipFileNames.markAsUTF8(url))
        #expect(try Data(contentsOf: url) == once)
    }

    @Test("given an empty file when marking then returns false and leaves it alone")
    func emptyFile() throws {
        try expectUntouched(Data())
    }

    @Test("given a file that is not a zip when marking then returns false and leaves it alone", arguments: [5, 5_000])
    func notAZip(length: Int) throws {
        try expectUntouched(Data(repeating: 80, count: length))
    }

    @Test("given a zip cut at the end when marking then returns false and leaves it alone")
    func truncatedAtTheEnd() throws {
        let zip = try systemZip()

        for length in [zip.count - 1, zip.count - 21, zip.count - 22, zip.count / 2, 30] {
            try expectUntouched(Data(zip.prefix(length)))
        }
    }

    @Test("given a zip with its start missing when marking then returns false and leaves it alone")
    func truncatedAtTheStart() throws {
        let zip = try systemZip()

        for missing in [1, 100, zip.count - 22] {
            try expectUntouched(Data(zip.dropFirst(missing)))
        }
    }

    @Test("given a zip whose last entry is damaged when marking then the other entries are not marked either")
    func damagedLastEntry() throws {
        let zip = try systemZip()
        let last = try #require(ZipListing.entries(of: zip)?.last)
        var damagedHeader = zip
        damagedHeader[last.headerFlagsOffset - 6] = 0
        var damagedIndex = zip
        damagedIndex[last.indexFlagsOffset - 8] = 0

        try expectUntouched(damagedHeader)
        try expectUntouched(damagedIndex)
    }
}
