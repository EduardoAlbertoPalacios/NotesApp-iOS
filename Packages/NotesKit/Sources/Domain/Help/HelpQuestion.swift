/// Pregunta frecuente de "Ayuda y comentarios" con su respuesta (spec 017, RF-8).
public struct HelpQuestion: Identifiable, Hashable, Sendable {
    public let id: String
    public let question: String
    public let answer: String

    public init(id: String, question: String, answer: String) {
        self.id = id
        self.question = question
        self.answer = answer
    }
}
