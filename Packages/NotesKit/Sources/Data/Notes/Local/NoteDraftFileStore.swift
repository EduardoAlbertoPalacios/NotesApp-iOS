import Common
import Domain
import Foundation

/// Guarda los cambios sin guardar de cada nota en un archivo `<uuid>.json` (spec 016, plan D-9). Van
/// fuera de SwiftData para no mezclarlos con las notas guardadas ni cambiar su esquema.
actor NoteDraftFileStore: NoteDraftRepository {
    private struct DraftDTO: Codable {
        let id: UUID
        let isNew: Bool
        let title: String
        /// Los bloques, con la misma codificación que en las notas guardadas.
        let blocks: Data
        let color: String
        let category: String?
        let isPinned: Bool
        let savedAt: Date
    }

    private let directory: URL
    private let dateProvider: any DateProvider
    private let fileManager: FileManager
    /// Borradores con los que empieza en pruebas de UI; se escriben en la primera lectura.
    private var initialDrafts: [NoteDraft]

    init(
        directory: URL, initialDrafts: [NoteDraft] = [], dateProvider: any DateProvider,
        fileManager: FileManager = .default
    ) {
        self.directory = directory
        self.initialDrafts = initialDrafts
        self.dateProvider = dateProvider
        self.fileManager = fileManager
    }

    // MARK: - NoteDraftRepository

    func drafts() throws(AppError) -> [NoteDraft] {
        try storedDrafts(skippingUnreadable: true)
    }

    func imageIDs() throws(AppError) -> Set<NoteImageID> {
        try storedDrafts(skippingUnreadable: false).reduce(into: []) { $0.formUnion($1.imageIDs) }
    }

    private func storedDrafts(skippingUnreadable: Bool) throws(AppError) -> [NoteDraft] {
        let pending = initialDrafts
        initialDrafts = []
        for draft in pending { try save(draft) }
        let files: [URL]
        do {
            files = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        } catch {
            // Límite con Foundation. Si el directorio aún no existe, nunca se conservó ningún borrador.
            if Self.isNoSuchFile(error) { return [] }
            throw .storageUnavailable
        }
        var found: [(draft: NoteDraft, savedAt: Date)] = []
        for url in files where url.pathExtension == Self.fileExtension {
            let data: Data
            do {
                data = try Data(contentsOf: url)
            } catch {
                // Límite con Foundation. No poder leerlo ahora no significa que esté dañado: no se borra.
                if skippingUnreadable || Self.isNoSuchFile(error) { continue }
                throw .storageUnavailable
            }
            do {
                found.append(try Self.decode(data))
            } catch {
                // `error` es `AppError.corruptedData`: no hay nada que recuperar y se borra (CL-21).
                // `try?` justificado: si no se puede borrar, no impide leer los demás.
                try? remove(url)
            }
        }
        return found.sorted { $0.savedAt > $1.savedAt }.map(\.draft)
    }

    func save(_ draft: NoteDraft) throws(AppError) {
        let data = try Self.encode(draft, savedAt: dateProvider.now())
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            var folder = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try folder.setResourceValues(values)
            try data.write(to: file(for: draft.id), options: .atomic)
        } catch {
            // Límite con Foundation: crear la carpeta o escribir lanza `any Error`; se traduce.
            throw .storageUnavailable
        }
    }

    func delete(id: UUID) throws(AppError) {
        try remove(file(for: id))
    }

    // MARK: - Archivos

    private static let fileExtension = "json"

    private func file(for id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).\(Self.fileExtension)")
    }

    private func remove(_ url: URL) throws(AppError) {
        do {
            try fileManager.removeItem(at: url)
        } catch {
            // Límite con Foundation. Si ya no existe, no hay nada que borrar.
            if Self.isNoSuchFile(error) { return }
            throw .storageUnavailable
        }
    }

    private static func isNoSuchFile(_ error: any Error) -> Bool {
        let code = (error as? CocoaError)?.code
        return code == .fileNoSuchFile || code == .fileReadNoSuchFile
    }

    // MARK: - Codificación

    private static func encode(_ draft: NoteDraft, savedAt: Date) throws(AppError) -> Data {
        let dto = DraftDTO(
            id: draft.id,
            isNew: draft.isNew,
            title: draft.title,
            blocks: try NoteBlocksCoder.encode(draft.blocks),
            color: draft.color.rawValue,
            category: draft.category?.rawValue,
            isPinned: draft.isPinned,
            savedAt: savedAt
        )
        do {
            return try JSONEncoder().encode(dto)
        } catch {
            // Límite con Foundation: JSONEncoder lanza `any Error`; se traduce a AppError.
            throw .corruptedData
        }
    }

    private static func decode(_ data: Data) throws(AppError) -> (draft: NoteDraft, savedAt: Date) {
        let dto: DraftDTO
        do {
            dto = try JSONDecoder().decode(DraftDTO.self, from: data)
        } catch {
            // Límite con Foundation: JSONDecoder lanza `any Error`; se traduce a AppError.
            throw .corruptedData
        }
        guard let color = NoteColor(rawValue: dto.color) else { throw .corruptedData }
        var category: NoteCategory?
        if let rawValue = dto.category {
            guard let known = NoteCategory(rawValue: rawValue) else { throw .corruptedData }
            category = known
        }
        let draft = NoteDraft(
            id: dto.id,
            isNew: dto.isNew,
            title: dto.title,
            blocks: try NoteBlocksCoder.decode(dto.blocks),
            color: color,
            category: category,
            isPinned: dto.isPinned
        )
        return (draft, dto.savedAt)
    }
}
