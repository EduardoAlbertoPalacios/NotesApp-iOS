import Domain
import Foundation

enum NoteListStrings {
    /// "6 notas · un espacio para tus ideas" / "1 nota · …" (spec 001, RF-2 y RF-3).
    static func counter(_ count: Int) -> String {
        String(localized: "\(count) notas · un espacio para tus ideas", bundle: .module)
    }

    /// "1 resultado" / "3 resultados" / "0 resultados" (spec 004, RF-15, RF-16).
    static func results(_ count: Int) -> String {
        String(localized: "\(count) resultados", bundle: .module)
    }

    /// "No hay notas que coincidan con «texto»" (spec 004, RF-18), con el texto sin espacios exteriores.
    static func noMatches(_ searchText: String) -> String {
        let text = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(localized: "No hay notas que coincidan con «\(text)»", bundle: .module)
    }

    /// "1 nota" / "3 notas": lo que se anuncia al cambiar de filtro (spec 009, RF-48).
    static func notes(_ count: Int) -> String {
        String(localized: "\(count) notas", bundle: .module)
    }

    /// "No tienes notas de Trabajo" / "… de Personal" (spec 009, RF-17). Frases completas para poder traducirlas.
    static func emptyCategory(_ category: NoteCategory) -> String {
        switch category {
        case .work: String(localized: "No tienes notas de Trabajo", bundle: .module)
        case .personal: String(localized: "No tienes notas de Personal", bundle: .module)
        }
    }

    /// Texto que se anuncia a VoiceOver al terminar de escribir (spec 004, RF-42, RF-43)
    /// o al cambiar de filtro (spec 009, RF-48 a RF-50).
    static func announcement(_ announcement: NoteListAnnouncement) -> String {
        switch announcement {
        case .results(let count): results(count)
        case .noMatches(let text): noMatches(text)
        case .notes(let count): notes(count)
        case .emptyCategory(let category): emptyCategory(category)
        }
    }
}
