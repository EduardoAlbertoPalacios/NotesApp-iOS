import Foundation

/// Identificador de una imagen guardada (spec 010, plan D-1).
public struct NoteImageID: Hashable, Sendable {
    public let rawValue: UUID

    public init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

/// Una imagen dentro del contenido de una nota (spec 010, plan D-1). La nota solo guarda la
/// referencia y el tamaño en píxeles: los bytes viven en `NoteImageRepository`. Con el tamaño,
/// el editor y la tarjeta reservan el hueco antes de cargar la imagen (RF-26, RF-27, RF-50).
public struct NoteImage: Hashable, Sendable {
    public let id: NoteImageID
    public let pixelWidth: Int
    public let pixelHeight: Int

    public init(id: NoteImageID = NoteImageID(), pixelWidth: Int, pixelHeight: Int) {
        self.id = id
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
    }
}

/// Fallos esperables al importar o leer una imagen (spec 010, RF-52 a RF-56).
public enum NoteImageError: Error, Equatable, Sendable {
    /// Los datos no son una imagen que se pueda leer (RF-52).
    case unreadable
    /// No hay espacio en el dispositivo para guardarla (RF-54).
    case notEnoughSpace
    /// La imagen no existe en el almacenamiento (RF-56).
    case notFound
    /// Cualquier otro fallo del almacenamiento.
    case storage
}
