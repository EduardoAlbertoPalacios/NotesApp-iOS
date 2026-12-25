import Common
import Foundation

/// Qué hizo `DeleteNoteUseCase` con la nota abierta en el editor.
public enum NoteDeletionResult: Equatable, Sendable {
    /// Se movió a la papelera; contiene la nota tal como entró en ella (spec 014, RF-2).
    case deleted(Note)
    /// Era una nota nueva vacía: se descarta sin aviso (spec 003, RF-9).
    case discarded
}

/// Mueve a la papelera la nota abierta en el editor (spec 003, RF-4, RF-7 a RF-9; spec 014, RF-1 a RF-6).
public struct DeleteNoteUseCase: Sendable {
    private let repository: any NoteRepository
    private let dateProvider: any DateProvider

    public init(repository: any NoteRepository, dateProvider: any DateProvider) {
        self.repository = repository
        self.dateProvider = dateProvider
    }

    /// - Parameters:
    ///   - draft: lo que hay en el editor, guardado o no.
    ///   - lastSaved: la última versión guardada de esa nota, o `nil` si nunca se guardó.
    public func callAsFunction(_ draft: NoteDraft, lastSaved: Note?) async throws(AppError) -> NoteDeletionResult {
        if draft.isEmptyWhenCleaned {
            if draft.isNew {
                // Nota nueva vacía: se descarta, como al volver sin escribir (RF-9).
                if let lastSaved {
                    try await repository.delete(id: lastSaved.id)
                }
                return .discarded
            }
            // Una nota existente vaciada nunca se guarda vacía (spec 002, RF-36):
            // a la papelera va su última versión guardada (spec 014, RF-5).
            guard let lastSaved else { return .discarded }
            try await repository.moveToTrash(lastSaved, at: dateProvider.now())
            return .deleted(lastSaved)
        }

        guard let lastSaved else {
            // Nunca se guardó: entra en la papelera con los valores que tendría en su
            // primer guardado (spec 014, RF-3).
            let copy = Note(
                id: draft.id,
                title: draft.cleanedTitle,
                blocks: draft.cleanedBlocks,
                color: draft.color,
                category: draft.category,
                isPinned: draft.isPinned,
                updatedAt: dateProvider.now(),
                sequence: try await repository.nextSequence()
            )
            try await repository.moveToTrash(copy, at: dateProvider.now())
            return .deleted(copy)
        }

        // Lo que se veía en el editor, incluidos los cambios sin guardar (spec 014, RF-2, RF-29), con
        // la fecha y el orden guardados para volver a la misma posición (spec 003, RF-18, RF-19).
        let copy = Note(
            id: lastSaved.id,
            title: draft.cleanedTitle,
            blocks: draft.cleanedBlocks,
            color: draft.color,
            category: draft.category,
            isPinned: draft.isPinned,
            updatedAt: lastSaved.updatedAt,
            sequence: lastSaved.sequence
        )
        try await repository.moveToTrash(copy, at: dateProvider.now())
        return .deleted(copy)
    }
}
