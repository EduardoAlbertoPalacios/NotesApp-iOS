/// Preguntas frecuentes de la ayuda, en el orden en que se muestran (spec 017, RF-8).
public struct GetHelpQuestionsUseCase: Sendable {
    private let repository: any HelpRepository

    public init(repository: any HelpRepository) {
        self.repository = repository
    }

    public func callAsFunction() -> [HelpQuestion] {
        repository.questions()
    }
}
