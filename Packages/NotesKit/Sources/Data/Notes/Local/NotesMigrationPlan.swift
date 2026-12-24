import SwiftData

enum NotesMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [NotesSchemaV1.self, NotesSchemaV2.self, NotesSchemaV3.self]
    }

    static var stages: [MigrationStage] { [migrateV1toV2, migrateV2toV3] }

    /// V2 solo añade `categoryRawValue` opcional: las notas existentes quedan sin categoría.
    static let migrateV1toV2 = MigrationStage.lightweight(
        fromVersion: NotesSchemaV1.self,
        toVersion: NotesSchemaV2.self
    )

    /// V3 solo añade `deletedAt` opcional: las notas existentes quedan fuera de la papelera.
    static let migrateV2toV3 = MigrationStage.lightweight(
        fromVersion: NotesSchemaV2.self,
        toVersion: NotesSchemaV3.self
    )
}
