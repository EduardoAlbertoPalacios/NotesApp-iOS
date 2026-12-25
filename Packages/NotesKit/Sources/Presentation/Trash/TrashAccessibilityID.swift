import Domain

/// Identificadores para las pruebas de UI de la papelera (spec 014).
enum TrashAccessibilityID {
    static let screen = "trash.screen"
    static let backButton = "trash.backButton"
    static let retentionButton = "trash.retentionButton"
    static let counter = "trash.counter"
    static let emptyButton = "trash.emptyButton"
    static let card = "trash.card"
    static let emptyState = "trash.emptyState"
    static let error = "trash.error"
    static let loading = "trash.loading"
    static let banner = "trash.banner"
    static let actionsSheet = "trash.actionsSheet"
    static let restoreAction = "trash.action.restore"
    static let deleteAction = "trash.action.delete"
    static let confirmationAccept = "trash.confirmation.accept"
    static let confirmationCancel = "trash.confirmation.cancel"
    static let retentionSheet = "trash.retentionSheet"
    static func retentionOption(_ retention: TrashRetention) -> String {
        "trash.retentionOption.\(retention.rawValue)"
    }
}
