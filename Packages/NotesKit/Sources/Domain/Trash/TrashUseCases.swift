import Common
import Foundation

/// Notas de la papelera, la última eliminada primero (spec 014, RF-23). Incluye las vencidas que
/// aún no se han borrado: quien las muestra las aparta con `NoteTrash.visible`, porque vencen con
/// el paso del tiempo y no solo cuando cambian los datos (RF-65).
public struct ObserveTrashUseCase: Sendable {
    private let repository: any NoteRepository

    public init(repository: any NoteRepository) {
        self.repository = repository
    }

    public func callAsFunction() -> AsyncStream<Result<[TrashedNote], AppError>> {
        let upstream = repository.observeTrash()
        return AsyncStream { continuation in
            let task = Task {
                for await result in upstream {
                    continuation.yield(result.map(NoteTrash.sorted))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Elimina definitivamente notas de la papelera y sus imágenes (spec 014, RF-37, RF-44, RF-56, RF-64).
public struct DeleteTrashedNotesUseCase: Sendable {
    private let notes: any NoteRepository
    private let images: any NoteImageRepository

    public init(notes: any NoteRepository, images: any NoteImageRepository) {
        self.notes = notes
        self.images = images
    }

    public func callAsFunction(_ trashed: [TrashedNote]) async throws(AppError) {
        guard !trashed.isEmpty else { return }
        let deleted = try await notes.deleteFromTrash(ids: Set(trashed.map(\.id)))
        // Solo las imágenes de lo que se borró de verdad: una nota restaurada entretanto las conserva.
        let imageIDs = trashed.filter { deleted.contains($0.id) }
            .reduce(into: Set<NoteImageID>()) { $0.formUnion($1.note.imageIDs) }
        guard !imageIDs.isEmpty else { return }
        // `try?` justificado (plan 014, D-13): la nota ya no existe. Si falla, solo queda un archivo
        // sin nota, que la limpieza del siguiente arranque elimina.
        try? await images.delete(imageIDs)
    }
}

/// Elimina definitivamente las notas vencidas (spec 014, RF-64). Con "Nunca" no hace nada.
public struct PurgeExpiredNotesUseCase: Sendable {
    private let notes: any NoteRepository
    private let getRetention: GetTrashRetentionUseCase
    private let deleteTrashedNotes: DeleteTrashedNotesUseCase
    private let dateProvider: any DateProvider

    public init(
        notes: any NoteRepository,
        images: any NoteImageRepository,
        settings: any SettingsRepository,
        dateProvider: any DateProvider
    ) {
        self.notes = notes
        getRetention = GetTrashRetentionUseCase(settings: settings)
        deleteTrashedNotes = DeleteTrashedNotesUseCase(notes: notes, images: images)
        self.dateProvider = dateProvider
    }

    public func callAsFunction() async throws(AppError) {
        let retention = getRetention()
        guard retention != .never else { return }
        for await result in notes.observeTrash() {
            let expired = NoteTrash.expired(in: try result.get(), retention: retention, now: dateProvider.now())
            try await deleteTrashedNotes(expired)
            return
        }
    }
}

/// Plazo vigente (spec 014, RF-60, RF-61): 30 días si no se eligió ninguno y "Nunca" si el guardado
/// no se puede leer, para no borrar nada por error.
public struct GetTrashRetentionUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction() -> TrashRetention {
        do {
            return try settings.trashRetention ?? .days30
        } catch {
            // `error` es `AppError` (typed throws): cualquier fallo de lectura se trata igual.
            return .never
        }
    }
}

/// Guarda el plazo (spec 014, RF-59, RF-62). Si falla, sigue vigente el anterior.
public struct SetTrashRetentionUseCase: Sendable {
    private let settings: any SettingsRepository

    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    public func callAsFunction(_ retention: TrashRetention) throws(AppError) {
        try settings.setTrashRetention(retention)
    }
}
