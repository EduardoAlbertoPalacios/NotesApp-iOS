import Foundation

/// Una nota de la papelera y cuándo entró en ella (spec 014, RF-6).
public struct TrashedNote: Identifiable, Equatable, Hashable, Sendable {
    public let note: Note
    public let deletedAt: Date

    public var id: UUID { note.id }

    public init(note: Note, deletedAt: Date) {
        self.note = note
        self.deletedAt = deletedAt
    }
}
