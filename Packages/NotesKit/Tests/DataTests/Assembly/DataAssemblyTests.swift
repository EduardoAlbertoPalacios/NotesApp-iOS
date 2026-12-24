import Domain
import Foundation
import Testing

@testable import Data

/// Datos iniciales de la papelera para las pruebas de UI (spec 014, plan D-27).
@Suite(.timeLimit(.minutes(1)))
struct DataAssemblyTests {
    @Test("given trashed notes when making an in memory container then they are only in the trash with their dates")
    func trashedNotesStartInTrash() async throws {
        let trashed = [
            TrashedNote(
                note: .fixture(title: "Una", category: .work, isPinned: true, sequence: 1), deletedAt: .fixture),
            TrashedNote(
                note: .fixture(title: "Dos", blocks: [.text(.formattedFixture)], sequence: 2),
                deletedAt: .fixture.addingTimeInterval(-86_400)),
        ]

        let container = try DataAssembly.makeModelContainer(inMemory: true, trashedNotes: trashed)

        let dataSource = NoteLocalDataSource(modelContainer: container)
        #expect(Set(try await dataSource.fetchTrash()) == Set(trashed))
        #expect(try await dataSource.fetchAll().isEmpty)
    }

    @Test("given no trashed notes when making an in memory container then the store is empty")
    func emptyByDefault() async throws {
        let dataSource = NoteLocalDataSource(modelContainer: try DataAssembly.makeModelContainer(inMemory: true))

        #expect(try await dataSource.fetchTrash().isEmpty)
        #expect(try await dataSource.fetchAll().isEmpty)
    }
}
