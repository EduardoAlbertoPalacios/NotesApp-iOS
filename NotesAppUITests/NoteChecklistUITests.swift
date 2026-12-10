import XCTest

/// Pruebas de UI de las listas de tareas (spec 007): botón "Lista de tareas", Intro y borrar en
/// tareas, casillas, guardado, búsqueda y "Deshacer". La app se lanza con `-UITesting`: almacén en
/// memoria con las 6 notas de ejemplo; "La compra" tiene las tareas Tomates, Leche de avena,
/// Pan integral (completada) y Café.
///
/// El contenido es un solo `UITextView` (`noteEditor.content`) cuyo valor accesible es su texto
/// plano, con las líneas separadas por `\n`. Cada tarea tiene una casilla
/// (`noteEditor.taskCheckbox.<línea>`) con el texto de la tarea como etiqueta y "completada" o
/// "pendiente" como valor: si una línea deja de ser tarea, su casilla desaparece.
///
/// Fuera de alcance aquí:
/// - Formato de las tareas y tachado de las completadas (RF-29 a RF-35): no es legible con
///   XCUITest; PresentationTests.
/// - Lo que lee VoiceOver y en qué orden (RF-48 a RF-52): demo manual.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class NoteChecklistUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID` y `NoteEditorAccessibilityID` (el target de UI no
    /// enlaza `Presentation`).
    private enum ID {
        static let listCounter = "noteList.counter"
        static let listCard = "noteList.card"
        static let newNoteButton = "noteList.newNoteButton"
        static let searchField = "noteList.searchField"
        static let undoBanner = "noteList.undoBanner"
        static let undoButton = "noteList.undoButton"
        static let backButton = "noteEditor.backButton"
        static let moreButton = "noteEditor.moreButton"
        static let deleteMenuItem = "noteEditor.menu.delete"
        static let titleField = "noteEditor.titleField"
        static let saveStatus = "noteEditor.saveStatus"
        static let checklistButton = "noteEditor.toolbar.checklist"
        static let content = "noteEditor.content"

        static func taskCheckbox(_ line: Int) -> String { "noteEditor.taskCheckbox.\(line)" }
    }

    private let timeout: TimeInterval = 10
    private let sampleNoteCount = 6
    private let shoppingText = "Tomates\nLeche de avena\nPan integral\nCafé\n"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Botón "Lista de tareas" (RF-2 a RF-4)

    func testGivenExistingNoteWhenMovingCursorBetweenFieldsThenChecklistButtonIsEnabledOnlyInContent() {
        let app = launch()
        openNote(titled: "La compra", in: app)
        let button = element(ID.checklistButton, in: app)

        XCTAssertTrue(button.exists, app.debugDescription)
        XCTAssertFalse(button.isEnabled, "Sin cursor debe estar deshabilitado (RF-4)")

        element(ID.titleField, in: app).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout))
        XCTAssertFalse(button.isEnabled, "Con el cursor en el título debe estar deshabilitado (RF-3)")

        element(ID.content, in: app).tap()
        XCTAssertTrue(wait(for: "enabled == true", on: button), "RF-2\n\(app.debugDescription)")

        element(ID.titleField, in: app).tap()
        XCTAssertTrue(wait(for: "enabled == false", on: button), "RF-3\n\(app.debugDescription)")
    }

    // MARK: - Convertir (RF-5 a RF-10)

    func testGivenTextLineWhenTappingChecklistTwiceThenBecomesPendingTaskAndBackToText() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("Leche", into: content)

        tapChecklistButton(in: app)

        let checkbox = element(ID.taskCheckbox(0), in: app)
        XCTAssertTrue(checkbox.waitForExistence(timeout: timeout), "RF-5\n\(app.debugDescription)")
        XCTAssertEqual(checkbox.label, "Leche")
        XCTAssertEqual(checkbox.value as? String, "pendiente")
        XCTAssertEqual(content.value as? String, "Leche", "RF-10")

        tapChecklistButton(in: app)

        XCTAssertTrue(checkbox.waitForNonExistence(timeout: timeout), "RF-6\n\(app.debugDescription)")
        XCTAssertEqual(content.value as? String, "Leche", "RF-10")
    }

    func testGivenSelectionOverTwoLinesWhenTappingChecklistTwiceThenBothBecomeTasksAndBackToText() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("Leche\nPan", into: content)
        XCTAssertTrue(waitForValue("Leche\nPan", of: content), "Valor: \(String(describing: content.value))")

        selectAll(in: content, app: app)
        tapChecklistButton(in: app)

        let first = element(ID.taskCheckbox(0), in: app)
        let second = element(ID.taskCheckbox(1), in: app)
        XCTAssertTrue(first.waitForExistence(timeout: timeout), "RF-7\n\(app.debugDescription)")
        XCTAssertTrue(second.exists, "RF-7\n\(app.debugDescription)")
        XCTAssertEqual([first.label, second.label], ["Leche", "Pan"])

        tapChecklistButton(in: app)

        XCTAssertTrue(first.waitForNonExistence(timeout: timeout), "RF-9\n\(app.debugDescription)")
        XCTAssertFalse(second.exists, "RF-9\n\(app.debugDescription)")
        XCTAssertEqual(content.value as? String, "Leche\nPan", "RF-10")
    }

    // MARK: - Escribir una lista (RF-14, RF-16)

    func testGivenTaskWhenTypingListWithEnterAndEnterOnEmptyTaskThenLeavesTheList() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        content.tap()
        tapChecklistButton(in: app)
        XCTAssertTrue(element(ID.taskCheckbox(0), in: app).waitForExistence(timeout: timeout), app.debugDescription)

        app.typeText("Leche\nPan\n")

        let emptyTask = element(ID.taskCheckbox(2), in: app)
        XCTAssertTrue(emptyTask.waitForExistence(timeout: timeout), "RF-14\n\(app.debugDescription)")
        XCTAssertEqual(element(ID.taskCheckbox(1), in: app).label, "Pan")
        XCTAssertEqual(emptyTask.value as? String, "pendiente")

        app.typeText("\n")

        XCTAssertTrue(emptyTask.waitForNonExistence(timeout: timeout), "RF-16\n\(app.debugDescription)")
        app.typeText("Fin")
        XCTAssertTrue(waitForValue("Leche\nPan\nFin", of: content), "Valor: \(String(describing: content.value))")
        XCTAssertTrue(element(ID.taskCheckbox(0), in: app).exists)
        XCTAssertTrue(element(ID.taskCheckbox(1), in: app).exists)
        XCTAssertFalse(element(ID.taskCheckbox(2), in: app).exists)
    }

    // MARK: - Borrar al inicio de una tarea (RF-17)

    func testGivenCursorAtStartOfTaskWhenDeletingBackwardThenBecomesTextWithItsText() {
        let app = launch()
        openNote(titled: "La compra", in: app)
        let content = element(ID.content, in: app)
        let checkbox = element(ID.taskCheckbox(1), in: app)
        XCTAssertTrue(checkbox.waitForExistence(timeout: timeout), app.debugDescription)

        // Justo a la derecha de la casilla: el principio de "Leche de avena".
        checkbox.coordinate(withNormalizedOffset: CGVector(dx: 1.1, dy: 0.5)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout), app.debugDescription)
        app.typeText(XCUIKeyboardKey.delete.rawValue)

        XCTAssertTrue(checkbox.waitForNonExistence(timeout: timeout), "RF-17\n\(app.debugDescription)")
        XCTAssertEqual(content.value as? String, shoppingText, "El texto no cambia (RF-17)")
        XCTAssertEqual(element(ID.taskCheckbox(2), in: app).label, "Pan integral")
    }

    // MARK: - Casillas (RF-23 a RF-26)

    func testGivenHiddenKeyboardWhenTappingCheckboxTwiceThenTogglesStateWithoutShowingKeyboard() {
        let app = launch()
        openNote(titled: "La compra", in: app)
        let checkbox = element(ID.taskCheckbox(1), in: app)
        XCTAssertTrue(checkbox.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(checkbox.value as? String, "pendiente")

        checkbox.tap()
        XCTAssertTrue(wait(for: "value == 'completada'", on: checkbox), "RF-23\n\(app.debugDescription)")
        XCTAssertEqual(app.keyboards.count, 0, "RF-26")

        checkbox.tap()
        XCTAssertTrue(wait(for: "value == 'pendiente'", on: checkbox), "RF-24\n\(app.debugDescription)")
        XCTAssertEqual(app.keyboards.count, 0, "RF-26")
        XCTAssertEqual(element(ID.content, in: app).value as? String, shoppingText, "RF-27")
    }

    // MARK: - Guardar y reabrir (RF-36 a RF-38, RF-42)

    func testGivenTasksToggledWhenClosingAndReopeningNoteThenShowsSameTasksAndStates() {
        let app = launch()
        openNote(titled: "La compra", in: app)
        element(ID.taskCheckbox(0), in: app).tap()
        element(ID.taskCheckbox(2), in: app).tap()
        XCTAssertTrue(wait(for: "value == 'pendiente'", on: element(ID.taskCheckbox(2), in: app)))
        let saveStatus = element(ID.saveStatus, in: app)
        XCTAssertTrue(saveStatus.waitForExistence(timeout: timeout), "RF-36\n\(app.debugDescription)")
        goBackToList(in: app)

        openNote(titled: "La compra", in: app)

        let expected = [
            ("Tomates", "completada"),
            ("Leche de avena", "pendiente"),
            ("Pan integral", "pendiente"),
            ("Café", "pendiente"),
        ]
        for (line, (text, status)) in expected.enumerated() {
            let checkbox = element(ID.taskCheckbox(line), in: app)
            XCTAssertTrue(checkbox.waitForExistence(timeout: timeout), "Tarea \(line)\n\(app.debugDescription)")
            XCTAssertEqual(checkbox.label, text)
            XCTAssertEqual(checkbox.value as? String, status, text)
        }
        XCTAssertEqual(element(ID.content, in: app).value as? String, shoppingText, "RF-38")
    }

    func testGivenNewNoteWithOnlyChecklistTappedWhenGoingBackThenItIsNotInTheList() {
        let app = launch()
        openNewNote(in: app)
        element(ID.content, in: app).tap()
        tapChecklistButton(in: app)
        XCTAssertTrue(element(ID.taskCheckbox(0), in: app).waitForExistence(timeout: timeout), app.debugDescription)

        goBackToList(in: app)

        XCTAssertEqual(element(ID.listCounter, in: app).label, "6 notas · un espacio para tus ideas", "RF-42")
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    // MARK: - Buscar (RF-47)

    func testGivenNoteWithTaskCreatedInEditorWhenSearchingTaskTextThenFindsIt() {
        let app = launch()
        openNewNote(in: app)
        type("Viaje", into: element(ID.titleField, in: app))
        element(ID.content, in: app).tap()
        tapChecklistButton(in: app)
        app.typeText("Pasaporte")
        XCTAssertTrue(element(ID.saveStatus, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        goBackToList(in: app)

        let field = element(ID.searchField, in: app)
        XCTAssertTrue(field.waitForExistence(timeout: timeout), app.debugDescription)
        field.tap()
        field.typeText("pasaporte")

        XCTAssertTrue(waitForLabel("1 resultado", of: element(ID.listCounter, in: app)), app.debugDescription)
        let result = cards(in: app).firstMatch
        XCTAssertTrue(result.label.hasPrefix("Viaje"), "Etiqueta: \(result.label)")
        XCTAssertTrue(result.label.contains("Pasaporte, pendiente"), "Etiqueta: \(result.label)")
    }

    // MARK: - Eliminar y "Deshacer" (RF-40)

    func testGivenToggledTaskWhenDeletingNoteAndTappingUndoThenNoteKeepsTasksAndStates() {
        let app = launch()
        openNote(titled: "La compra", in: app)
        element(ID.taskCheckbox(0), in: app).tap()
        XCTAssertTrue(wait(for: "value == 'completada'", on: element(ID.taskCheckbox(0), in: app)))

        tapDeleteInMoreMenu(in: app)
        // El aviso caduca a los 5 s y cada consulta de XCUITest tarda ~1 s: se toca enseguida.
        let undoButton = element(ID.undoButton, in: app)
        XCTAssertTrue(undoButton.waitForExistence(timeout: timeout), app.debugDescription)
        undoButton.tap()

        let restored = card(titled: "La compra", in: app)
        XCTAssertTrue(restored.waitForExistence(timeout: timeout), app.debugDescription)
        let parts = ["Tomates, completada", "Leche de avena, pendiente", "Pan integral, completada", "Café, pendiente"]
        for part in parts {
            XCTAssertTrue(restored.label.contains(part), "\(part)\nEtiqueta: \(restored.label)")
        }
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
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

    private func cards(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: ID.listCard)
    }

    private func card(titled title: String, in app: XCUIApplication) -> XCUIElement {
        cards(in: app).matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    private func openNewNote(in app: XCUIApplication) {
        let button = element(ID.newNoteButton, in: app)
        XCTAssertTrue(button.waitForExistence(timeout: timeout))
        button.tap()
        XCTAssertTrue(element(ID.titleField, in: app).waitForExistence(timeout: timeout), app.debugDescription)
    }

    private func openNote(titled title: String, in app: XCUIApplication) {
        let card = card(titled: title, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: timeout), app.debugDescription)
        tapOnScreen(card, in: app)
        XCTAssertTrue(element(ID.titleField, in: app).waitForExistence(timeout: timeout), app.debugDescription)
    }

    /// Toca la tarjeta cerca de su borde superior, después de desplazar la lista si hace falta: con la
    /// fila de filtros de la spec 009 las últimas tarjetas quedan bajo el borde inferior, y "Nueva nota",
    /// el aviso "Deshacer" y el teclado flotan sobre la lista (un toque ahí abriría una nota nueva o
    /// desharía el borrado en lugar de abrir la tarjeta).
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

    private func goBackToList(in app: XCUIApplication) {
        element(ID.backButton, in: app).tap()
        XCTAssertTrue(element(ID.listCounter, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(element(ID.titleField, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)
    }

    private func type(_ text: String, into field: XCUIElement) {
        field.tap()
        field.typeText(text)
    }

    /// Toca "Lista de tareas" cuando está habilitado (el cursor tiene que estar en el contenido).
    private func tapChecklistButton(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.checklistButton, in: app)
        XCTAssertTrue(wait(for: "enabled == true", on: button), app.debugDescription, file: file, line: line)
        button.tap()
    }

    /// Selecciona todo el contenido con "Seleccionar todo" del menú de edición, que aparece al
    /// tocar sobre el cursor (al final del texto). En español el menú compacto solo muestra
    /// «Seleccionar» y una flecha de paginación: «Seleccionar todo» está en la página siguiente.
    /// Las opciones de la página siguiente no siempre son `menuItems`, así que se buscan por
    /// etiqueta en cualquier tipo de elemento.
    private func selectAll(in field: XCUIElement, app: XCUIApplication) {
        let selectAllLabels = ["Select All", "Seleccionar todo"]
        let nextPageLabels = ["Next Page", "Página siguiente"]
        let item = element(labeledAnyOf: selectAllLabels, in: app)
        let nextPage = element(labeledAnyOf: nextPageLabels, in: app)
        let menu = element(labeledAnyOf: selectAllLabels + nextPageLabels, in: app)
        for _ in 1...3 where !item.exists {
            if !menu.exists {
                field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
                _ = menu.waitForExistence(timeout: 3)
            }
            if !item.exists, nextPage.exists {
                nextPage.tap()
                _ = item.waitForExistence(timeout: 3)
            }
        }
        XCTAssertTrue(item.exists, "No apareció \"Seleccionar todo\".\n\(app.debugDescription)")
        item.tap()
    }

    private func element(labeledAnyOf labels: [String], in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", labels)).firstMatch
    }

    /// Abre el menú ⋯ y elige "Eliminar nota". El menú se anima: si el toque llega antes de que
    /// la opción responda, el menú sigue abierto y se vuelve a tocar (ver `NoteDeletionUITests`).
    private func tapDeleteInMoreMenu(in app: XCUIApplication) {
        let moreButton = element(ID.moreButton, in: app)
        let deleteItem = element(ID.deleteMenuItem, in: app)
        for _ in 1...3 {
            if !deleteItem.exists {
                XCTAssertTrue(wait(for: "hittable == true", on: moreButton), app.debugDescription)
                moreButton.tap()
            }
            if wait(for: "exists == true AND hittable == true", on: deleteItem) {
                deleteItem.tap()
            }
            if element(ID.titleField, in: app).waitForNonExistence(timeout: 3) { return }
        }
        XCTFail("\"Eliminar nota\" no cerró el editor.\n\(app.debugDescription)")
    }

    private func waitForValue(_ value: String, of element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "value == %@", value)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func waitForLabel(_ label: String, of element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "label == %@", label)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func wait(for format: String, on element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
