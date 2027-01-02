import Domain
import Foundation

/// Estado de "Ayuda y comentarios" (spec 017, plan D-4).
struct HelpState: Equatable, Sendable {
    /// Todas las preguntas, en el orden en que se muestran (RF-8).
    var questions: [HelpQuestion] = []
    var searchText = ""
    /// Preguntas abiertas. Aparte de los resultados: se conservan al filtrar, también las que dejan de
    /// verse (RF-24).
    var expandedIDs: Set<HelpQuestion.ID> = []

    /// Hay algo que buscar: ni vacío ni solo espacios (RF-20).
    var isSearching: Bool { !NoteSearch.words(in: searchText).isEmpty }
    /// Las preguntas que se muestran: las que coinciden o, sin búsqueda, todas (RF-16, RF-20).
    var results: [HelpQuestion] { HelpSearch.filter(questions, query: searchText) }
    /// "No hay preguntas que coincidan con…" (RF-21).
    var hasNoResults: Bool { isSearching && results.isEmpty }
}
