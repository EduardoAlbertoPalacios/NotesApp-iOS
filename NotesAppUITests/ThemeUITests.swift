import XCTest

/// Pruebas de UI de la elección del tema en "Ajustes" (spec 011, T-22).
///
/// La app se lanza con `-UITesting` (ajustes en un suite propio que se borra al lanzar, así que no
/// hay tema guardado) y `-UITestingSystemTheme light|dark`, que simula el modo del dispositivo al
/// arrancar: sin tema guardado, la app toma ese modo como tema elegido.
///
/// Fuera de alcance aquí:
/// - Colores reales de cada tema, teclado, selector de fotos, cámara, VoiceOver y texto grande:
///   previews y demo manual (T-25).
/// - Cambiar el modo del dispositivo con la app abierta y relanzar: XCUITest no puede cambiar el
///   del simulador; pruebas unitarias y demo manual.
/// - Tocar fuera de la hoja: XCUITest no lo hace de forma fiable (plan 005, Riesgos).
@MainActor
final class ThemeUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID` y `SettingsAccessibilityID` (el target de UI no enlaza
    /// `Presentation`).
    private enum ID {
        static let settingsButton = "noteList.settingsButton"
        static let themeRow = "settings.themeRow"
        static let lightOption = "settings.themeOption.light"
        static let darkOption = "settings.themeOption.dark"
    }

    private let timeout: TimeInterval = 10
    private let themeLabel = "Tema, Un espacio cómodo para escribir"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Tema inicial según el dispositivo (RF-1, RF-2, RF-25)

    func testGivenDarkDeviceWhenOpeningSettingsThenThemeRowShowsDark() {
        let app = launch(systemTheme: "dark")

        openSettings(in: app)

        let row = element(ID.themeRow, in: app)
        XCTAssertTrue(waitForValue("Oscuro", of: row), app.debugDescription)
        XCTAssertEqual(row.label, themeLabel)
        XCTAssertTrue(row.isEnabled)
    }

    func testGivenLightDeviceWhenOpeningSettingsThenThemeRowShowsLight() {
        let app = launch(systemTheme: "light")

        openSettings(in: app)

        let row = element(ID.themeRow, in: app)
        XCTAssertTrue(waitForValue("Claro", of: row), app.debugDescription)
        XCTAssertEqual(row.label, themeLabel)
        XCTAssertTrue(row.isEnabled)
    }

    // MARK: - Abrir la hoja (RF-3 a RF-8)

    func testGivenLightThemeWhenTappingThemeRowThenSheetShowsLightSelected() throws {
        let app = launch(systemTheme: "light")
        openSettings(in: app)

        openThemeSheet(in: app)

        let sheet = try app.snapshot()
        let light = try XCTUnwrap(find(ID.lightOption, in: sheet), app.debugDescription)
        let dark = try XCTUnwrap(find(ID.darkOption, in: sheet), app.debugDescription)
        XCTAssertTrue(light.isSelected)
        XCTAssertFalse(dark.isSelected)
        XCTAssertEqual(light.label, "Claro")
        XCTAssertEqual(dark.label, "Oscuro")
    }

    func testGivenDarkThemeWhenTappingThemeRowThenSheetShowsDarkSelected() throws {
        let app = launch(systemTheme: "dark")
        openSettings(in: app)

        openThemeSheet(in: app)

        let sheet = try app.snapshot()
        let light = try XCTUnwrap(find(ID.lightOption, in: sheet), app.debugDescription)
        let dark = try XCTUnwrap(find(ID.darkOption, in: sheet), app.debugDescription)
        XCTAssertTrue(dark.isSelected)
        XCTAssertFalse(light.isSelected)
    }

    // MARK: - Elegir otra opción (RF-9, RF-10)

    func testGivenLightThemeWhenChoosingDarkThenSheetClosesAndRowShowsDark() throws {
        let app = launch(systemTheme: "light")
        openSettings(in: app)
        openThemeSheet(in: app)

        element(ID.darkOption, in: app).tap()

        assertSheetClosedAndThemeIs("Oscuro", in: app)
        openThemeSheet(in: app)
        let sheet = try app.snapshot()
        XCTAssertEqual(find(ID.darkOption, in: sheet)?.isSelected, true)
        XCTAssertEqual(find(ID.lightOption, in: sheet)?.isSelected, false)
    }

    // MARK: - Elegir la opción vigente (RF-11)

    func testGivenLightThemeWhenChoosingLightThenSheetClosesAndRowIsUnchanged() {
        let app = launch(systemTheme: "light")
        openSettings(in: app)
        openThemeSheet(in: app)

        element(ID.lightOption, in: app).tap()

        assertSheetClosedAndThemeIs("Claro", in: app)
    }

    func testGivenDarkThemeWhenChoosingDarkThenSheetClosesAndRowIsUnchanged() {
        let app = launch(systemTheme: "dark")
        openSettings(in: app)
        openThemeSheet(in: app)

        element(ID.darkOption, in: app).tap()

        assertSheetClosedAndThemeIs("Oscuro", in: app)
    }

    // MARK: - Cerrar deslizando (RF-12)

    func testGivenThemeSheetWhenSwipingDownThenSheetClosesAndRowIsUnchanged() throws {
        let app = launch(systemTheme: "light")
        openSettings(in: app)
        openThemeSheet(in: app)

        swipeSheetDown(in: app)

        assertSheetClosedAndThemeIs("Claro", in: app)
        openThemeSheet(in: app)
        XCTAssertEqual(find(ID.lightOption, in: try app.snapshot())?.isSelected, true)
    }

    // MARK: - Helpers

    private func launch(systemTheme: String) -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments = [
            "-UITesting", "-UITestingSystemTheme", systemTheme, "-AppleLanguages", "(es)", "-AppleLocale", "es_ES",
        ]
        app.launch()
        return app
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func openSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.settingsButton, in: app)
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription, file: file, line: line)
        button.tap()
        XCTAssertTrue(
            element(ID.themeRow, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    private func openThemeSheet(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = element(ID.themeRow, in: app)
        XCTAssertTrue(waitUntilHittable(row), app.debugDescription, file: file, line: line)
        row.tap()
        XCTAssertTrue(
            waitUntilHittable(element(ID.lightOption, in: app)), app.debugDescription, file: file, line: line
        )
        XCTAssertTrue(
            waitUntilHittable(element(ID.darkOption, in: app)), app.debugDescription, file: file, line: line
        )
    }

    private func assertSheetClosedAndThemeIs(
        _ name: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            element(ID.lightOption, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
        XCTAssertFalse(element(ID.darkOption, in: app).exists, app.debugDescription, file: file, line: line)
        XCTAssertTrue(
            waitForValue(name, of: element(ID.themeRow, in: app)), app.debugDescription, file: file, line: line
        )
    }

    /// Arrastra la hoja hacia abajo desde encima de la primera opción (zona del título) hasta el pie
    /// de la pantalla. La hoja no tiene botón de cerrar.
    private func swipeSheetDown(in app: XCUIApplication) {
        let first = element(ID.lightOption, in: app)
        XCTAssertTrue(waitUntilHittable(first), app.debugDescription)
        let start = first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -0.8))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        start.press(forDuration: 0.1, thenDragTo: end)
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
