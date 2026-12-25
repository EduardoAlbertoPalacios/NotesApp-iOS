import Domain
import Foundation

enum TrashStrings {
    /// "8 notas" / "1 nota" (RF-17, RF-26).
    static func count(_ count: Int) -> String { NoteListStrings.notes(count) }

    /// "Se eliminará en 5 días" / "mañana" / "hoy", o `nil` con "Nunca" (RF-25).
    static func daysLeft(_ days: Int?) -> String? {
        switch days {
        case nil: nil
        case 0: String(localized: "Se eliminará hoy", bundle: .module)
        case 1: String(localized: "Se eliminará mañana", bundle: .module)
        case let days?: String(localized: "Se eliminará en \(days) días", bundle: .module)
        }
    }

    /// Título de la hoja del plazo y nombre de su botón (RF-49, RF-69).
    static var retentionTitle: String { String(localized: "Vaciar automáticamente", bundle: .module) }

    static func title(_ confirmation: TrashConfirmation) -> String {
        switch confirmation {
        case .delete: String(localized: "¿Eliminar definitivamente?", bundle: .module)
        case .empty: String(localized: "¿Vaciar la papelera?", bundle: .module)
        case .retention: String(localized: "¿Cambiar el plazo?", bundle: .module)
        }
    }

    static func message(_ confirmation: TrashConfirmation) -> String {
        switch confirmation {
        case .delete:
            String(localized: "No podrás recuperarla.", bundle: .module)
        case .empty(let notes):
            String(localized: "Se eliminarán definitivamente \(notes.count) notas.", bundle: .module)
        case .retention(let retention, let expiring):
            // Los días van como texto: así el plural de la frase depende solo del número de notas.
            // Con "Nunca" no vence ninguna nota, así que nunca se pide esta confirmación.
            String(
                localized:
                    "\(expiring) notas llevan más de \(String(retention.days ?? 0)) días en la papelera y se eliminarán definitivamente.",
                bundle: .module)
        }
    }

    static func text(_ banner: TrashBanner) -> String {
        switch banner {
        case .restored: String(localized: "Nota restaurada", bundle: .module)
        case .failure(.restore): String(localized: "No se pudo restaurar la nota", bundle: .module)
        case .failure(.delete): String(localized: "No se pudo eliminar la nota", bundle: .module)
        case .failure(.empty): String(localized: "No se pudo vaciar la papelera", bundle: .module)
        case .failure(.saveRetention): String(localized: "No se pudo guardar el plazo", bundle: .module)
        }
    }
}

extension TrashRetention {
    /// "7 días", "30 días", "90 días" o "Nunca" (RF-49).
    var localizedName: String {
        switch self {
        case .days7: String(localized: "7 días", bundle: .module)
        case .days30: String(localized: "30 días", bundle: .module)
        case .days90: String(localized: "90 días", bundle: .module)
        case .never: String(localized: "Nunca", bundle: .module)
        }
    }
}
