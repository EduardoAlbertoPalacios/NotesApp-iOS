import Common
import Domain
import Foundation
import SwiftData
import Testing
@testable import Data

/// Solo la etapa V1 → V2 del plan real, para comprobarla aislada: `NotesMigrationPlan` ya llega a V3.
private enum V1ToV2MigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [NotesSchemaV1.self, NotesSchemaV2.self] }

    static var stages: [MigrationStage] { [NotesMigrationPlan.migrateV1toV2] }
}

/// Una migración no se puede probar en memoria: cada prueba abre el mismo almacén dos veces
/// en un archivo único del directorio temporal y lo borra al terminar.
@Suite(.timeLimit(.minutes(1)))
struct NotesMigrationPlanTests {
    private let storeURL = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")

    private var storeFiles: [URL] {
        ["", "-shm", "-wal"].map { URL(filePath: storeURL.path(percentEncoded: false) + $0) }
    }

    private func removeStoreFiles() {
        for file in storeFiles {
            // Limpieza de la prueba: si el archivo no llegó a crearse no hay nada que borrar.
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func saveWithV1(_ notes: [Note]) throws {
        let v1 = try ModelContainer(
            for: Schema(versionedSchema: NotesSchemaV1.self),
            configurations: ModelConfiguration(url: storeURL)
        )
        let context = ModelContext(v1)
        for note in notes {
            context.insert(
                NotesSchemaV1.NoteEntity(
                    id: note.id,
                    title: note.title,
                    blocksData: try NoteBlocksCoder.encode(note.blocks),
                    colorRawValue: note.color.rawValue,
                    isPinned: note.isPinned,
                    updatedAt: note.updatedAt,
                    sequence: note.sequence
                )
            )
        }
        try context.save()
    }

    private func saveWithV2(_ notes: [Note]) throws {
        let v2 = try ModelContainer(
            for: Schema(versionedSchema: NotesSchemaV2.self),
            configurations: ModelConfiguration(url: storeURL)
        )
        let context = ModelContext(v2)
        for note in notes {
            context.insert(
                NotesSchemaV2.NoteEntity(
                    id: note.id,
                    title: note.title,
                    blocksData: try NoteBlocksCoder.encode(note.blocks),
                    colorRawValue: note.color.rawValue,
                    categoryRawValue: note.category?.rawValue,
                    isPinned: note.isPinned,
                    updatedAt: note.updatedAt,
                    sequence: note.sequence
                )
            )
        }
        try context.save()
    }

    private func openWithV2() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: NotesSchemaV2.self),
            migrationPlan: V1ToV2MigrationPlan.self,
            configurations: ModelConfiguration(url: storeURL)
        )
    }

    /// Mismo esquema y plan que `DataAssembly.makeModelContainer`, sobre el archivo de la prueba.
    private func openWithV3() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: NotesSchemaV3.self),
            migrationPlan: NotesMigrationPlan.self,
            configurations: ModelConfiguration(url: storeURL)
        )
    }

    /// Texto, tareas, formato e imagen; ninguna tiene categoría, porque V1 no la guardaba.
    private var v1Notes: [Note] {
        [
            Note.fixture(
                title: "Compras",
                blocks: [
                    .text("Para el sábado"),
                    .task(NoteTask(text: "Leche", isDone: true)),
                    .task(NoteTask(text: "Pan", isDone: false)),
                ],
                color: .mint,
                isPinned: true,
                updatedAt: Date.fixture.addingTimeInterval(0.25),
                sequence: 0
            ),
            Note.fixture(
                title: "Ideas",
                blocks: [.text(.formattedFixture)],
                color: .lavender,
                isPinned: false,
                updatedAt: Date.fixture.addingTimeInterval(-86_400),
                sequence: 1
            ),
            Note.fixture(
                title: "Recibo",
                blocks: [
                    .text("Antes"),
                    .image(NoteImage(pixelWidth: 4_032, pixelHeight: 3_024)),
                    .text("Después"),
                ],
                color: .plain,
                isPinned: false,
                updatedAt: Date.fixture.addingTimeInterval(-3_600),
                sequence: 2
            ),
        ]
    }

    /// Las mismas notas con categoría en las dos primeras; la tercera sigue sin ella.
    private var v2Notes: [Note] {
        var notes = v1Notes
        notes[0].category = .work
        notes[1].category = .personal
        return notes
    }

    // MARK: - V1 → V2

    @Test("given notes saved with schema V1 when migrated to V2 then keeps every field and leaves them uncategorized")
    func migratesV1ToV2KeepingNotes() throws {
        defer { removeStoreFiles() }
        let notes = v1Notes
        try saveWithV1(notes)

        let v2 = try openWithV2()
        let entities = try ModelContext(v2).fetch(FetchDescriptor<NotesSchemaV2.NoteEntity>())
        // Se leen con la entidad de V2: el mapper y `NoteLocalDataSource` ya usan la de V3.
        let migrated = try entities.map { entity in
            Note(
                id: entity.id,
                title: entity.title,
                blocks: try NoteBlocksCoder.decode(entity.blocksData),
                color: try #require(NoteColor(rawValue: entity.colorRawValue)),
                isPinned: entity.isPinned,
                updatedAt: entity.updatedAt,
                sequence: entity.sequence
            )
        }

        #expect(migrated.count == notes.count)
        #expect(Set(migrated) == Set(notes))
        #expect(entities.allSatisfy { $0.categoryRawValue == nil })
    }

    // MARK: - V2 → V3

    @Test("given notes saved with schema V2 when migrated to V3 then keeps every field")
    func migratesV2ToV3KeepingNotes() async throws {
        defer { removeStoreFiles() }
        let notes = v2Notes
        try saveWithV2(notes)

        let migrated = try await NoteLocalDataSource(modelContainer: try openWithV3()).fetchAll()

        #expect(migrated.count == notes.count)
        #expect(Set(migrated) == Set(notes))
    }

    @Test("given notes saved with schema V2 when migrated to V3 then none is in the trash")
    func migratedV2EntitiesHaveNilDeletedAt() throws {
        defer { removeStoreFiles() }
        try saveWithV2(v2Notes)

        let v3 = try openWithV3()
        let entities = try ModelContext(v3).fetch(FetchDescriptor<NotesSchemaV3.NoteEntity>())

        #expect(entities.count == 3)
        #expect(entities.allSatisfy { $0.deletedAt == nil })
    }

    @Test("given a store migrated to V3 when a deletion date is saved and the store reopened then keeps the date")
    func deletedAtSurvivesReopening() async throws {
        defer { removeStoreFiles() }
        let notes = v2Notes
        try saveWithV2(notes)
        let trashedID = notes[2].id
        let deletedAt = Date.fixture.addingTimeInterval(7_200.5)

        do {
            let context = ModelContext(try openWithV3())
            let entities = try context.fetch(FetchDescriptor<NotesSchemaV3.NoteEntity>())
            let trashed = try #require(entities.first { $0.id == trashedID })
            trashed.deletedAt = deletedAt
            try context.save()
        }

        let reopened = try openWithV3()
        let entities = try ModelContext(reopened).fetch(FetchDescriptor<NotesSchemaV3.NoteEntity>())
        let trashed = try #require(entities.first { $0.id == trashedID })

        #expect(trashed.deletedAt == deletedAt)
        #expect(trashed.title == notes[2].title)
        #expect(try NoteBlocksCoder.decode(trashed.blocksData) == notes[2].blocks)
        #expect(entities.count == 3)
        #expect(entities.filter { $0.id != trashedID }.allSatisfy { $0.deletedAt == nil })
    }

    // MARK: - V1 → V3

    @Test("given notes saved with schema V1 when migrated to V3 then keeps every field and leaves them uncategorized")
    func migratesV1ToV3KeepingNotes() async throws {
        defer { removeStoreFiles() }
        let notes = v1Notes
        try saveWithV1(notes)

        let migrated = try await NoteLocalDataSource(modelContainer: try openWithV3()).fetchAll()

        #expect(migrated.count == notes.count)
        #expect(Set(migrated) == Set(notes))
        #expect(migrated.allSatisfy { $0.category == nil })
    }

    @Test("given notes saved with schema V1 when migrated to V3 then stored category and deletion date are nil")
    func migratedV1EntitiesHaveNilNewFields() throws {
        defer { removeStoreFiles() }
        try saveWithV1(v1Notes)

        let v3 = try openWithV3()
        let entities = try ModelContext(v3).fetch(FetchDescriptor<NotesSchemaV3.NoteEntity>())

        #expect(entities.count == 3)
        #expect(entities.allSatisfy { $0.categoryRawValue == nil })
        #expect(entities.allSatisfy { $0.deletedAt == nil })
    }

    @Test("given a store migrated from V1 when saving a category on a migrated note then reads it back")
    func migratedNoteAcceptsCategory() async throws {
        defer { removeStoreFiles() }
        let notes = v1Notes
        try saveWithV1(notes)
        let dataSource = NoteLocalDataSource(modelContainer: try openWithV3())
        var edited = notes[0]
        edited.category = .work

        try await dataSource.save([edited])

        #expect(Set(try await dataSource.fetchAll()) == [edited, notes[1], notes[2]])
    }
}
