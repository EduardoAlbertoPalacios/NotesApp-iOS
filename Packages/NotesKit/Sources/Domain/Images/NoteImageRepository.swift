import Common
import Foundation

/// Almacenamiento de los bytes de las imágenes de las notas (spec 010, plan D-6).
public protocol NoteImageRepository: Sendable {
    /// Guarda la imagen y devuelve su referencia con el tamaño en píxeles. Un GIF animado se guarda
    /// como su primer fotograma (RF-29).
    func importImage(_ data: Data) async throws(NoteImageError) -> NoteImage

    /// Los bytes guardados de la imagen.
    func imageData(for id: NoteImageID) async throws(NoteImageError) -> Data

    /// Borra esas imágenes. Las que no existen se ignoran.
    func delete(_ ids: Set<NoteImageID>) async throws(AppError)

    /// Todas las imágenes guardadas.
    func storedIDs() async throws(AppError) -> Set<NoteImageID>
}
