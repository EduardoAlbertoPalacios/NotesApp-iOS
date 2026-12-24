import Foundation
import SwiftData

/// Tercera versión del esquema de notas: añade la fecha de entrada en la papelera (spec 014, plan D-1).
/// Desde V2 se migra con una etapa ligera; las notas existentes quedan fuera de la papelera.
enum NotesSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

    static var models: [any PersistentModel.Type] { [NoteEntity.self] }

    @Model
    final class NoteEntity {
        @Attribute(.unique) var id: UUID
        var title: String
        /// `[NoteBlock]` codificado en JSON (ver `NoteBlocksCoder`).
        var blocksData: Data
        var colorRawValue: String
        /// `NoteCategory.rawValue`, o `nil` si la nota no tiene categoría.
        var categoryRawValue: String?
        var isPinned: Bool
        var updatedAt: Date
        var sequence: Int
        /// Cuándo entró en la papelera, o `nil` si no está en ella.
        var deletedAt: Date?

        init(
            id: UUID,
            title: String,
            blocksData: Data,
            colorRawValue: String,
            categoryRawValue: String?,
            isPinned: Bool,
            updatedAt: Date,
            sequence: Int,
            deletedAt: Date? = nil
        ) {
            self.id = id
            self.title = title
            self.blocksData = blocksData
            self.colorRawValue = colorRawValue
            self.categoryRawValue = categoryRawValue
            self.isPinned = isPinned
            self.updatedAt = updatedAt
            self.sequence = sequence
            self.deletedAt = deletedAt
        }
    }
}

/// Versión vigente de la entidad. Cada esquema nuevo mueve este alias a su versión.
typealias NoteEntity = NotesSchemaV3.NoteEntity
