/// Reglas de la búsqueda de la ayuda (spec 017, RF-16 a RF-20): las mismas que en "Mis notas".
public enum HelpSearch {
    /// Las preguntas que coinciden, en el mismo orden en que llegan (RF-19). Cada palabra buscada debe
    /// aparecer en la pregunta o en su respuesta (RF-17). Sin palabras, todas (RF-20).
    public static func filter(_ questions: [HelpQuestion], query: String) -> [HelpQuestion] {
        let words = NoteSearch.words(in: query)
        guard !words.isEmpty else { return questions }
        // El salto de línea evita que una palabra coincida uniendo la pregunta con la respuesta.
        return questions.filter { NoteSearch.matches("\($0.question)\n\($0.answer)", words: words) }
    }
}
