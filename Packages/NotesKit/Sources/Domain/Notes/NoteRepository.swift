import Common
import Foundation

public protocol NoteRepository: Sendable {
    /// Emite las notas guardadas que no están en la papelera (sin orden garantizado) y vuelve a emitir cuando cambian.
    /// Un fallo de lectura llega como `.failure` sin terminar el stream.
    /// Devuelve un stream nuevo en cada llamada.
    func observeNotes() -> AsyncStream<Result<[Note], AppError>>

    /// Guarda las notas (inserta o reemplaza por `id`) en una sola operación. Una nota que ya está
    /// en la papelera sigue en ella: un guardado tardío no la saca (spec 014, plan D-4).
    func save(_ notes: [Note]) async throws(AppError)

    /// Borra la nota con ese `id` sin pasar por la papelera. No hace nada si no existe.
    func delete(id: UUID) async throws(AppError)

    /// Emite las notas de la papelera (sin orden garantizado, también las vencidas) y vuelve a
    /// emitir cuando cambian. Un fallo de lectura llega como `.failure` sin terminar el stream.
    /// Devuelve un stream nuevo en cada llamada.
    func observeTrash() -> AsyncStream<Result<[TrashedNote], AppError>>

    /// Guarda el contenido de la nota, exista o no, y la pone en la papelera con esa fecha, en una
    /// sola operación (spec 014, RF-2, RF-3, RF-6).
    func moveToTrash(_ note: Note, at date: Date) async throws(AppError)

    /// Saca la nota de la papelera tal como entró. Lanza `.notFound` si ya no existe.
    func restore(id: UUID) async throws(AppError)

    /// Borra para siempre, en una sola operación, las notas indicadas que sigan en la papelera, y
    /// devuelve cuáles borró: una restaurada mientras tanto no se toca (spec 014, plan D-4).
    func deleteFromTrash(ids: Set<UUID>) async throws(AppError) -> Set<UUID>

    /// `sequence` para una nota nueva: el mayor guardado más uno (también en la papelera), o 0 si no hay notas.
    func nextSequence() async throws(AppError) -> Int
}
