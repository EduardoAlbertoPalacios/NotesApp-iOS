import Foundation

/// Lo que se exporta de una nota, con los textos ya escritos (spec 015, plan D-1): se crea al tocar
/// "Exportar", así que un cambio posterior en la nota no afecta a la exportación (CL-21).
public struct NoteExportDocument: Equatable, Sendable {
    /// Nombre del PDF, con su extensión (RF-39).
    public let fileName: String
    /// Encabezado; `nil` si la nota no tiene título (RF-44, RF-45).
    public let title: String?
    /// Categoría y fecha de última edición, bajo el encabezado (RF-46, RF-47).
    public let details: String
    public let blocks: [NoteBlock]

    public init(fileName: String, title: String?, details: String, blocks: [NoteBlock]) {
        self.fileName = fileName
        self.title = title
        self.details = details
        self.blocks = blocks
    }
}

/// Un archivo ya preparado, a la espera de que el usuario elija dónde guardarlo.
public struct NoteExport: Equatable, Sendable {
    /// El PDF de una sola nota, o el .zip con uno por nota (RF-27, RF-28). Está en el almacenamiento
    /// temporal de la app hasta que se llama a `DiscardNoteExportUseCase` (RF-37).
    public let url: URL
    public let noteCount: Int
    /// Alguna imagen no se pudo leer y falta en su PDF (RF-61, RF-62).
    public let hasMissingImages: Bool

    public init(url: URL, noteCount: Int, hasMissingImages: Bool) {
        self.url = url
        self.noteCount = noteCount
        self.hasMissingImages = hasMissingImages
    }
}

/// Fallos al preparar una exportación (RF-33, RF-35).
public enum NoteExportError: Error, Equatable, Sendable {
    /// No hay espacio en el dispositivo para preparar el archivo (CL-17).
    case notEnoughSpace
    /// Cualquier otro fallo.
    case failed
}

/// Genera los archivos de una exportación (spec 015, plan D-5).
public protocol NoteExporter: Sendable {
    /// Prepara un PDF si hay un documento, o un .zip llamado `archiveName` si hay más. O se preparan
    /// todos o ninguno (RF-35). Devuelve `nil` si se cancela la tarea. Si falla o se cancela no deja archivos.
    func prepare(
        _ documents: [NoteExportDocument], archiveName: String
    ) async throws(NoteExportError) -> NoteExport?

    /// Borra los archivos preparados (RF-37).
    func discard(_ export: NoteExport) async
}
