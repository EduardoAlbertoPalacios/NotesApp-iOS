import Domain

/// Identificadores para las pruebas de UI.
enum HelpAccessibilityID {
    static let screen = "help.screen"
    static let backButton = "help.backButton"
    static let searchField = "help.searchField"
    static let searchClearButton = "help.searchClearButton"
    static let noResults = "help.noResults"
    static func question(_ id: HelpQuestion.ID) -> String { "help.question.\(id)" }
    static func answer(_ id: HelpQuestion.ID) -> String { "help.answer.\(id)" }
}
