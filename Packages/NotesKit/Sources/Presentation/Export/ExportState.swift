import Domain
import Foundation

/// Estado de "Exportar notas" (spec 015, plan D-19 a D-21).
struct ExportState: Equatable, Sendable {
    var isLoading = true
    /// "No se pudieron cargar las notas" (RF-5).
    var hasLoadError = false
    /// Las notas de "Mis notas", en su orden (RF-6).
    var items: [ExportItem] = []
    var selectedIDs: Set<UUID> = []
    var phase: ExportPhase = .selecting
    /// Aviso "No se pudieron exportar las notas" (RF-33). Va en el estado y no como alerta: una alerta
    /// presentada mientras se cierra el selector se pierde (plan D-24).
    var isFailureBannerVisible = false

    /// Hay lista: ni cargando, ni error, ni vacía (RF-16).
    var showsList: Bool { !isLoading && !hasLoadError && !items.isEmpty }
    var isAllSelected: Bool { !items.isEmpty && selectedIDs.count == items.count }
    var isExporting: Bool { phase != .selecting }
    var canExport: Bool { !selectedIDs.isEmpty && !isExporting && !hasLoadError }
}

/// Una fila de la lista (RF-8).
struct ExportItem: Equatable, Identifiable, Sendable {
    let id: UUID
    /// `nil` si la nota no tiene título: se muestra "Sin título".
    let title: String?
}

/// En qué punto está la exportación (RF-18 a RF-20).
enum ExportPhase: Equatable, Sendable {
    /// Se eligen notas; no hay ninguna exportación en curso.
    case selecting
    /// Se generan los archivos.
    case preparing
    /// El usuario elige dónde guardar el archivo en el selector del sistema (RF-26).
    case saving(NoteExport)
}

/// Una exportación terminada, para el aviso de "Ajustes" (RF-32, RF-62). `NotesApp` la pasa de una
/// pantalla a otra; el `id` es nuevo en cada una para que dos iguales muestren cada una su aviso.
public struct NoteExportSummary: Equatable, Sendable {
    public let id: UUID
    public let noteCount: Int
    public let hasMissingImages: Bool

    public init(id: UUID = UUID(), noteCount: Int, hasMissingImages: Bool) {
        self.id = id
        self.noteCount = noteCount
        self.hasMissingImages = hasMissingImages
    }
}
