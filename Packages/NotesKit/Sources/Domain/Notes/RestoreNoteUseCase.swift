import Common
import Foundation

/// Saca una nota de la papelera, con "Deshacer" (spec 003, RF-16 a RF-19) o "Restaurar" (spec 014, RF-32).
public struct RestoreNoteUseCase: Sendable {
    private let repository: any NoteRepository

    public init(repository: any NoteRepository) {
        self.repository = repository
    }

    /// La nota vuelve tal como entró, con su fecha y su orden (spec 014, RF-29). Lanza `.notFound`
    /// si ya no existe.
    public func callAsFunction(id: UUID) async throws(AppError) {
        try await repository.restore(id: id)
    }
}
