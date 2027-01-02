import Testing
@testable import Domain

struct GetHelpQuestionsUseCaseTests {
    private func makeSut(questions: [HelpQuestion]) -> GetHelpQuestionsUseCase {
        GetHelpQuestionsUseCase(repository: FakeHelpRepository(questions: questions))
    }

    @Test("given questions in repository when getting them then returns them in the same order (RF-8)")
    func returnsRepositoryQuestionsInOrder() {
        let questions = [
            HelpQuestion.fixture(id: "c", question: "¿Zeta?"),
            HelpQuestion.fixture(id: "a", question: "¿Alfa?"),
            HelpQuestion.fixture(id: "b", question: "¿Medio?"),
        ]

        #expect(makeSut(questions: questions)() == questions)
    }

    @Test("given repository without questions when getting them then returns empty list")
    func emptyRepositoryReturnsEmptyList() {
        #expect(makeSut(questions: [])().isEmpty)
    }
}
