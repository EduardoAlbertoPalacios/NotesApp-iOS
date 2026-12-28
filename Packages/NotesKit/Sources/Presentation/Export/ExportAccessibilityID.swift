/// Identificadores para las pruebas de UI de "Exportar notas" (spec 015).
enum ExportAccessibilityID {
    static let screen = "export.screen"
    static let backButton = "export.backButton"
    static let counter = "export.counter"
    /// "Seleccionar todas" o "Quitar selección".
    static let toggleAllButton = "export.toggleAllButton"
    /// Fila de una nota: un solo elemento, seleccionado o no.
    static let row = "export.row"
    static let exportButton = "export.exportButton"
    static let emptyState = "export.emptyState"
    static let error = "export.error"
    static let loading = "export.loading"
    static let failureBanner = "export.failureBanner"
}
