import Domain
import Foundation

extension NotesViewMode {
    /// Nombre visible en el selector, en la fila y en la hoja "Vista de notas" (spec 012, RF-1, RF-7, RF-9).
    var localizedName: String {
        switch self {
        case .grid: String(localized: "Cuadrícula", bundle: .module)
        case .list: String(localized: "Lista", bundle: .module)
        }
    }

    /// Icono del selector.
    var iconName: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .list: "list.bullet"
        }
    }
}
