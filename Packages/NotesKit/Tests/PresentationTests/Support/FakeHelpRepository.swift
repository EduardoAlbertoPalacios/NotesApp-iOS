import Domain

struct FakeHelpRepository: HelpRepository {
    private let storedQuestions: [HelpQuestion]

    init(questions: [HelpQuestion] = []) {
        storedQuestions = questions
    }

    func questions() -> [HelpQuestion] {
        storedQuestions
    }
}
