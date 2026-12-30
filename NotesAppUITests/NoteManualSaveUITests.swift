import XCTest

/// Pruebas de UI del guardado automático activable (spec 016): fila de "Ajustes", botón "Guardar",
/// diálogo "¿Guardar los cambios?", eliminar con cambios, cambios recuperados y fallo al guardar.
///
/// La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de ejemplo y ajustes propios que
/// se borran al lanzar, así que el guardado automático empieza activado. `-UITestingManualSave` lo
/// desactiva y `-UITestingRecoveredDraft` deja pendientes los cambios de una nota nueva.
///
/// Fuera de alcance aquí:
/// - Recuperar los cambios tras cerrar la app de verdad (RF-42, RF-44): `-UITesting` usa una carpeta nueva
///   en cada lanzamiento; pruebas unitarias y demo manual.
/// - Fallo al guardar el ajuste (RF-7, RF-8), VoiceOver, texto grande y contraste: pruebas unitarias,
///   previews y demo manual.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class NoteManualSaveUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID`, `SettingsAccessibilityID` y `NoteEditorAccessibilityID` (el
    /// target de UI no enlaza `Presentation`).
    private enum ID {
        static let listCounter = "noteList.counter"
        static let listCard = "noteList.card"
        static let listError = "noteList.error"
        static let newNoteButton = "noteList.newNoteButton"
        static let settingsButton = "noteList.settingsButton"
        static let undoBanner = "noteList.undoBanner"
        static let undoButton = "noteList.undoButton"

        static let settingsScreen = "settings.screen"
        static let settingsBackButton = "settings.backButton"
        static let autosaveRow = "settings.autosaveRow"

        static let backButton = "noteEditor.backButton"
        static let saveButton = "noteEditor.saveButton"
        static let pinButton = "noteEditor.pinButton"
        static let moreButton = "noteEditor.moreButton"
        static let deleteMenuItem = "noteEditor.menu.delete"
        static let titleField = "noteEditor.titleField"
        static let content = "noteEditor.content"
        static let saveStatus = "noteEditor.saveStatus"
        static let unsavedStatus = "noteEditor.unsavedStatus"
        static let saveError = "noteEditor.saveError"
        static let leaveSave = "noteEditor.leave.save"
        static let leaveDiscard = "noteEditor.leave.discard"
        static let leaveCancel = "noteEditor.leave.cancel"
    }

    private enum LaunchArgument {
        static let uiTesting = "-UITesting"
        static let loadFailure = "-UITestingLoadFailure"
        static let manualSave = "-UITestingManualSave"
        static let recoveredDraft = "-UITestingRecoveredDraft"
    }

    private let timeout: TimeInterval = 10
    private let sampleNoteCount = 6
    private let sampleCounter = "6 notas · un espacio para tus ideas"
    private let noteTitle = "Ideas sueltas"
    /// No aparece en ninguna nota de ejemplo.
    private let addedText = "Zafiro"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Fila de "Ajustes" (RF-1 a RF-3, RF-9, RF-11, RF-14, RF-46)

    func testGivenAutosaveOnWhenTappingRowAwayFromSwitchThenEditorShowsSaveButtonOnlyWhileOff() {
        let app = launch()
        openSettings(in: app)
        let row = element(ID.autosaveRow, in: app)
        XCTAssertTrue(waitForValue("1", of: row), "RF-5: \(String(describing: row.value))")
        XCTAssertTrue(row.isEnabled)
        XCTAssertEqual(row.elementType, .switch)
        XCTAssertEqual(row.label, "Guardado automático, Guarda mientras escribes")

        tapAwayFromSwitch(row)
        XCTAssertTrue(waitForValue("0", of: row), "RF-3: \(String(describing: row.value))")
        closeSettings(in: app)

        openNote(titled: noteTitle, in: app)
        let saveButton = element(ID.saveButton, in: app)
        XCTAssertTrue(saveButton.exists, "RF-14\n\(app.debugDescription)")
        XCTAssertEqual(saveButton.label, "Guardar")
        XCTAssertLessThan(saveButton.frame.midX, element(ID.pinButton, in: app).frame.midX, "RF-14")
        goBackToList(in: app)

        openSettings(in: app)
        XCTAssertTrue(waitForValue("0", of: row), "RF-2: \(String(describing: row.value))")
        tapAwayFromSwitch(row)
        XCTAssertTrue(waitForValue("1", of: row), "RF-3: \(String(describing: row.value))")
        closeSettings(in: app)

        openNote(titled: noteTitle, in: app)
        XCTAssertTrue(element(ID.pinButton, in: app).exists)
        XCTAssertFalse(saveButton.exists, "RF-11\n\(app.debugDescription)")
    }

    // MARK: - Botón "Guardar" (RF-15, RF-17, RF-18, RF-20, RF-21, RF-32)

    func testGivenChangesWhenTappingSaveThenStaysInEditorAndBackShowsChangeWithoutDialog() {
        let app = launch(extraArguments: [LaunchArgument.manualSave])
        openNote(titled: noteTitle, in: app)
        let saveButton = element(ID.saveButton, in: app)
        XCTAssertTrue(saveButton.exists, app.debugDescription)
        XCTAssertFalse(saveButton.isEnabled, "RF-15")
        XCTAssertFalse(element(ID.unsavedStatus, in: app).exists)

        addText(in: app)
        XCTAssertTrue(saveButton.isEnabled)
        XCTAssertFalse(element(ID.saveStatus, in: app).exists)

        saveButton.tap()

        let saveStatus = element(ID.saveStatus, in: app)
        XCTAssertTrue(saveStatus.waitForExistence(timeout: timeout), "RF-20\n\(app.debugDescription)")
        XCTAssertEqual(saveStatus.label, "Todos los cambios guardados")
        XCTAssertFalse(element(ID.unsavedStatus, in: app).exists)
        XCTAssertTrue(wait(for: "enabled == false", on: saveButton), "RF-15")
        XCTAssertTrue(element(ID.titleField, in: app).exists, "RF-21")

        goBackToList(in: app)

        XCTAssertEqual(app.alerts.count, 0, "RF-32")
        XCTAssertTrue(card(containing: addedText, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(cardLabel(in: app).contains(addedText), "Etiqueta: \(cardLabel(in: app))")
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    // MARK: - Diálogo "¿Guardar los cambios?" (RF-23, RF-24, RF-26 a RF-31)

    func testGivenChangesWhenGoingBackAndChoosingSaveThenListShowsChange() {
        let app = launch(extraArguments: [LaunchArgument.manualSave])
        openNote(titled: noteTitle, in: app)
        addText(in: app)

        openLeaveDialog(in: app)
        element(ID.leaveSave, in: app).tap()

        waitForList(in: app)
        XCTAssertTrue(card(containing: addedText, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(cardLabel(in: app).contains(addedText), "Etiqueta: \(cardLabel(in: app))")
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    func testGivenChangesWhenGoingBackAndChoosingDiscardThenListKeepsPreviousVersion() {
        let app = launch(extraArguments: [LaunchArgument.manualSave])
        let labelBefore = cardLabel(in: app)
        openNote(titled: noteTitle, in: app)
        addText(in: app)

        openLeaveDialog(in: app)
        element(ID.leaveDiscard, in: app).tap()

        waitForList(in: app)
        XCTAssertEqual(cardLabel(in: app), labelBefore, "RF-29")
        XCTAssertFalse(card(containing: addedText, in: app).exists)
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    func testGivenChangesWhenGoingBackAndChoosingCancelThenStaysInEditorWithUnsavedChanges() {
        let app = launch(extraArguments: [LaunchArgument.manualSave])
        openNote(titled: noteTitle, in: app)
        addText(in: app)
        let contentBefore = element(ID.content, in: app).value as? String

        let dialog = openLeaveDialog(in: app)
        element(ID.leaveCancel, in: app).tap()

        XCTAssertTrue(dialog.waitForNonExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(element(ID.content, in: app).value as? String, contentBefore)
        XCTAssertTrue(element(ID.unsavedStatus, in: app).exists, "RF-31\n\(app.debugDescription)")
        XCTAssertTrue(element(ID.saveButton, in: app).isEnabled)
        XCTAssertFalse(element(ID.listCounter, in: app).exists)
    }

    // MARK: - Nota vacía (RF-16, RF-25, RF-29, RF-33, CL-6)

    func testGivenExistingNoteEmptiedWhenGoingBackThenDialogOffersOnlyDiscardAndCancel() {
        let app = launch(extraArguments: [LaunchArgument.manualSave])
        let labelBefore = cardLabel(in: app)
        openNote(titled: noteTitle, in: app)
        clear(element(ID.titleField, in: app))
        clear(element(ID.content, in: app))
        XCTAssertTrue(waitForValue("", of: element(ID.titleField, in: app)), app.debugDescription)
        XCTAssertTrue(waitForValue("", of: element(ID.content, in: app)), app.debugDescription)
        XCTAssertTrue(wait(for: "enabled == false", on: element(ID.saveButton, in: app)), "RF-16")

        openLeaveDialog(offersSave: false, in: app)
        element(ID.leaveDiscard, in: app).tap()

        waitForList(in: app)
        XCTAssertEqual(cardLabel(in: app), labelBefore, "RF-29")
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    func testGivenEmptyNewNoteWhenGoingBackThenReturnsWithoutDialogOrNewNote() {
        let app = launch(extraArguments: [LaunchArgument.manualSave])
        openNewNote(in: app)
        XCTAssertFalse(element(ID.saveButton, in: app).isEnabled, "RF-15")

        goBackToList(in: app)

        XCTAssertEqual(app.alerts.count, 0, "RF-33")
        XCTAssertEqual(element(ID.listCounter, in: app).label, sampleCounter)
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    // MARK: - Eliminar (RF-34, RF-35, RF-37)

    func testGivenChangesWhenDeletingAndTappingUndoThenSavedVersionReturns() {
        let app = launch(extraArguments: [LaunchArgument.manualSave])
        let labelBefore = cardLabel(in: app)
        openNote(titled: noteTitle, in: app)
        addText(in: app)

        tapDeleteInMoreMenu(in: app)
        // El aviso caduca a los 5 s y cada consulta tarda ~1 s: se toca "Deshacer" cuanto antes. Que
        // aparezca ya demuestra que no hubo diálogo (RF-34).
        let undoButton = element(ID.undoButton, in: app)
        XCTAssertTrue(undoButton.waitForExistence(timeout: timeout), "RF-34\n\(app.debugDescription)")
        undoButton.tap()

        XCTAssertTrue(card(titled: noteTitle, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(cardLabel(in: app), labelBefore, "RF-37")
        XCTAssertFalse(card(containing: addedText, in: app).exists, "RF-35")
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    // MARK: - Cambios recuperados (RF-28, RF-30, RF-42, RF-43)

    func testGivenRecoveredDraftWhenSavingThenNoteAppearsInList() {
        let app = launch(extraArguments: [LaunchArgument.recoveredDraft])
        assertRecoveredDraftIsOpen(in: app)

        element(ID.saveButton, in: app).tap()
        XCTAssertTrue(element(ID.saveStatus, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        goBackToList(in: app)

        let recovered = card(titled: "Borrador recuperado", in: app)
        XCTAssertTrue(recovered.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(recovered.label.contains("Texto sin guardar"), "Etiqueta: \(recovered.label)")
        XCTAssertEqual(element(ID.listCounter, in: app).label, "7 notas · un espacio para tus ideas")
    }

    func testGivenRecoveredDraftWhenDiscardingThenListDoesNotShowIt() {
        let app = launch(extraArguments: [LaunchArgument.recoveredDraft])
        assertRecoveredDraftIsOpen(in: app)

        openLeaveDialog(in: app)
        element(ID.leaveDiscard, in: app).tap()

        waitForList(in: app)
        XCTAssertTrue(card(titled: noteTitle, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertFalse(card(titled: "Borrador recuperado", in: app).exists, "RF-30")
        XCTAssertEqual(element(ID.listCounter, in: app).label, sampleCounter)
    }

    // MARK: - Fallo al guardar (RF-38 a RF-40)

    func testGivenUnavailableStorageWhenSavingThenShowsErrorAndDialogSaveDoesNotClose() {
        let app = launch(extraArguments: [LaunchArgument.loadFailure, LaunchArgument.manualSave])
        XCTAssertTrue(element(ID.listError, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        openNewNote(in: app)
        type("Borrador", into: element(ID.titleField, in: app))
        XCTAssertTrue(element(ID.unsavedStatus, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        let saveError = element(ID.saveError, in: app)
        XCTAssertFalse(saveError.exists)

        element(ID.saveButton, in: app).tap()
        XCTAssertTrue(saveError.waitForExistence(timeout: timeout), "RF-38\n\(app.debugDescription)")
        XCTAssertEqual(saveError.label, "No se pudieron guardar los cambios. Lo que escribiste sigue aquí.")
        XCTAssertTrue(wait(for: "enabled == true", on: element(ID.saveButton, in: app)), "RF-39")

        let dialog = openLeaveDialog(in: app)
        element(ID.leaveSave, in: app).tap()

        XCTAssertTrue(dialog.waitForNonExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(saveError.waitForExistence(timeout: timeout), "RF-38\n\(app.debugDescription)")
        // Si el editor fuera a cerrarse, lo haría justo después de cerrarse el diálogo.
        XCTAssertFalse(element(ID.listError, in: app).waitForExistence(timeout: 2), "RF-40\n\(app.debugDescription)")
        XCTAssertEqual(element(ID.titleField, in: app).value as? String, "Borrador")
        XCTAssertEqual(app.alerts.count, 0, "Sin otra alerta (plan D-8)")

        // Los cambios siguen sin guardar: al volver se pregunta otra vez (RF-39).
        openLeaveDialog(in: app)
    }

    // MARK: - Segundo plano (RF-41)

    /// En este simulador `XCUIDevice.shared.press(.home)` no manda la app a segundo plano: se activa la
    /// app Ajustes de iOS y se comprueba el estado antes de volver.
    func testGivenChangesWhenGoingToBackgroundAndReturningThenChangesStayUnsaved() {
        let app = launch(extraArguments: [LaunchArgument.manualSave])
        openNote(titled: noteTitle, in: app)
        addText(in: app)
        let contentBefore = element(ID.content, in: app).value as? String

        let preferences = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        preferences.activate()
        addTeardownBlock { @MainActor in preferences.terminate() }
        XCTAssertTrue(preferences.wait(for: .runningForeground, timeout: timeout))
        XCTAssertTrue(waitForBackground(app), "La app no pasó a segundo plano: \(app.state.rawValue)")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: timeout))

        XCTAssertTrue(element(ID.unsavedStatus, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(element(ID.content, in: app).value as? String, contentBefore)
        XCTAssertTrue(element(ID.saveButton, in: app).isEnabled)
        XCTAssertFalse(element(ID.saveStatus, in: app).exists)
        openLeaveDialog(in: app)
    }

    // MARK: - Helpers

    private func launch(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments =
            [LaunchArgument.uiTesting] + extraArguments
            + ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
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

    private func card(containing text: String, in app: XCUIApplication) -> XCUIElement {
        cards(in: app).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// Etiqueta de la tarjeta de `noteTitle`: título, contenido, categoría y fecha.
    private func cardLabel(in app: XCUIApplication) -> String {
        let card = card(titled: noteTitle, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: timeout), app.debugDescription)
        return card.label
    }

    private func openSettings(in app: XCUIApplication) {
        let button = element(ID.settingsButton, in: app)
        XCTAssertTrue(wait(for: "exists == true AND hittable == true", on: button), app.debugDescription)
        button.tap()
        let row = element(ID.autosaveRow, in: app)
        XCTAssertTrue(wait(for: "exists == true AND hittable == true", on: row), app.debugDescription)
    }

    private func closeSettings(in app: XCUIApplication) {
        element(ID.settingsBackButton, in: app).tap()
        XCTAssertTrue(element(ID.listCounter, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(
            element(ID.settingsScreen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)
    }

    /// Toca el título de la fila, a la izquierda; el interruptor está en el extremo derecho (RF-3).
    private func tapAwayFromSwitch(_ row: XCUIElement) {
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap()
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

    /// Toca la tarjeta cerca de su borde superior, desplazando antes la lista si hace falta: "Nueva nota" y
    /// el aviso "Deshacer" flotan sobre ella.
    private func tapOnScreen(_ card: XCUIElement, in app: XCUIApplication) {
        let tapOffset: CGFloat = 24
        let margin: CGFloat = 8
        let window = app.windows.firstMatch.frame
        let floating = [element(ID.newNoteButton, in: app), element(ID.undoBanner, in: app)]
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

    /// Añade `addedText` al contenido y espera "Cambios sin guardar" (RF-17).
    private func addText(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let content = element(ID.content, in: app)
        type(addedText, into: content)
        XCTAssertTrue(
            wait(for: "value CONTAINS '\(addedText)'", on: content), "Valor: \(String(describing: content.value))",
            file: file, line: line)
        let status = element(ID.unsavedStatus, in: app)
        XCTAssertTrue(
            status.waitForExistence(timeout: timeout), "RF-17\n\(app.debugDescription)", file: file, line: line)
        XCTAssertEqual(status.label, "Cambios sin guardar", file: file, line: line)
    }

    private func assertRecoveredDraftIsOpen(
        in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let title = element(ID.titleField, in: app)
        XCTAssertTrue(
            title.waitForExistence(timeout: timeout), "RF-42\n\(app.debugDescription)", file: file, line: line)
        XCTAssertEqual(title.value as? String, "Borrador recuperado", file: file, line: line)
        XCTAssertEqual(
            element(ID.content, in: app).value as? String, "Texto sin guardar", file: file, line: line)
        let status = element(ID.unsavedStatus, in: app)
        XCTAssertTrue(
            status.waitForExistence(timeout: timeout), "RF-43\n\(app.debugDescription)", file: file, line: line)
        XCTAssertEqual(status.label, "Cambios sin guardar", file: file, line: line)
        XCTAssertTrue(element(ID.saveButton, in: app).isEnabled, "RF-43", file: file, line: line)
    }

    /// Toca volver y espera el diálogo con sus textos y opciones. Los botones salen duplicados en la
    /// jerarquía de la alerta: `element(_:in:)` ya toma el primero.
    @discardableResult
    private func openLeaveDialog(
        offersSave: Bool = true, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        element(ID.backButton, in: app).tap()
        let dialog = app.alerts["¿Guardar los cambios?"].firstMatch
        XCTAssertTrue(
            dialog.waitForExistence(timeout: timeout), "RF-23\n\(app.debugDescription)", file: file, line: line)
        XCTAssertTrue(
            dialog.staticTexts["Si sales sin guardar, perderás los cambios."].firstMatch.exists,
            app.debugDescription, file: file, line: line)
        XCTAssertEqual(
            element(ID.leaveSave, in: app).exists, offersSave, "RF-24, RF-25\n\(app.debugDescription)",
            file: file, line: line)
        XCTAssertEqual(element(ID.leaveDiscard, in: app).label, "Descartar", file: file, line: line)
        XCTAssertEqual(element(ID.leaveCancel, in: app).label, "Cancelar", file: file, line: line)
        return dialog
    }

    private func goBackToList(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        element(ID.backButton, in: app).tap()
        waitForList(in: app, file: file, line: line)
    }

    private func waitForList(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            element(ID.listCounter, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line)
        XCTAssertTrue(
            element(ID.titleField, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line)
    }

    /// Abre el menú ⋯ y elige "Eliminar nota". Reintenta una vez si el menú no llega a mostrarse, como en
    /// `NoteDeletionUITests`.
    private func tapDeleteInMoreMenu(in app: XCUIApplication) {
        let moreButton = element(ID.moreButton, in: app)
        let deleteItem = element(ID.deleteMenuItem, in: app)
        for _ in 1...2 {
            XCTAssertTrue(wait(for: "exists == true AND hittable == true", on: moreButton), app.debugDescription)
            moreButton.tap()
            if wait(for: "exists == true AND hittable == true", on: deleteItem) {
                deleteItem.tap()
                return
            }
        }
        XCTFail("La opción \"Eliminar nota\" no apareció tocable.\n\(app.debugDescription)")
    }

    private func type(_ text: String, into field: XCUIElement) {
        field.tap()
        field.typeText(text)
    }

    /// Borra todo el texto: pone el cursor al final (esquina inferior derecha) y borra carácter a carácter.
    private func clear(_ field: XCUIElement) {
        let length = (field.value as? String)?.count ?? 0
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.9)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: length + 2))
    }

    private func waitForValue(_ value: String, of element: XCUIElement) -> Bool {
        wait(for: "value == '\(value)'", on: element)
    }

    private func wait(for predicate: String, on element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// En segundo plano, ya suspendida o no: iOS puede suspenderla enseguida.
    private func waitForBackground(_ app: XCUIApplication) -> Bool {
        app.wait(for: .runningBackground, timeout: timeout / 2)
            || app.wait(for: .runningBackgroundSuspended, timeout: timeout / 2)
    }
}
