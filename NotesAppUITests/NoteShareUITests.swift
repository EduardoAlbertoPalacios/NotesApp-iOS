import XCTest

/// Pruebas de UI de compartir una nota (spec 013): el botón Compartir del editor abre el menú del
/// sistema con el texto de la nota. La app se lanza con `-UITesting`: almacén en memoria con las 6
/// notas de ejemplo.
///
/// En el simulador `iPhone Duo` (iOS 27.1) el menú del sistema sale como un *popover* anclado al
/// botón, también en iPhone: sus opciones son celdas `actionGroupCell` ("Copiar", "Imprimir", ...) y
/// `PopoverDismissRegion` lo cierra sin elegir ninguna.
///
/// Fuera de alcance aquí:
/// - Las imágenes compartidas y el aviso "Algunas imágenes no se pudieron compartir": las pruebas de
///   UI no pueden dejar una imagen ilegible en disco; lo cubren las pruebas del ViewModel.
/// - Compartir con otras apps (Mensajes, Mail): no se puede comprobar lo que recibe otra app.
/// - El texto copiado con "Copiar": el proceso de pruebas no puede leer el portapapeles
///   (`UIPasteboard` responde "Operation not authorized" y devuelve `nil`); el texto lo cubren las
///   pruebas de `NoteSharing` y del ViewModel.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class NoteShareUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID` y `NoteEditorAccessibilityID` (el target de UI no
    /// enlaza `Presentation`).
    private enum ID {
        static let listCard = "noteList.card"
        static let newNoteButton = "noteList.newNoteButton"
        static let undoBanner = "noteList.undoBanner"
        static let shareButton = "noteEditor.shareButton"
        static let titleField = "noteEditor.titleField"
        static let content = "noteEditor.content"
    }

    /// Identificadores del menú de compartir del sistema (no son de la app).
    private enum SystemID {
        static let actionCell = "actionGroupCell"
        static let dismissRegion = "PopoverDismissRegion"
    }

    private let timeout: TimeInterval = 10

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Botón

    func testGivenNewNoteWhenEditorAppearsThenShareButtonIsDisabledWithItsLabel() {
        let app = launch()

        openNewNote(in: app)

        let share = element(ID.shareButton, in: app)
        XCTAssertTrue(share.exists, app.debugDescription)
        XCTAssertEqual(share.label, "Compartir nota")
        XCTAssertFalse(share.isEnabled)
    }

    func testGivenNewNoteWhenTypingAndClearingTitleThenShareButtonIsEnabledAndDisabledAgain() {
        let app = launch()
        openNewNote(in: app)
        let share = element(ID.shareButton, in: app)
        let titleField = element(ID.titleField, in: app)

        titleField.tap()
        titleField.typeText("Viaje")

        XCTAssertTrue(wait(for: "isEnabled == true", on: share), app.debugDescription)

        titleField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "Viaje".count + 2))

        XCTAssertEqual(titleField.value as? String, "")
        XCTAssertTrue(wait(for: "isEnabled == false", on: share), app.debugDescription)
    }

    // MARK: - Menú del sistema

    func testGivenExistingNoteWhenTappingShareAndClosingMenuThenNoteDoesNotChange() {
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)

        let share = element(ID.shareButton, in: app)
        XCTAssertTrue(share.isEnabled)
        share.tap()
        let copy = shareOption("Copiar", in: app)
        XCTAssertTrue(copy.waitForExistence(timeout: timeout), app.debugDescription)

        let dismissRegion = element(SystemID.dismissRegion, in: app)
        XCTAssertTrue(dismissRegion.exists, app.debugDescription)
        dismissRegion.tap()

        XCTAssertTrue(copy.waitForNonExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(element(ID.titleField, in: app).value as? String, "Ideas sueltas")
        XCTAssertEqual(element(ID.content, in: app).value as? String, "Un café, una libreta y tiempo para crear.")
        XCTAssertEqual(app.alerts.count, 0)
        XCTAssertTrue(share.isEnabled)
    }

    // MARK: - Helpers

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments = ["-UITesting", "-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        return app
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Opción del menú de compartir del sistema, por su texto.
    private func shareOption(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: SystemID.actionCell)
            .matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func card(titled title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: ID.listCard)
            .matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    private func openNewNote(in app: XCUIApplication) {
        let button = element(ID.newNoteButton, in: app)
        XCTAssertTrue(button.waitForExistence(timeout: timeout))
        button.tap()
        XCTAssertTrue(element(ID.titleField, in: app).waitForExistence(timeout: timeout), app.debugDescription)
    }

    private func openNote(titled title: String, in app: XCUIApplication) {
        let card = card(titled: title, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        tapOnScreen(card, in: app)
        XCTAssertTrue(element(ID.titleField, in: app).waitForExistence(timeout: timeout), app.debugDescription)
    }

    /// Toca la tarjeta cerca de su borde superior, después de desplazar la lista si hace falta:
    /// "Nueva nota", el aviso "Deshacer" y el teclado flotan sobre la lista (un toque ahí abriría una
    /// nota nueva o desharía el borrado en lugar de abrir la tarjeta).
    private func tapOnScreen(_ card: XCUIElement, in app: XCUIApplication) {
        let tapOffset: CGFloat = 24
        let margin: CGFloat = 8
        let window = app.windows.firstMatch.frame
        let floating = [
            element(ID.newNoteButton, in: app), element(ID.undoBanner, in: app), app.keyboards.firstMatch,
        ]
        func isClear() -> Bool {
            let cardFrame = card.frame
            let limit = floating.filter(\.exists).map(\.frame)
                .filter { $0.minX < cardFrame.maxX && $0.maxX > cardFrame.minX }
                .reduce(window.maxY) { min($0, $1.minY) }
            return cardFrame.minY + tapOffset < limit - margin
        }
        var swipes = 0
        while !isClear(), swipes < 4 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(isClear(), "La tarjeta no llegó a verse: \(card.frame)\n\(app.debugDescription)")
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
            .withOffset(CGVector(dx: 0, dy: tapOffset))
            .tap()
    }

    private func wait(for predicate: String, on element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
