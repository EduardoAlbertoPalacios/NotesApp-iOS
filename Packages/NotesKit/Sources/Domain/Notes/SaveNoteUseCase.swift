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
    ///   - original: la nota tal como se abrió, cuando el cambio viene de deshacer o rehacer. Si
    ///     el borrador vuelve a ser igual que ella, se guarda con su fecha de última edición en
    ///     lugar de la actual (spec 008, RF-52).
    public func callAsFunction(
        _ draft: NoteDraft,
        lastSaved: Note?,
        restoringDateOf original: Note? = nil
    ) async throws(AppError) -> NoteSaveResult {
        let title = draft.cleanedTitle
        let blocks = draft.cleanedBlocks

        if draft.isEmptyWhenCleaned {
            // Nueva y ya guardada ⇒ se elimina (RF-33). Nueva sin guardar ⇒ no se crea (RF-32).
            // Existente ⇒ se conserva su última versión guardada (RF-36 y RF-37).
            guard draft.isNew, let lastSaved else { return .skipped }
            try await repository.delete(id: lastSaved.id)
            return .deleted
        }

        if let lastSaved, Self.matches(lastSaved, title: title, blocks: blocks, draft: draft) {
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
            updatedAt: restoredDate(original, title: title, blocks: blocks, draft: draft) ?? dateProvider.now(),
            sequence: sequence
        )
        try await repository.save([note])
        return .saved(note)
    }

    /// La fecha de `original` si el borrador limpio vuelve a ser igual que ella (RF-52).
    private func restoredDate(_ original: Note?, title: String, blocks: [NoteBlock], draft: NoteDraft) -> Date? {
        guard let original, Self.matches(original, title: title, blocks: blocks, draft: draft) else { return nil }
        return original.updatedAt
    }

    /// Igual en todo lo que el usuario puede cambiar en el editor.
    private static func matches(_ note: Note, title: String, blocks: [NoteBlock], draft: NoteDraft) -> Bool {
        note.title == title
            && note.blocks == blocks
            && note.color == draft.color
            && note.category == draft.category
            && note.isPinned == draft.isPinned
    }
}
