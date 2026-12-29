import Domain
import Foundation

/// Prepara los archivos de una exportación en el directorio temporal (spec 015, plan D-16 a D-18).
/// Nada se escribe en el destino del usuario: de eso se encarga el selector del sistema (RF-25).
actor NoteExportFileStore: NoteExporter {
    /// Carpeta de todas las exportaciones; cada una usa una subcarpeta propia, así dos ventanas no
    /// se pisan.
    private let directory: URL
    private let renderer: NotePDFRenderer
    private let fileManager: FileManager
    private var hasRemovedLeftovers = false

    init(directory: URL, images: any NoteImageRepository, fileManager: FileManager = .default) {
        self.directory = directory
        renderer = NotePDFRenderer(images: images)
        self.fileManager = fileManager
    }

    func prepare(
        _ documents: [NoteExportDocument], archiveName: String
    ) async throws(NoteExportError) -> NoteExport? {
        guard !documents.isEmpty else { throw .failed }
        removeLeftovers()
        let folder = directory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        do {
            guard let export = try await write(documents, archiveName: archiveName, in: folder) else {
                remove(folder)
                return nil
            }
            return export
        } catch {
            // `error` es `NoteExportError` (typed throws): se limpia y se vuelve a lanzar (RF-35, RF-37).
            remove(folder)
            throw error
        }
    }

    func discard(_ export: NoteExport) {
        remove(export.url.deletingLastPathComponent())
    }

    // MARK: - Privado

    private func write(
        _ documents: [NoteExportDocument], archiveName: String, in folder: URL
    ) async throws(NoteExportError) -> NoteExport? {
        let isSingle = documents.count == 1
        // El .zip lleva los PDF dentro de una carpeta con su mismo nombre (plan D-16).
        let archive = folder.appending(path: archiveName, directoryHint: .notDirectory)
        let pdfFolder =
            isSingle
            ? folder
            : folder.appending(path: archive.deletingPathExtension().lastPathComponent, directoryHint: .isDirectory)
        do {
            try fileManager.createDirectory(at: pdfFolder, withIntermediateDirectories: true)
        } catch {
            // Límite con Foundation: `createDirectory` lanza `any Error`; se traduce.
            throw Self.exportError(from: error)
        }

        var hasMissingImages = false
        for document in documents {
            guard !Task.isCancelled else { return nil }
            let url = pdfFolder.appending(path: document.fileName, directoryHint: .notDirectory)
            guard let isMissingImages = try await renderer.render(document, to: url) else { return nil }
            hasMissingImages = hasMissingImages || isMissingImages
        }
        guard !Task.isCancelled else { return nil }

        let url: URL
        if isSingle {
            url = pdfFolder.appending(path: documents[0].fileName, directoryHint: .notDirectory)
        } else {
            try zip(pdfFolder, to: archive)
            remove(pdfFolder)
            url = archive
        }
        guard !Task.isCancelled else { return nil }
        return NoteExport(url: url, noteCount: documents.count, hasMissingImages: hasMissingImages)
    }

    /// iOS comprime una carpeta al pedirla "para subir"; el resultado solo existe dentro del bloque.
    private func zip(_ folder: URL, to destination: URL) throws(NoteExportError) {
        var coordinationError: NSError?
        var copyError: (any Error)?
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &coordinationError) {
            url in
            do {
                try fileManager.copyItem(at: url, to: destination)
                try ZipFileNames.markAsUTF8(destination)
            } catch {
                // Límite con Foundation: copiar y escribir lanzan `any Error`; se traduce fuera del bloque.
                copyError = error
            }
        }
        if let error = coordinationError ?? copyError {
            throw Self.exportError(from: error)
        }
    }

    /// Lo que dejara una exportación si la app se cerró a medias. Solo la primera vez: después puede
    /// haber otra exportación en marcha.
    private func removeLeftovers() {
        guard !hasRemovedLeftovers else { return }
        hasRemovedLeftovers = true
        remove(directory)
    }

    private func remove(_ url: URL) {
        // `try?` justificado: la carpeta puede no existir, y si no se puede borrar está en el directorio
        // temporal, que el sistema limpia; no hay nada que el usuario pueda hacer.
        try? fileManager.removeItem(at: url)
    }

    static func exportError(from error: any Error) -> NoteExportError {
        NoteImageFileStore.noteImageError(from: error) == .notEnoughSpace ? .notEnoughSpace : .failed
    }
}
