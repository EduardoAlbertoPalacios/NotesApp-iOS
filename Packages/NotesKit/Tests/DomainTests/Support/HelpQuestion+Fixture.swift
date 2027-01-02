import Domain

extension HelpQuestion {
    static func fixture(
        id: String = "id",
        question: String = "¿Pregunta?",
        answer: String = "Respuesta."
    ) -> HelpQuestion {
        HelpQuestion(id: id, question: question, answer: answer)
    }
}
