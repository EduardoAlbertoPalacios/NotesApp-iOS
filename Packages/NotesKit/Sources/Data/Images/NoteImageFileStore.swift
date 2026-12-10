import Common
import Domain
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Guarda cada imagen como un archivo `<uuid>.<ext>` en un directorio (spec 010, plan D-8, D-9).
/// Los bytes originales se guardan sin recomprimir; solo un GIF (o PNG/WebP) animado se guarda
/// como su primer fotograma en PNG (RF-29). Es un `actor` para sacar la E/S del hilo principal.
actor NoteImageFileStore: NoteImageRepository {
    private let directory: URL
    private let fileManager: FileManager

    init(directory: URL, fileManager: FileManager = .default) {
        self.directory = directory
        self.fileManager = fileManager
    }

    // MARK: - NoteImageRepository

    func importImage(_ data: Data) throws(NoteImageError) -> NoteImage {
        let prepared = try Self.prepare(data)
        let id = NoteImageID()
        let url = directory.appending(path: "\(id.rawValue.uuidString).\(prepared.fileExtension)")
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try prepared.data.write(to: url, options: .atomic)
        } catch {
            // Límite con Foundation: `createDirectory` y `write` lanzan `any Error`; se traduce.
            throw Self.noteImageError(from: error)
        }
        return NoteImage(id: id, pixelWidth: prepared.pixelWidth, pixelHeight: prepared.pixelHeight)
    }

    func imageData(for id: NoteImageID) throws(NoteImageError) -> Data {
        let files: [URL]
        do {
            files = try storedFiles()
        } catch {
            // Límite con Foundation: listar el directorio lanza `any Error`; se traduce.
            throw Self.noteImageError(from: error)
        }
        guard let url = files.first(where: { Self.imageID(of: $0) == id }) else {
            throw .notFound
        }
        do {
            return try Data(contentsOf: url)
        } catch {
            // Límite con Foundation: `Data(contentsOf:)` lanza `any Error`; se traduce.
            throw Self.noteImageError(from: error)
        }
    }

    func delete(_ ids: Set<NoteImageID>) throws(AppError) {
        guard !ids.isEmpty else { return }
        let files: [URL]
        do {
            files = try storedFiles()
        } catch {
            // Límite con Foundation: listar el directorio lanza `any Error`; se traduce.
            if Self.noteImageError(from: error) == .notFound { return }
            throw .storageUnavailable
        }
        for url in files {
            guard let id = Self.imageID(of: url), ids.contains(id) else { continue }
            do {
                try fileManager.removeItem(at: url)
            } catch {
                // Límite con Foundation: `removeItem` lanza `any Error`. Si el archivo ya no
                // existe no hay nada que borrar; cualquier otro fallo se traduce a AppError.
                if Self.noteImageError(from: error) == .notFound { continue }
                throw .storageUnavailable
            }
        }
    }

    func storedIDs() throws(AppError) -> Set<NoteImageID> {
        let files: [URL]
        do {
            files = try storedFiles()
        } catch {
            // Límite con Foundation: listar el directorio lanza `any Error`. Si el directorio aún
            // no existe (nunca se importó una imagen) no hay imágenes guardadas.
            if Self.noteImageError(from: error) == .notFound { return [] }
            throw .storageUnavailable
        }
        return Set(files.compactMap(Self.imageID(of:)))
    }

    // MARK: - Archivos

    private func storedFiles() throws -> [URL] {
        try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    }

    /// El id de un archivo `<uuid>.<ext>`, o `nil` si el nombre no es de una imagen (por ejemplo,
    /// un temporal de una escritura atómica).
    private static func imageID(of url: URL) -> NoteImageID? {
        UUID(uuidString: url.deletingPathExtension().lastPathComponent).map(NoteImageID.init)
    }

    // MARK: - Traducción de errores

    /// Traduce un error de Foundation (`FileManager`, `Data`) a `NoteImageError` (plan D-9):
    /// sin espacio ⇒ `.notEnoughSpace`; archivo o directorio inexistente ⇒ `.notFound`;
    /// el resto ⇒ `.storage`. Función pura para poder probarla sin llenar el disco.
    static func noteImageError(from error: any Error) -> NoteImageError {
        let nsError = error as NSError
        if isOutOfSpace(nsError) { return .notEnoughSpace }
        if isNoSuchFile(nsError) { return .notFound }
        return .storage
    }

    private static func isOutOfSpace(_ error: NSError) -> Bool {
        if error.domain == NSCocoaErrorDomain && error.code == NSFileWriteOutOfSpaceError { return true }
        if error.domain == NSPOSIXErrorDomain && error.code == Int(ENOSPC) { return true }
        if let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError {
            return isOutOfSpace(underlying)
        }
        return false
    }

    private static func isNoSuchFile(_ error: NSError) -> Bool {
        if error.domain == NSCocoaErrorDomain
            && (error.code == NSFileNoSuchFileError || error.code == NSFileReadNoSuchFileError)
        {
            return true
        }
        if error.domain == NSPOSIXErrorDomain && error.code == Int(ENOENT) { return true }
        if let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError {
            return isNoSuchFile(underlying)
        }
        return false
    }

    // MARK: - Validación con ImageIO

    /// Lo que se escribe en disco para una imagen importada.
    private struct PreparedImage {
        let data: Data
        let fileExtension: String
        let pixelWidth: Int
        let pixelHeight: Int
    }

    /// Valida los datos con ImageIO y decide qué bytes guardar (plan D-9).
    private static func prepare(_ data: Data) throws(NoteImageError) -> PreparedImage {
        guard
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            CGImageSourceGetCount(source) > 0,
            CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete,
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let size = pixelSize(from: properties)
        else {
            throw .unreadable
        }
        let type = CGImageSourceGetType(source).flatMap { UTType($0 as String) }

        if CGImageSourceGetCount(source) > 1, let type, isAnimatable(type) {
            // Imagen animada: se guarda solo el primer fotograma, como PNG (RF-29).
            let firstFrame = try pngData(ofFirstFrameOf: source)
            return PreparedImage(
                data: firstFrame,
                fileExtension: UTType.png.preferredFilenameExtension ?? "png",
                pixelWidth: size.width,
                pixelHeight: size.height
            )
        }
        return PreparedImage(
            data: data,
            fileExtension: type?.preferredFilenameExtension ?? "img",
            pixelWidth: size.width,
            pixelHeight: size.height
        )
    }

    /// Formatos en los que varios fotogramas son una animación. En otros (por ejemplo, un JPEG
    /// MPO o un HEIC con varias imágenes) se guardan los bytes originales.
    private static func isAnimatable(_ type: UTType) -> Bool {
        type.conforms(to: .gif) || type.conforms(to: .png) || type.conforms(to: .webP)
    }

    /// Ancho y alto en píxeles tal como se muestra la imagen: con una orientación EXIF de 5 a 8
    /// (giros de 90°) se intercambian.
    private static func pixelSize(from properties: [CFString: Any]) -> (width: Int, height: Int)? {
        guard
            let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
            let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
            width > 0, height > 0
        else {
            return nil
        }
        let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        return (5...8).contains(orientation) ? (height, width) : (width, height)
    }

    private static func pngData(ofFirstFrameOf source: CGImageSource) throws(NoteImageError) -> Data {
        let output = NSMutableData()
        guard
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
            let destination = CGImageDestinationCreateWithData(
                output as CFMutableData,
                UTType.png.identifier as CFString,
                1,
                nil
            )
        else {
            throw .unreadable
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw .unreadable
        }
        return output as Data
    }
}
