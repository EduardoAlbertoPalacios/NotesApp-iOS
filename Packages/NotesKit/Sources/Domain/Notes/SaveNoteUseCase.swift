import Common
import Foundation

/// Guarda lo escrito en el editor aplicando las reglas de la spec 002 (RF-28 y RF-32 a RF-37)
/// y el color elegido (spec 005, RF-46 y RF-49).
public struct SaveNoteUseCase: Sendable {
    private let repository: any NoteRepository
    private let dateProvider: any DateProvider

    public init(repository: any NoteRepository, dateProvider: any DateProvider) {
        self.repository = repository
        self.dateProvider = dateProvider
    }

    /// - Parameters:
    ///   - draft: lo que hay en el editor.
    ///   - lastSaved: la última versión guardada de esa nota, o `nil` si nunca se guardó.
    public func callAsFunction(_ draft: NoteDraft, lastSaved: Note?) async throws(AppError) -> NoteSaveResult {
        let title = draft.cleanedTitle
        let blocks = draft.cleanedBlocks

        if draft.isEmptyWhenCleaned {
            // Nueva y ya guardada ⇒ se elimina (RF-33). Nueva sin guardar ⇒ no se crea (RF-32).
            // Existente ⇒ se conserva su última versión guardada (RF-36 y RF-37).
            guard draft.isNew, let lastSaved else { return .skipped }
            try await repository.delete(id: lastSaved.id)
            return .deleted
        }

        if let lastSaved,
            lastSaved.title == title,
            lastSaved.blocks == blocks,
            lastSaved.color == draft.color,
            lastSaved.category == draft.category,
            lastSaved.isPinned == draft.isPinned
        {
            // Sin cambios (tampoco de color): no se toca la fecha de última edición (RF-28; spec 005, RF-49).
            return .skipped
        }

        let sequence: Int
        if let lastSaved {
            sequence = lastSaved.sequence
        } else {
            sequence = try await repository.nextSequence()
        }

        // Un título vacío se guarda vacío; la interfaz lo muestra como "Sin título" (RF-34).
        let note = Note(
            id: draft.id,
            title: title,
            blocks: blocks,
            color: draft.color,
            category: draft.category,
            isPinned: draft.isPinned,
            updatedAt: dateProvider.now(),
            sequence: sequence
        )
        try await repository.save([note])
        return .saved(note)
    }
}
