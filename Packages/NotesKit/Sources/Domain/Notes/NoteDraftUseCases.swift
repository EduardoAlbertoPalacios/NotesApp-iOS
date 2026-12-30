import Common
import Foundation

/// Conserva los cambios sin guardar de una nota (spec 016, RF-42).
public struct KeepNoteDraftUseCase: Sendable {
    private let drafts: any NoteDraftRepository

    public init(drafts: any NoteDraftRepository) {
        self.drafts = drafts
    }

    public func callAsFunction(_ draft: NoteDraft) async throws(AppError) {
        try await drafts.save(draft)
    }
}

/// Borra los cambios conservados de una nota: ya se guardaron, se descartaron o se eliminó (spec 016, RF-45).
public struct DiscardNoteDraftUseCase: Sendable {
    private let drafts: any NoteDraftRepository

    public init(drafts: any NoteDraftRepository) {
        self.drafts = drafts
    }

    public func callAsFunction(id: UUID) async throws(AppError) {
        try await drafts.delete(id: id)
    }
}

/// Cambios sin guardar que se recuperan al abrir la app.
public struct RecoveredNoteDraft: Hashable, Sendable {
    public let draft: NoteDraft
    /// La nota tal como está guardada ahora; `nil` si no está en "Mis notas".
    public let saved: Note?

    public init(draft: NoteDraft, saved: Note?) {
        self.draft = draft
        self.saved = saved
    }
}

/// Busca los cambios sin guardar que quedaron al cerrarse la app (spec 016, RF-42 a RF-44).
public struct RecoverNoteDraftUseCase: Sendable {
    private let drafts: any NoteDraftRepository
    private let notes: any NoteRepository

    public init(drafts: any NoteDraftRepository, notes: any NoteRepository) {
        self.drafts = drafts
        self.notes = notes
    }

    /// El borrador más reciente que aún tenga cambios; los que no los tienen se borran. `nil` si no hay.
    /// Si las notas no se pueden leer, lanza el error y los borradores siguen guardados.
    public func callAsFunction() async throws(AppError) -> RecoveredNoteDraft? {
        let stored = try await drafts.drafts()
        guard !stored.isEmpty, let savedNotes = try await firstNotes() else { return nil }
        for draft in stored {
            let saved = savedNotes.first { $0.id == draft.id }
            guard draft.hasChanges(from: saved) else {
                // Quedó de un guardado que no llegó a borrarlo (plan D-11). `try?` justificado: si tampoco
                // se puede borrar ahora, no impide recuperar otro; se reintenta en el siguiente arranque.
                try? await drafts.delete(id: draft.id)
                continue
            }
            if let saved {
                return RecoveredNoteDraft(draft: draft.copy(id: draft.id, isNew: false), saved: saved)
            }
            // Con otro `id`: si la nota está en la papelera, guardar con el suyo la dejaría allí, sin
            // que se viera en "Mis notas" (plan D-12). Se escribe el nuevo antes de borrar el anterior.
            let renewed = draft.copy(id: UUID(), isNew: true)
            do {
                try await drafts.save(renewed)
            } catch {
                // Sin poder escribir (por ejemplo, sin espacio) se abre el original. Una nota que ya
                // existía no: guardada con su `id` podría quedar dentro de la papelera.
                guard draft.isNew else { throw error }
                return RecoveredNoteDraft(draft: draft, saved: nil)
            }
            // `try?` justificado: lo escrito ya está a salvo en el nuevo. No borrar el anterior no debe
            // impedir abrirlo.
            try? await drafts.delete(id: draft.id)
            return RecoveredNoteDraft(draft: renewed, saved: nil)
        }
        return nil
    }

    private func firstNotes() async throws(AppError) -> [Note]? {
        for await result in notes.observeNotes() {
            return try result.get()
        }
        return nil
    }
}

extension NoteDraft {
    fileprivate func copy(id: UUID, isNew: Bool) -> NoteDraft {
        NoteDraft(
            id: id, isNew: isNew, title: title, blocks: blocks, color: color, category: category, isPinned: isPinned)
    }
}
