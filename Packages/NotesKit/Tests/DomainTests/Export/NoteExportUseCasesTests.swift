import Foundation
import Testing

@testable import Domain

/// Casos de uso de la exportación (spec 015, plan D-5 a D-7).
@Suite(.timeLimit(.minutes(1)))
struct NoteExportUseCasesTests {
    private let documents = [
        NoteExportDocument(fileName: "Uno.pdf", title: "Uno", details: "12 nov 2026, 10:30", blocks: [.text("a")]),
        NoteExportDocument(fileName: "Sin título.pdf", title: nil, details: "12 nov 2026, 10:31", blocks: []),
    ]
    private let export = NoteExport(
        url: URL(filePath: "/tmp/Notas 2026-12-28.zip"), noteCount: 2, hasMissingImages: true)

    @Test("given documents when preparing then the exporter gets them in order and its export is returned")
    func prepareReturnsExport() async throws {
        let exporter = FakeNoteExporter(result: export)

        let result = try await PrepareNoteExportUseCase(exporter: exporter)(
            documents, archiveName: "Notas 2026-12-28.zip")

        #expect(result == export)
        #expect(exporter.requests == [.init(documents: documents, archiveName: "Notas 2026-12-28.zip")])
        #expect(exporter.discarded.isEmpty)
    }

    @Test("given a cancelled export when preparing then returns nil and does not throw (RF-21)")
    func prepareCancelledReturnsNil() async throws {
        let exporter = FakeNoteExporter(result: nil)

        let result = try await PrepareNoteExportUseCase(exporter: exporter)(documents, archiveName: "Notas.zip")

        #expect(result == nil)
    }

    @Test(
        "given the exporter fails when preparing then throws its error",
        arguments: [NoteExportError.notEnoughSpace, .failed]
    )
    func preparePropagatesError(error: NoteExportError) async {
        let exporter = FakeNoteExporter(result: export, failure: error)

        await #expect(throws: error) {
            try await PrepareNoteExportUseCase(exporter: exporter)(documents, archiveName: "Notas.zip")
        }
    }

    @Test("given a prepared export when discarding then the exporter discards that export (RF-37)")
    func discardForwardsExport() async {
        let exporter = FakeNoteExporter()

        await DiscardNoteExportUseCase(exporter: exporter)(export)

        #expect(exporter.discarded == [export])
        #expect(exporter.requests.isEmpty)
    }
}
