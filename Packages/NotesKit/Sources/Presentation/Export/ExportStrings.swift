import Domain
import Foundation

enum ExportStrings {
    static var untitled: String { String(localized: "Sin título", bundle: .module) }
    /// Nombre del .zip, delante de la fecha (RF-29).
    static var archivePrefix: String { String(localized: "Notas", bundle: .module) }

    /// "0 seleccionadas" / "1 seleccionada" (RF-14).
    static func selected(_ count: Int) -> String {
        String(localized: "\(count) seleccionadas", bundle: .module)
    }

    /// Línea bajo el encabezado del PDF: "Trabajo · 12 nov 2026, 10:30" (RF-46, RF-47).
    static func details(category: NoteCategory?, date: String) -> String {
        guard let category else { return date }
        return "\(category.title) · \(date)"
    }

    /// Aviso de "Ajustes" (RF-32) y, si faltan imágenes, su segunda línea (RF-62).
    static func finished(_ summary: NoteExportSummary) -> String {
        let text = String(localized: "\(summary.noteCount) notas exportadas", bundle: .module)
        guard summary.hasMissingImages else { return text }
        return text + "\n" + String(localized: "Algunas imágenes no se pudieron incluir", bundle: .module)
    }

    static var failure: String { String(localized: "No se pudieron exportar las notas", bundle: .module) }

    static func text(_ announcement: ExportAnnouncement) -> String {
        switch announcement {
        case .started: String(localized: "Exportando notas", bundle: .module)
        case .failed: failure
        }
    }
}
