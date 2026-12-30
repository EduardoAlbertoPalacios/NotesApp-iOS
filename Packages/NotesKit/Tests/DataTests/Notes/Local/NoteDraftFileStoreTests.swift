import Common
import Domain
import Foundation
import Testing

@testable import Data

/// Cambios sin guardar en disco (spec 016, RF-42, CL-20, CL-21, plan D-9, D-14). Cada prueba usa un
/// directorio temporal propio que no existe hasta la primera escritura y se borra al terminar.
@Suite(.timeLimit(.minutes(1)))
final class NoteDraftFileStoreTests {
    private struct FixedDateProvider: DateProvider {
        let date: Date

        func now() -> Date { date }
    }

    /// Formas de dañar el archivo de un borrador.
    enum Damage: CaseIterable, Sendable {
        case empty, notJSON, missingField, unknownColor, unknownCategory, unreadableBlocks, invalidImageBlock
    }

    /// Archivos que ahora no se pueden leer, aunque no estén dañados.
    enum Unreadable: CaseIterable, Sendable {
        case withoutPermission, folder
    }

    private let directory = URL.temporaryDirectory.appending(
        path: "NoteDraftFileStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    deinit {
        // `try?` justificado: si la prueba nunca creó el directorio, no hay nada que borrar.
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeStore(at date: Date = .fixture, initialDrafts: [NoteDraft] = []) -> NoteDraftFileStore {
        NoteDraftFileStore(
            directory: directory, initialDrafts: initialDrafts, dateProvider: FixedDateProvider(date: date))
    }

    private func makeDraft(id: UUID = UUID(), title: String = "Compras") -> NoteDraft {
        NoteDraft(id: id, isNew: false, title: title, blocks: [.text("Leche")], color: .mint, category: .work)
    }

    private func file(of draft: NoteDraft) -> URL {
        directory.appending(path: "\(draft.id.uuidString).json")
    }

    /// Nombres de los archivos del directorio.
    private func storedFileNames() throws -> Set<String> {
        Set(try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)))
    }

    /// Estropea el archivo ya escrito de `draft`.
    private func damage(_ draft: NoteDraft, _ damage: Damage) throws {
        let url = file(of: draft)
        var json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        switch damage {
        case .empty:
            return try Data().write(to: url)
        case .notJSON:
            return try Data("esto no es JSON".utf8).write(to: url)
        case .missingField:
            #expect(json.removeValue(forKey: "title") != nil)
        case .unknownColor:
            #expect(json.updateValue("ultravioleta", forKey: "color") != nil)
        case .unknownCategory:
            #expect(json.updateValue("viajes", forKey: "category") != nil)
        case .unreadableBlocks:
            #expect(json.updateValue(Data("no".utf8).base64EncodedString(), forKey: "blocks") != nil)
        case .invalidImageBlock:
            let blocks = Data(#"[{"kind":"image","text":""}]"#.utf8)
            #expect(json.updateValue(blocks.base64EncodedString(), forKey: "blocks") != nil)
        }
        try JSONSerialization.data(withJSONObject: json).write(to: url)
    }

    private func setPermissions(_ permissions: Int, of url: URL) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: permissions], ofItemAtPath: url.path(percentEncoded: false))
    }

    /// Hace que el archivo ya escrito de `draft` no se pueda leer.
    private func makeUnreadable(_ draft: NoteDraft, _ kind: Unreadable) throws {
        let url = file(of: draft)
        switch kind {
        case .withoutPermission:
            try setPermissions(0o000, of: url)
        case .folder:
            try FileManager.default.removeItem(at: url)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        }
        #expect(throws: (any Error).self) { try Data(contentsOf: url) }
    }

    private func makeDraft(images: [NoteImage]) -> NoteDraft {
        NoteDraft(
            isNew: true, blocks: images.map { .image($0) } + [.text("")], color: .yellow, category: .work)
    }

    private func makeImage() -> NoteImage {
        NoteImage(id: NoteImageID(), pixelWidth: 1_200, pixelHeight: 800)
    }

    // MARK: - Ida y vuelta

    @Test("given a complete draft when saved then another store reads it unchanged", arguments: [true, false])
    func roundTrip(isNew: Bool) async throws {
        let draft = NoteDraft(
            isNew: isNew,
            title: "Reunión 📝",
            blocks: [
                .text(.formattedFixture),
                .task(NoteTask(text: .formattedFixture, isDone: true)),
                .task(NoteTask(text: "Pan")),
                .image(NoteImage(id: NoteImageID(), pixelWidth: 1_200, pixelHeight: 800)),
                .text(""),
            ],
            color: .pink,
            category: .personal,
            isPinned: true
        )

        try await makeStore().save(draft)

        #expect(try await makeStore().drafts() == [draft])
        #expect(try storedFileNames() == ["\(draft.id.uuidString).json"])
    }

    @Test("given an empty draft without category when saved then reads it unchanged")
    func roundTripEmpty() async throws {
        let draft = NoteDraft(isNew: false, color: .yellow)
        let store = makeStore()

        try await store.save(draft)

        #expect(try await store.drafts() == [draft])
    }

    @Test("given a stored draft when saving the same note again then replaces it")
    func savingAgainReplaces() async throws {
        let store = makeStore()
        let id = UUID()
        try await store.save(makeDraft(id: id, title: "Primero"))

        try await store.save(makeDraft(id: id, title: "Segundo"))

        #expect(try await store.drafts() == [makeDraft(id: id, title: "Segundo")])
    }

    @Test("given several drafts when reading then the most recently saved comes first")
    func mostRecentFirst() async throws {
        let oldest = makeDraft(title: "Antiguo")
        let newest = makeDraft(title: "Reciente")
        let middle = makeDraft(title: "Intermedio")
        // Escritos en un orden distinto del de sus fechas.
        try await makeStore(at: .fixture.addingTimeInterval(60)).save(middle)
        try await makeStore(at: .fixture.addingTimeInterval(120)).save(newest)
        try await makeStore(at: .fixture).save(oldest)

        #expect(try await makeStore().drafts() == [newest, middle, oldest])
    }

    // MARK: - Archivos dañados (CL-21)

    @Test("given a damaged file when reading then deletes it and still returns the others", arguments: Damage.allCases)
    func damagedFileIsDeleted(kind: Damage) async throws {
        let damaged = makeDraft(title: "Dañado")
        let good = makeDraft(title: "Bueno")
        let store = makeStore()
        try await store.save(damaged)
        try await store.save(good)
        try damage(damaged, kind)

        #expect(try await store.drafts() == [good])
        #expect(try storedFileNames() == ["\(good.id.uuidString).json"])
    }

    @Test("given a damaged file that cannot be deleted when reading then still returns the others")
    func damagedFileNotDeleted() async throws {
        let image = makeImage()
        let damaged = makeDraft(title: "Dañado")
        let good = makeDraft(images: [image])
        let store = makeStore()
        try await store.save(damaged)
        try await store.save(good)
        try damage(damaged, .notJSON)
        // Sin permiso de escritura en la carpeta no se puede borrar nada de ella.
        try setPermissions(0o555, of: directory)
        // `try?` justificado: solo permite borrar la carpeta al terminar.
        defer { try? setPermissions(0o755, of: directory) }

        #expect(try await store.drafts() == [good])
        #expect(try await store.imageIDs() == [image.id])
        #expect(try storedFileNames().count == 2)
    }

    // MARK: - Archivos que ahora no se pueden leer

    @Test(
        "given an unreadable file when reading the drafts then skips it, keeps it and returns the others",
        arguments: Unreadable.allCases)
    func unreadableFileIsSkipped(kind: Unreadable) async throws {
        let unreadable = makeDraft(title: "Ilegible")
        let good = makeDraft(title: "Bueno")
        let store = makeStore()
        try await store.save(unreadable)
        try await store.save(good)
        try makeUnreadable(unreadable, kind)

        #expect(try await store.drafts() == [good])
        #expect(try storedFileNames() == ["\(unreadable.id.uuidString).json", "\(good.id.uuidString).json"])
    }

    @Test("given a file without permission when it can be read again then its draft is returned")
    func unreadableFileComesBack() async throws {
        let draft = makeDraft()
        let store = makeStore()
        try await store.save(draft)
        try makeUnreadable(draft, .withoutPermission)
        #expect(try await store.drafts().isEmpty)

        try setPermissions(0o644, of: file(of: draft))

        #expect(try await store.drafts() == [draft])
    }

    @Test(
        "given an unreadable file when reading the images then throws and keeps it (CL-20)",
        arguments: Unreadable.allCases)
    func imageIDsWithUnreadableFile(kind: Unreadable) async throws {
        let unreadable = makeDraft(images: [makeImage()])
        let good = makeDraft(images: [makeImage()])
        let store = makeStore()
        try await store.save(unreadable)
        try await store.save(good)
        try makeUnreadable(unreadable, kind)

        await #expect(throws: AppError.storageUnavailable) { try await store.imageIDs() }

        #expect(try storedFileNames() == ["\(unreadable.id.uuidString).json", "\(good.id.uuidString).json"])
    }

    // MARK: - Imágenes (CL-20)

    @Test("given several drafts when reading the images then returns those of all of them")
    func imageIDsOfAllDrafts() async throws {
        let first = makeImage()
        let shared = makeImage()
        let last = makeImage()
        let store = makeStore()
        try await store.save(makeDraft(images: [first, shared]))
        try await store.save(makeDraft(images: [shared, last]))
        try await store.save(makeDraft(title: "Sin imágenes"))

        #expect(try await store.imageIDs() == [first.id, shared.id, last.id])
    }

    @Test(
        "given a damaged file when reading the images then deletes it and returns those of the others",
        arguments: Damage.allCases)
    func imageIDsWithDamagedFile(kind: Damage) async throws {
        let image = makeImage()
        let damaged = makeDraft(images: [makeImage()])
        let good = makeDraft(images: [image])
        let store = makeStore()
        try await store.save(damaged)
        try await store.save(good)
        try damage(damaged, kind)

        #expect(try await store.imageIDs() == [image.id])
        #expect(try storedFileNames() == ["\(good.id.uuidString).json"])
    }

    @Test("given other files in the folder when reading then ignores and keeps them")
    func otherFilesAreIgnored() async throws {
        let draft = makeDraft()
        let store = makeStore()
        try await store.save(draft)
        try Data("otro".utf8).write(to: directory.appending(path: "otro.txt"))

        #expect(try await store.drafts() == [draft])
        #expect(try storedFileNames() == ["\(draft.id.uuidString).json", "otro.txt"])
    }

    // MARK: - Borrar

    @Test("given two drafts when deleting one then only the other remains")
    func deletesOne() async throws {
        let first = makeDraft()
        let second = makeDraft()
        let store = makeStore()
        try await store.save(first)
        try await store.save(second)

        try await store.delete(id: first.id)

        #expect(try await store.drafts() == [second])
    }

    @Test("given a draft that does not exist when deleting it then does not fail", arguments: [true, false])
    func deletingMissingDraft(folderExists: Bool) async throws {
        let stored = folderExists ? [makeDraft()] : []
        let store = makeStore()
        for draft in stored { try await store.save(draft) }

        try await store.delete(id: UUID())

        #expect(try await store.drafts() == stored)
    }

    // MARK: - Carpeta

    @Test("given the folder does not exist when reading then returns no drafts")
    func missingFolder() async throws {
        #expect(try await makeStore().drafts().isEmpty)
        #expect(try await makeStore().imageIDs().isEmpty)
    }

    @Test("given a saved draft then its folder is excluded from backups")
    func folderIsExcludedFromBackup() async throws {
        try await makeStore().save(makeDraft())

        let folder = URL(filePath: directory.path(percentEncoded: false), directoryHint: .isDirectory)
        #expect(try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }

    @Test("given a file in place of the folder when saving or reading then throws storage unavailable")
    func folderIsAFile() async throws {
        try Data("no es una carpeta".utf8).write(
            to: URL(filePath: directory.path(percentEncoded: false), directoryHint: .notDirectory))
        let store = makeStore()

        await #expect(throws: AppError.storageUnavailable) { try await store.save(makeDraft()) }
        // Sin poder leerlos no puede parecer que no hay borradores: se borrarían sus imágenes (D-15).
        await #expect(throws: AppError.storageUnavailable) { try await store.drafts() }
        await #expect(throws: AppError.storageUnavailable) { try await store.imageIDs() }
    }

    // MARK: - Borradores iniciales (pruebas de UI)

    @Test("given an initial draft when read and deleted then it does not come back")
    func initialDraftIsWrittenOnce() async throws {
        let draft = makeDraft()
        let store = makeStore(initialDrafts: [draft])
        #expect(try await store.drafts() == [draft])

        try await store.delete(id: draft.id)

        #expect(try await store.drafts().isEmpty)
    }
}
