import Common
import Foundation

/// Guarda una imagen elegida, hecha con la cámara o pegada (spec 010, RF-6, RF-9, RF-13).
public struct ImportNoteImageUseCase: Sendable {
    private let repository: any NoteImageRepository

    public init(repository: any NoteImageRepository) {
        self.repository = repository
    }

    public func callAsFunction(_ data: Data) async throws(NoteImageError) -> NoteImage {
        try await repository.importImage(data)
    }
}

/// Lee los bytes de una imagen para mostrarla (spec 010, RF-26, RF-49, RF-56).
public struct LoadNoteImageDataUseCase: Sendable {
    private let repository: any NoteImageRepository

    public init(repository: any NoteImageRepository) {
        self.repository = repository
    }

    public func callAsFunction(_ id: NoteImageID) async throws(NoteImageError) -> Data {
        try await repository.imageData(for: id)
    }
}

/// Borra los archivos de las imágenes de una nota eliminada de forma definitiva (spec 010, RF-48).
public struct DeleteNoteImagesUseCase: Sendable {
    private let repository: any NoteImageRepository

    public init(repository: any NoteImageRepository) {
        self.repository = repository
    }

    public func callAsFunction(for note: Note) async throws(AppError) {
        let ids = note.imageIDs
        guard !ids.isEmpty else { return }
        try await repository.delete(ids)
    }
}

/// Borra las imágenes que no aparecen en ninguna nota guardada (plan 010, D-24): las que se
/// insertaron y nunca se guardaron, o las que se quitaron de una nota y ya no se pueden deshacer.
/// Solo es seguro cuando ningún editor puede tener una imagen importada y sin guardar: al arrancar.
public struct PurgeUnusedNoteImagesUseCase: Sendable {
    private let notes: any NoteRepository
    private let images: any NoteImageRepository

    public init(notes: any NoteRepository, images: any NoteImageRepository) {
        self.notes = notes
        self.images = images
    }

    public func callAsFunction() async throws(AppError) {
        var savedNotes: [Note]?
        for await result in notes.observeNotes() {
            savedNotes = try result.get()
            break
        }
        // Sin una lectura de las notas no se sabe qué imágenes se usan: no se borra nada.
        guard let savedNotes else { return }
        let used = savedNotes.reduce(into: Set<NoteImageID>()) { $0.formUnion($1.imageIDs) }
        let unused = try await images.storedIDs().subtracting(used)
        guard !unused.isEmpty else { return }
        try await images.delete(unused)
    }
}

extension Note {
    /// Las imágenes del contenido.
    public var imageIDs: Set<NoteImageID> {
        Set(blocks.compactMap { block in
            if case .image(let image) = block { image.id } else { nil }
        })
    }
}
