import Foundation

/// Prepara el archivo con las notas elegidas (spec 015, RF-17). `nil` si se cancela (RF-21).
public struct PrepareNoteExportUseCase: Sendable {
    private let exporter: any NoteExporter

    public init(exporter: any NoteExporter) {
        self.exporter = exporter
    }

    public func callAsFunction(
        _ documents: [NoteExportDocument], archiveName: String
    ) async throws(NoteExportError) -> NoteExport? {
        try await exporter.prepare(documents, archiveName: archiveName)
    }
}

/// Borra el archivo preparado cuando ya no hace falta: guardado, descartado o fallido (spec 015, RF-37).
public struct DiscardNoteExportUseCase: Sendable {
    private let exporter: any NoteExporter

    public init(exporter: any NoteExporter) {
        self.exporter = exporter
    }

    public func callAsFunction(_ export: NoteExport) async {
        await exporter.discard(export)
    }
}
