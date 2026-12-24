import Common
import Domain
import Foundation
import SwiftData

final class NoteRepositoryImpl: NoteRepository {
    private let dataSource: NoteLocalDataSource

    init(dataSource: NoteLocalDataSource) {
        self.dataSource = dataSource
    }

    func observeNotes() -> AsyncStream<Result<[Note], AppError>> {
        let dataSource = dataSource
        return Self.observe { () async throws(AppError) in try await dataSource.fetchAll() }
    }

    func observeTrash() -> AsyncStream<Result<[TrashedNote], AppError>> {
        let dataSource = dataSource
        return Self.observe { () async throws(AppError) in try await dataSource.fetchTrash() }
    }

    /// Emite el resultado actual y vuelve a consultar en cada `ModelContext.didSave`.
    private static func observe<Value: Sendable>(
        _ fetch: @escaping @Sendable () async throws(AppError) -> Value
    ) -> AsyncStream<Result<Value, AppError>> {
        AsyncStream { continuation in
            let task = Task {
                // Se suscribe antes de la primera lectura para no perder un guardado intermedio.
                let saves = NotificationCenter.default.notifications(named: ModelContext.didSave)
                continuation.yield(await read(fetch))
                for await _ in saves {
                    continuation.yield(await read(fetch))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func save(_ notes: [Note]) async throws(AppError) {
        try await dataSource.save(notes)
    }

    func delete(id: UUID) async throws(AppError) {
        try await dataSource.delete(id: id)
    }

    func moveToTrash(_ note: Note, at date: Date) async throws(AppError) {
        try await dataSource.moveToTrash(note, at: date)
    }

    func restore(id: UUID) async throws(AppError) {
        try await dataSource.restore(id: id)
    }

    func deleteFromTrash(ids: Set<UUID>) async throws(AppError) -> Set<UUID> {
        try await dataSource.deleteFromTrash(ids: ids)
    }

    func nextSequence() async throws(AppError) -> Int {
        try await dataSource.nextSequence()
    }

    private static func read<Value: Sendable>(
        _ fetch: @Sendable () async throws(AppError) -> Value
    ) async -> Result<Value, AppError> {
        do {
            return .success(try await fetch())
        } catch {
            return .failure(error)
        }
    }
}

/// Repositorio para cuando el almacenamiento no se puede abrir: toda lectura y escritura falla.
final class UnavailableNoteRepository: NoteRepository {
    func observeNotes() -> AsyncStream<Result<[Note], AppError>> {
        AsyncStream { continuation in
            continuation.yield(.failure(.storageUnavailable))
            continuation.finish()
        }
    }

    func observeTrash() -> AsyncStream<Result<[TrashedNote], AppError>> {
        AsyncStream { continuation in
            continuation.yield(.failure(.storageUnavailable))
            continuation.finish()
        }
    }

    func moveToTrash(_ note: Note, at date: Date) async throws(AppError) {
        throw .storageUnavailable
    }

    func restore(id: UUID) async throws(AppError) {
        throw .storageUnavailable
    }

    func deleteFromTrash(ids: Set<UUID>) async throws(AppError) -> Set<UUID> {
        throw .storageUnavailable
    }

    func save(_ notes: [Note]) async throws(AppError) {
        throw .storageUnavailable
    }

    func delete(id: UUID) async throws(AppError) {
        throw .storageUnavailable
    }

    func nextSequence() async throws(AppError) -> Int {
        throw .storageUnavailable
    }
}
