import Domain
import Foundation

/// Nombre visible de cada color (spec 005, RF-17, RF-18).
extension NoteColor {
    var localizedName: String {
        switch self {
        case .plain: String(localized: "Sin color", bundle: .module)
        case .aqua: String(localized: "Cielo", bundle: .module)
        case .pink: String(localized: "Rosa", bundle: .module)
        case .yellow: String(localized: "Vainilla", bundle: .module)
        case .lavender: String(localized: "Lavanda", bundle: .module)
        case .mint: String(localized: "Menta", bundle: .module)
        case .peach: String(localized: "Melocotón", bundle: .module)
        case .sand: String(localized: "Arena", bundle: .module)
        }
    }
}
