import XCTest

/// Pruebas de UI del color de las notas y del color predeterminado (spec 005, plan paso 7).
///
/// La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de ejemplo (solo "Reunión de
/// equipo" está fijada; "Ideas sueltas" es Vainilla) y ajustes en un suite propio que se borra al
/// lanzar, así que el color predeterminado de partida es Cielo.
///
/// Fuera de alcance aquí:
/// - Tocar fuera de la hoja para cerrarla: XCUITest no lo hace de forma fiable (plan 005, Riesgos);
///   demo manual.
/// - Persistencia del predeterminado al relanzar y fallo al guardarlo (RF-53 a RF-59): pruebas
///   unitarias de `Data`, `Domain` y `Presentation` y demo manual.
/// - Colores reales, VoiceOver y texto grande: previews y demo manual.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class NoteColorUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID`, `SettingsAccessibilityID`, `NoteColorSheetAccessibilityID`
    /// y `NoteEditorAccessibilityID` (el target de UI no enlaza `Presentation`).
    private enum ID {
        static let listCounter = "noteList.counter"
        static let listCard = "noteList.card"
        static let settingsButton = "noteList.settingsButton"
        static let newNoteButton = "noteList.newNoteButton"
        static let undoBanner = "noteList.undoBanner"
        static let searchField = "noteList.searchField"
        static let searchClearButton = "noteList.searchClearButton"

        static let settingsScreen = "settings.screen"
        static let settingsBackButton = "settings.backButton"
        static let defaultColorRow = "settings.defaultColorRow"
        static let versionLabel = "settings.versionLabel"
        /// Habilitada desde la spec 011 (sus flujos están en `ThemeUITests`).
        static let themeRow = "settings.themeRow"
        /// Habilitada desde la spec 012 (sus flujos están en `NotesViewUITests`).
        static let notesViewRow = "settings.notesViewRow"
        /// Habilitada desde la spec 014 (sus flujos están en `TrashUITests`).
        static let trashRow = "settings.trashRow"
        /// Habilitada desde la spec 015 (sus flujos están en `ExportUITests`).
        static let exportRow = "settings.exportRow"
        /// Habilitada desde la spec 016 (sus flujos están en `NoteManualSaveUITests`).
        static let autosaveRow = "settings.autosaveRow"
        static let disabledRows = [
            "settings.helpRow"
        ]

        static let applyColorButton = "applyColorButton"
        static let closeColorSheetButton = "closeColorSheetButton"
        static let colorPreview = "colorPreview"
        static func colorOption(_ rawValue: String) -> String { "colorOption.\(rawValue)" }
        static let colorRawValues = ["plain", "aqua", "pink", "yellow", "lavender", "mint", "peach", "sand"]

        static let editorBackButton = "noteEditor.backButton"
        static let titleField = "noteEditor.titleField"
        static let colorButton = "noteEditor.toolbar.color"
        static let saveStatus = "noteEditor.saveStatus"
    }

    private let timeout: TimeInterval = 10
    private let sampleNoteCount = 6
    private let usualCounter = "6 notas · un espacio para tus ideas"
    private let defaultColorLabel = "Color predeterminado, Para tus nuevas notas"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Ajustes: filas y volver (RF-1 a RF-16)

    func testGivenNoteListWhenOpeningSettingsThenShowsSkyDefaultDisabledRowsAndBackReturnsToList() throws {
        let app = launch()

        openSettings(in: app)

        let screen = try app.snapshot()
        let row = try XCTUnwrap(find(ID.defaultColorRow, in: screen), app.debugDescription)
        XCTAssertEqual(row.label, defaultColorLabel)
        XCTAssertEqual(row.value as? String, "Cielo")
        XCTAssertTrue(row.isEnabled)
        let themeRow = try XCTUnwrap(find(ID.themeRow, in: screen), "Falta \(ID.themeRow)")
        XCTAssertTrue(themeRow.isEnabled, "La fila \"Tema\" debería estar habilitada (spec 011).")
        let notesViewRow = try XCTUnwrap(find(ID.notesViewRow, in: screen), "Falta \(ID.notesViewRow)")
        XCTAssertTrue(notesViewRow.isEnabled, "La fila \"Vista de notas\" debería estar habilitada (spec 012).")
        let trashRow = try XCTUnwrap(find(ID.trashRow, in: screen), "Falta \(ID.trashRow)")
        XCTAssertTrue(trashRow.isEnabled, "La fila \"Papelera\" debería estar habilitada (spec 014).")
        let exportRow = try XCTUnwrap(find(ID.exportRow, in: screen), "Falta \(ID.exportRow)")
        XCTAssertTrue(exportRow.isEnabled, "La fila \"Exportar notas\" debería estar habilitada (spec 015).")
        let autosaveRow = try XCTUnwrap(find(ID.autosaveRow, in: screen), "Falta \(ID.autosaveRow)")
        XCTAssertTrue(autosaveRow.isEnabled, "La fila \"Guardado automático\" debería estar habilitada (spec 016).")
        for identifier in ID.disabledRows {
            let disabled = try XCTUnwrap(find(identifier, in: screen), "Falta \(identifier)")
            XCTAssertFalse(
                disabled.isEnabled,
                "\(identifier) debería estar deshabilitada. Tipo: \(disabled.elementType.rawValue), "
                    + "etiqueta: \(disabled.label), valor: \(String(describing: disabled.value)), "
                    + "hijos: \(disabled.children.map { "\($0.elementType.rawValue) enabled=\($0.isEnabled)" })"
            )
        }
        XCTAssertNotNil(find(ID.versionLabel, in: screen))

        closeSettings(in: app)

        XCTAssertTrue(waitForLabel(usualCounter, of: element(ID.listCounter, in: app)), app.debugDescription)
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    // MARK: - La búsqueda se conserva (RF-3)

    func testGivenActiveSearchWhenOpeningSettingsAndGoingBackThenSearchRemains() throws {
        let app = launch()
        XCTAssertTrue(waitForLabel(usualCounter, of: element(ID.listCounter, in: app)), app.debugDescription)
        let field = element(ID.searchField, in: app)
        XCTAssertTrue(waitUntilHittable(field), app.debugDescription)
        field.tap()
        field.typeText("reunion")
        XCTAssertTrue(waitForLabel("1 resultado", of: element(ID.listCounter, in: app)), app.debugDescription)

        openSettings(in: app)
        closeSettings(in: app)

        XCTAssertTrue(waitForLabel("1 resultado", of: element(ID.listCounter, in: app)), app.debugDescription)
        let screen = try app.snapshot()
        XCTAssertEqual(find(ID.searchField, in: screen)?.value as? String, "reunion")
        XCTAssertNotNil(find(ID.searchClearButton, in: screen))
        let cards = findAll(ID.listCard, in: screen)
        XCTAssertEqual(cards.count, 1, "Tarjetas: \(cards.map(\.label))")
        XCTAssertTrue(cards.first?.label.hasPrefix("Reunión de equipo") == true, "Tarjetas: \(cards.map(\.label))")
    }

    // MARK: - Aplicar un predeterminado (RF-22, RF-32 a RF-37, RF-50)

    func testGivenSettingsWhenApplyingLavenderThenRowShowsLavenderAndNewNoteUsesIt() throws {
        let app = launch()
        openSettings(in: app)
        openDefaultColorSheet(in: app)
        let sheet = try app.snapshot()
        XCTAssertEqual(selectedOptions(in: sheet), [ID.colorOption("aqua")])
        for rawValue in ID.colorRawValues {
            XCTAssertNotNil(find(ID.colorOption(rawValue), in: sheet), "Falta la opción \(rawValue)")
        }

        element(ID.colorOption("lavender"), in: app).tap()
        XCTAssertTrue(waitUntilSelected(element(ID.colorOption("lavender"), in: app)), app.debugDescription)
        let preview = try XCTUnwrap(find(ID.colorPreview, in: try app.snapshot()))
        XCTAssertTrue(preview.label.contains("Lavanda"), "Vista previa: \(preview.label)")
        element(ID.applyColorButton, in: app).tap()

        XCTAssertTrue(element(ID.applyColorButton, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(waitForValue("Lavanda", of: element(ID.defaultColorRow, in: app)), app.debugDescription)

        closeSettings(in: app)
        openNewNote(in: app)

        XCTAssertTrue(waitForValue("Lavanda", of: element(ID.colorButton, in: app)), app.debugDescription)
    }

    // MARK: - Cerrar sin aplicar (RF-38 a RF-41)

    func testGivenColorChosenWhenClosingWithXThenRowIsUnchangedAndReopeningMarksCurrent() throws {
        let app = launch()
        openSettings(in: app)
        openDefaultColorSheet(in: app)

        element(ID.colorOption("mint"), in: app).tap()
        XCTAssertTrue(waitUntilSelected(element(ID.colorOption("mint"), in: app)), app.debugDescription)
        element(ID.closeColorSheetButton, in: app).tap()

        assertSheetClosedAndDefaultIs("Cielo", in: app)
        openDefaultColorSheet(in: app)
        XCTAssertEqual(selectedOptions(in: try app.snapshot()), [ID.colorOption("aqua")])
    }

    func testGivenColorChosenWhenSwipingSheetDownThenRowIsUnchangedAndReopeningMarksCurrent() throws {
        let app = launch()
        openSettings(in: app)
        openDefaultColorSheet(in: app)

        element(ID.colorOption("peach"), in: app).tap()
        XCTAssertTrue(waitUntilSelected(element(ID.colorOption("peach"), in: app)), app.debugDescription)
        swipeSheetDown(in: app)

        assertSheetClosedAndDefaultIs("Cielo", in: app)
        openDefaultColorSheet(in: app)
        XCTAssertEqual(selectedOptions(in: try app.snapshot()), [ID.colorOption("aqua")])
    }

    // MARK: - "Sin color" como predeterminado (RF-17, RF-23)

    func testGivenSettingsWhenApplyingNoColorThenRowShowsNoColor() {
        let app = launch()
        openSettings(in: app)
        openDefaultColorSheet(in: app)

        applyColor("plain", in: app)

        XCTAssertTrue(waitForValue("Sin color", of: element(ID.defaultColorRow, in: app)), app.debugDescription)
        XCTAssertEqual(element(ID.defaultColorRow, in: app).label, defaultColorLabel)
    }

    // MARK: - Color de una nota guardada (RF-25, RF-42 a RF-49)

    func testGivenIdeasNoteWhenApplyingSandThenButtonShowsSandAndNoteBecomesFirstUnpinned() throws {
        let app = launch()
        XCTAssertTrue(card(titled: "Ideas sueltas", in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertFalse(
            isFirstUnpinned(card(titled: "Ideas sueltas", in: app), in: app),
            "\"Ideas sueltas\" ya era la primera sin fijar: la prueba no demostraría nada."
        )
        openNote(titled: "Ideas sueltas", in: app)
        let colorButton = element(ID.colorButton, in: app)
        XCTAssertEqual(colorButton.value as? String, "Vainilla")

        colorButton.tap()
        XCTAssertTrue(element(ID.applyColorButton, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(selectedOptions(in: try app.snapshot()), [ID.colorOption("yellow")])
        applyColor("sand", in: app)

        XCTAssertTrue(waitForValue("Arena", of: colorButton), app.debugDescription)
        XCTAssertTrue(element(ID.saveStatus, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        goBackToList(in: app)

        let edited = card(titled: "Ideas sueltas", in: app)
        XCTAssertTrue(edited.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(isFirstUnpinned(edited, in: app), "Marcos: \(edited.frame) frente a \(pinnedFrame(in: app))")
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
    }

    // MARK: - Nota nueva solo con color (RF-52)

    func testGivenNewNoteWhenApplyingColorAndGoingBackWithoutWritingThenNoNoteIsCreated() {
        let app = launch()
        XCTAssertTrue(waitForLabel(usualCounter, of: element(ID.listCounter, in: app)), app.debugDescription)
        openNewNote(in: app)
        XCTAssertTrue(waitForValue("Cielo", of: element(ID.colorButton, in: app)), app.debugDescription)

        element(ID.colorButton, in: app).tap()
        XCTAssertTrue(element(ID.applyColorButton, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        applyColor("pink", in: app)
        XCTAssertTrue(waitForValue("Rosa", of: element(ID.colorButton, in: app)), app.debugDescription)
        goBackToList(in: app)

        XCTAssertTrue(waitForLabel(usualCounter, of: element(ID.listCounter, in: app)), app.debugDescription)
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

    private func pinnedFrame(in app: XCUIApplication) -> CGRect {
        card(titled: "Reunión de equipo", in: app).frame
    }

    /// Posición 1 de la cuadrícula (RF-8 de la spec 001): arriba de la segunda columna, en la misma
    /// fila que la única fijada.
    private func isFirstUnpinned(_ card: XCUIElement, in app: XCUIApplication) -> Bool {
        let pinned = pinnedFrame(in: app)
        let frame = card.frame
        return frame.minX > pinned.maxX && abs(frame.minY - pinned.minY) <= 1
    }

    private func openSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.settingsButton, in: app)
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription, file: file, line: line)
        XCTAssertEqual(button.label, "Ajustes", file: file, line: line)
        button.tap()
        XCTAssertTrue(
            element(ID.defaultColorRow, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    private func closeSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        element(ID.settingsBackButton, in: app).tap()
        XCTAssertTrue(
            element(ID.listCounter, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
        XCTAssertTrue(
            element(ID.settingsScreen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    private func openDefaultColorSheet(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = element(ID.defaultColorRow, in: app)
        XCTAssertTrue(waitUntilHittable(row), app.debugDescription, file: file, line: line)
        row.tap()
        XCTAssertTrue(
            waitUntilHittable(element(ID.applyColorButton, in: app)), app.debugDescription, file: file, line: line
        )
    }

    private func applyColor(_ rawValue: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let option = element(ID.colorOption(rawValue), in: app)
        XCTAssertTrue(waitUntilHittable(option), app.debugDescription, file: file, line: line)
        option.tap()
        XCTAssertTrue(waitUntilSelected(option), app.debugDescription, file: file, line: line)
        element(ID.applyColorButton, in: app).tap()
        XCTAssertTrue(
            element(ID.applyColorButton, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    private func assertSheetClosedAndDefaultIs(
        _ name: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            element(ID.applyColorButton, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
        XCTAssertTrue(
            waitForValue(name, of: element(ID.defaultColorRow, in: app)), app.debugDescription, file: file, line: line
        )
    }

    /// Arrastra la hoja hacia abajo desde su borde superior (junto al asa) hasta el pie de la pantalla.
    private func swipeSheetDown(in app: XCUIApplication) {
        let close = element(ID.closeColorSheetButton, in: app)
        XCTAssertTrue(waitUntilHittable(close), app.debugDescription)
        let start = close.coordinate(withNormalizedOffset: CGVector(dx: -4, dy: -0.5))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        start.press(forDuration: 0.1, thenDragTo: end)
    }

    private func openNewNote(in app: XCUIApplication) {
        let button = element(ID.newNoteButton, in: app)
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription)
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
        element(ID.editorBackButton, in: app).tap()
        XCTAssertTrue(element(ID.listCounter, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(element(ID.titleField, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)
    }

    /// Identificadores de las opciones de color marcadas como seleccionadas.
    private func selectedOptions(in snapshot: any XCUIElementSnapshot) -> [String] {
        ID.colorRawValues.map(ID.colorOption).filter { find($0, in: snapshot)?.isSelected == true }
    }

    // MARK: - Esperas (sin `sleep`)

    private func wait(for format: String, _ arguments: [Any] = [], on element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: format, argumentArray: arguments)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func waitUntilHittable(_ element: XCUIElement) -> Bool {
        wait(for: "exists == true AND hittable == true", on: element)
    }

    private func waitUntilSelected(_ element: XCUIElement) -> Bool {
        wait(for: "exists == true AND selected == true", on: element)
    }

    private func waitForLabel(_ label: String, of element: XCUIElement) -> Bool {
        wait(for: "exists == true AND label == %@", [label], on: element)
    }

    private func waitForValue(_ value: String, of element: XCUIElement) -> Bool {
        wait(for: "exists == true AND value == %@", [value], on: element)
    }

    // MARK: - Instantáneas (una sola consulta a la app)

    private func findAll(_ identifier: String, in snapshot: any XCUIElementSnapshot) -> [any XCUIElementSnapshot] {
        let own: [any XCUIElementSnapshot] = snapshot.identifier == identifier ? [snapshot] : []
        return own + snapshot.children.flatMap { findAll(identifier, in: $0) }
    }

    private func find(_ identifier: String, in snapshot: any XCUIElementSnapshot) -> (any XCUIElementSnapshot)? {
        findAll(identifier, in: snapshot).first
    }
}
