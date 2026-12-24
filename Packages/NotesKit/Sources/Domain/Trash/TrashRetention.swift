import Foundation

/// Cuánto tiempo se guardan las notas en la papelera, en el orden de la hoja (spec 014, RF-49).
/// El `rawValue` es lo que se guarda en los ajustes.
public enum TrashRetention: String, CaseIterable, Sendable {
    case days7
    case days30
    case days90
    case never

    /// Días de calendario del plazo, o `nil` con "Nunca".
    public var days: Int? {
        switch self {
        case .days7: 7
        case .days30: 30
        case .days90: 90
        case .never: nil
        }
    }
}
