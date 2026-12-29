import Foundation

enum ExportIntent: Equatable, Sendable {
    /// Botón ← (RF-3); con una exportación en curso, la cancela (RF-21).
    case backTapped
    /// La pantalla dejó de verse, también con el gesto de volver del sistema (CL-18).
    case disappeared
    /// Fila de una nota (RF-10).
    case noteTapped(UUID)
    /// "Seleccionar todas" o "Quitar selección" (RF-11, RF-13).
    case toggleAllTapped
    case exportTapped
    /// El archivo quedó guardado (RF-31).
    case exportSaved
    /// El usuario cerró el selector sin guardar (RF-30).
    case exportCancelled
    /// El selector no pudo guardar el archivo (RF-33).
    case exportFailed
}
