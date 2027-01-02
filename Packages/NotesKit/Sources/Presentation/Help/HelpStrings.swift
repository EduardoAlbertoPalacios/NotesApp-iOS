import Foundation

enum HelpStrings {
    /// "No hay preguntas que coincidan con «texto»" (RF-21), con el texto sin espacios exteriores.
    static func noMatches(_ searchText: String) -> String {
        let text = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(localized: "No hay preguntas que coincidan con «\(text)»", bundle: .module)
    }

    /// Texto que se anuncia a VoiceOver al terminar de escribir (RF-33, RF-34).
    static func text(_ announcement: HelpAnnouncement) -> String {
        switch announcement {
        // "1 resultado" / "3 resultados", como en "Mis notas".
        case .results(let count): NoteListStrings.results(count)
        case .noMatches(let text): noMatches(text)
        }
    }
}
