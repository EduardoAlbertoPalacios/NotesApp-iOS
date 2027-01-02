import XCTest

/// Pruebas de UI de "Ayuda y comentarios" (spec 017, T-14). La app se lanza con `-UITesting`; las 12
/// preguntas van dentro de la app.
///
/// Fuera de alcance aquí:
/// - Textos de las 12 respuestas (RF-8) y reglas de coincidencia (RF-17, RF-18): pruebas unitarias de
///   `Data` y `Domain`.
/// - Anuncios de VoiceOver (RF-33, RF-34): pruebas unitarias con `ManualClock`.
/// - Flechas (RF-14, RF-15), ocultas para la accesibilidad: previews y demo manual.
/// - Plegar y desplegar (RF-27, RF-28) y que iOS cierre la app en segundo plano (CL-7): demo manual.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class HelpUITests: XCTestCase {
    /// Copia de `HelpAccessibilityID`, `SettingsAccessibilityID` y `NoteListAccessibilityID` (el target
    /// de UI no enlaza `Presentation`), más el botón de volver de `NoteEditorAccessibilityID`.
    private enum ID {
        static let settingsButton = "noteList.settingsButton"
        static let listCard = "noteList.card"
        static let editorBackButton = "noteEditor.backButton"
        static let settingsScreen = "settings.screen"
        static let settingsBackButton = "settings.backButton"
        static let themeRow = "settings.themeRow"
        static let helpRow = "settings.helpRow"

        static let screen = "help.screen"
        static let backButton = "help.backButton"
        static let searchField = "help.searchField"
        static let searchClearButton = "help.searchClearButton"
        static let noResults = "help.noResults"
        static let questionPrefix = "help.question."
        static let answerPrefix = "help.answer."
        static func question(_ id: String) -> String { questionPrefix + id }
        static func answer(_ id: String) -> String { answerPrefix + id }
    }

    private let timeout: TimeInterval = 10
    private let searchPlaceholder = "Buscar una pregunta"
    private let open = "Abierta"
    private let closed = "Cerrada"
    /// En el orden de la tabla de la spec (RF-8).
    private let questions = [
        (id: "storage", text: "¿Dónde se guardan mis notas?"),
        (id: "trash", text: "¿Cómo recupero una nota eliminada?"),
        (id: "color", text: "¿Cómo cambio el color de mis notas?"),
        (id: "categories", text: "¿Cómo organizo mis notas por categoría?"),
        (id: "pin", text: "¿Cómo fijo una nota?"),
        (id: "checklist", text: "¿Cómo creo una lista de tareas?"),
        (id: "formatting", text: "¿Cómo doy formato al texto?"),
        (id: "undo", text: "¿Puedo deshacer un cambio?"),
        (id: "autosave", text: "¿Se guardan mis cambios automáticamente?"),
        (id: "share", text: "¿Cómo comparto una nota?"),
        (id: "export", text: "¿Cómo exporto mis notas?"),
        (id: "theme", text: "¿Cómo cambio entre tema claro y oscuro?"),
    ]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() {
        // La orientación del simulador sobrevive a la prueba de giro.
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    // MARK: - Entrar (RF-1, RF-2, RF-5 a RF-8, RF-10, RF-31, RF-32)

    func testGivenSettingsWhenTappingHelpRowThenShowsAllQuestionsClosedAndEmptySearch() throws {
        let app = launch()
        openSettings(in: app)
        let row = element(ID.helpRow, in: app)
        XCTAssertTrue(row.isEnabled, "RF-1")
        XCTAssertEqual(row.label, "Ayuda y comentarios, Nos encanta escucharte", "RF-1")

        openHelp(in: app)

        let screen = try app.snapshot()
        XCTAssertEqual(find(ID.backButton, in: screen)?.label, "Volver")
        for text in [
            "Ayuda y comentarios", "¿En qué podemos ayudarte?",
            "Un poco de ayuda para que tus ideas sigan fluyendo.",
        ] {
            XCTAssertTrue(app.staticTexts[text].exists, "Falta «\(text)»\n\(app.debugDescription)")
        }
        XCTAssertEqual(find(ID.searchField, in: screen)?.label, searchPlaceholder, "RF-32")
        XCTAssertEqual(visibleQuestions(in: screen).map(\.label), questions.map(\.text), "RF-8")
        assertStartsFromScratch(screen)
    }

    // MARK: - Volver (RF-3, RF-4, RF-30)

    func testGivenSearchAndOpenQuestionWhenTappingBackAndReenteringThenStartsFromScratch() throws {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)
        tapQuestion("storage", expecting: open, in: app)
        search("guardan", in: app)
        XCTAssertTrue(waitForQuestions(["storage", "autosave"], in: app), app.debugDescription)

        element(ID.backButton, in: app).tap()
        assertBackInSettings(in: app)
        openHelp(in: app)

        assertStartsFromScratch(try app.snapshot())
    }

    func testGivenHelpWhenSwipingFromLeftEdgeThenReturnsToSettings() {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)

        swipeFromLeftEdge(to: 0.9, in: app)

        assertBackInSettings(in: app)
    }

    func testGivenHelpWhenCancellingEdgeSwipeThenHelpStillRespondsAndNextSwipeReturns() {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)

        // Lento y con pausa antes de soltar: sin inercia, no llega a completarse.
        swipeFromLeftEdge(to: 0.25, velocity: .slow, holding: 0.5, in: app)

        XCTAssertFalse(
            element(ID.screen, in: app).waitForNonExistence(timeout: 2), "El deslizamiento corto volvió a «Ajustes»")
        XCTAssertTrue(
            element(ID.settingsScreen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)
        tapQuestion("storage", expecting: open, in: app)

        swipeFromLeftEdge(to: 0.9, in: app)

        assertBackInSettings(in: app)
    }

    /// El editor no responde al gesto (spec 016): haber pasado por la ayuda no debe activarlo.
    func testGivenReturnFromHelpBySwipeWhenSwipingInEditorThenEditorStaysOpenAndBackButtonWorks() {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)
        swipeFromLeftEdge(to: 0.9, in: app)
        assertBackInSettings(in: app)
        element(ID.settingsBackButton, in: app).tap()
        XCTAssertTrue(
            element(ID.settingsScreen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)

        // La única fijada: siempre es la primera tarjeta.
        let card = app.descendants(matching: .any).matching(identifier: ID.listCard)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Reunión de equipo")).firstMatch
        XCTAssertTrue(waitUntilHittable(card), app.debugDescription)
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 24)).tap()
        let editorBack = element(ID.editorBackButton, in: app)
        XCTAssertTrue(waitUntilHittable(editorBack), app.debugDescription)
        // Fin de la transición: durante ella el gesto no se reconocería y la prueba no demostraría nada.
        XCTAssertTrue(card.waitForNonExistence(timeout: timeout), app.debugDescription)

        swipeFromLeftEdge(to: 0.9, in: app)

        XCTAssertFalse(editorBack.waitForNonExistence(timeout: 2), "El gesto cerró el editor (spec 016)")
        XCTAssertFalse(card.exists, "La lista está a la vista (spec 016)")

        editorBack.tap()

        XCTAssertTrue(editorBack.waitForNonExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(waitUntilHittable(card), app.debugDescription)
        openSettings(in: app)
    }

    // MARK: - Abrir y cerrar (RF-11 a RF-13, RF-31)

    func testGivenClosedQuestionsWhenTappingSeveralThenEachOpensAndClosesOnItsOwn() throws {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)

        tapQuestion("storage", expecting: open, in: app)
        tapQuestion("color", expecting: open, in: app)

        var screen = try app.snapshot()
        XCTAssertEqual(openQuestions(in: screen), ["storage", "color"], "RF-13")
        XCTAssertEqual(answers(in: screen), ["storage", "color"], "RF-11")
        let question = try XCTUnwrap(find(ID.question("storage"), in: screen))
        let answer = try XCTUnwrap(find(ID.answer("storage"), in: screen))
        XCTAssertTrue(answer.label.hasPrefix("Tus notas se guardan en este dispositivo."), answer.label)
        XCTAssertGreaterThanOrEqual(answer.frame.minY, question.frame.maxY - 1, "RF-11: la respuesta va debajo")

        tapQuestion("storage", expecting: closed, in: app)

        XCTAssertTrue(element(ID.answer("storage"), in: app).waitForNonExistence(timeout: timeout), "RF-12")
        screen = try app.snapshot()
        XCTAssertEqual(openQuestions(in: screen), ["color"], "RF-13")
        XCTAssertEqual(answers(in: screen), ["color"], "RF-12")
    }

    // MARK: - Buscar (RF-16 a RF-19, RF-32)

    func testGivenHelpWhenSearchingWithoutAccentThenShowsOnlyTheMatchingQuestion() {
        assertSearch("categoria", shows: ["categories"])
    }

    func testGivenHelpWhenSearchingWithAccentThenShowsOnlyTheMatchingQuestion() {
        assertSearch("categoría", shows: ["categories"])
    }

    func testGivenHelpWhenSearchingWordOfSeveralQuestionsThenKeepsTheirOrder() {
        assertSearch("guardan", shows: ["storage", "autosave"])
    }

    // MARK: - Borrar (RF-20 a RF-24, RF-35, CL-4)

    func testGivenSearchWithoutResultsWhenTappingClearThenShowsAllAndKeepsOpenQuestion() throws {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)
        XCTAssertFalse(element(ID.searchClearButton, in: app).exists, "RF-22")
        tapQuestion("storage", expecting: open, in: app)

        search("hsysh", in: app)

        let noResults = element(ID.noResults, in: app)
        XCTAssertTrue(noResults.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(
            waitForLabel("No hay preguntas que coincidan con «hsysh»", of: noResults), "RF-21: \(noResults.label)")
        let empty = try app.snapshot()
        XCTAssertEqual(visibleQuestions(in: empty).count, 0, "RF-21")
        XCTAssertEqual(answers(in: empty), [], "RF-21")
        XCTAssertEqual(find(ID.searchClearButton, in: empty)?.label, "Borrar búsqueda", "RF-35")

        element(ID.searchClearButton, in: app).tap()

        XCTAssertTrue(waitForQuestions(questions.map(\.id), in: app), "RF-23\n\(app.debugDescription)")
        let screen = try app.snapshot()
        XCTAssertTrue(isEmptySearch(in: screen), "RF-23")
        XCTAssertNil(find(ID.searchClearButton, in: screen), "RF-22")
        XCTAssertNil(find(ID.noResults, in: screen))
        XCTAssertEqual(openQuestions(in: screen), ["storage"], "RF-24")
        XCTAssertEqual(answers(in: screen), ["storage"], "RF-24")
    }

    // MARK: - Teclado (RF-25, RF-26)

    func testGivenKeyboardWhenTappingSearchKeyThenItHidesAndSearchRemains() throws {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)
        search("guardan", in: app)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout), "El teclado no llegó a abrirse.")

        // Con un teclado físico conectado al simulador, el de pantalla existe pero queda fuera de la
        // ventana y no se puede tocar: se comprueba el nombre de la tecla y se pulsa con `\n`.
        let key = app.keyboards.buttons.matching(NSPredicate(format: "label ==[c] 'buscar'")).firstMatch
        XCTAssertTrue(key.exists, "La tecla no es «Buscar»\n\(app.debugDescription)")
        element(ID.searchField, in: app).typeText("\n")

        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: timeout), app.debugDescription)
        try assertSearchRemains("guardan", showing: ["storage", "autosave"], in: app)
    }

    func testGivenKeyboardWhenScrollingThenItHidesAndSearchRemains() throws {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)
        search("guardan", in: app)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout), "El teclado no llegó a abrirse.")

        // Arrastre por encima del teclado: el centro de la pantalla puede caer en las teclas.
        let window = app.windows.firstMatch
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        start.press(forDuration: 0.1, thenDragTo: end)

        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: timeout), app.debugDescription)
        try assertSearchRemains("guardan", showing: ["storage", "autosave"], in: app)
    }

    // MARK: - Conservar el estado (RF-27 a RF-29)

    func testGivenSearchAndOpenQuestionsWhenRotatingThenBothRemain() throws {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)
        tapQuestion("storage", expecting: open, in: app)
        // Deja de verse al buscar: también debe seguir abierta después.
        tapQuestion("color", expecting: open, in: app)
        search("guardan", in: app)
        XCTAssertTrue(waitForQuestions(["storage", "autosave"], in: app), app.debugDescription)

        XCUIDevice.shared.orientation = .landscapeLeft
        let window = app.windows.firstMatch
        guard waitUntil({ window.frame.width > window.frame.height }) else {
            throw XCTSkip("El simulador no giró a horizontal: RF-27 y RF-28 quedan para la demo manual")
        }
        try assertSearchRemains("guardan", showing: ["storage", "autosave"], in: app)
        XCTAssertEqual(openQuestions(in: try app.snapshot()), ["storage"], "RF-28")

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(waitUntil { window.frame.width < window.frame.height })
        try assertSearchRemains("guardan", showing: ["storage", "autosave"], in: app)
        element(ID.searchClearButton, in: app).tap()
        XCTAssertTrue(waitForQuestions(questions.map(\.id), in: app), app.debugDescription)
        XCTAssertEqual(openQuestions(in: try app.snapshot()), ["storage", "color"], "RF-28")
    }

    func testGivenSearchAndOpenQuestionWhenReturningFromAnotherAppThenBothRemain() throws {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)
        tapQuestion("storage", expecting: open, in: app)
        search("guardan", in: app)
        XCTAssertTrue(waitForQuestions(["storage", "autosave"], in: app), app.debugDescription)

        // En `iPhone Duo` el botón de inicio no manda la app a segundo plano: se activa otra app.
        let other = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        other.activate()
        XCTAssertTrue(other.wait(for: .runningForeground, timeout: timeout))
        XCTAssertTrue(
            waitUntil { app.state == .runningBackground || app.state == .runningBackgroundSuspended },
            "La app no pasó a segundo plano: \(app.state.rawValue)")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: timeout))

        try assertSearchRemains("guardan", showing: ["storage", "autosave"], in: app)
        XCTAssertEqual(openQuestions(in: try app.snapshot()), ["storage"], "RF-29")
    }

    // MARK: - Tema (RF-9)

    func testGivenLightThemeWhenOpeningHelpThenBackgroundIsLight() throws {
        let app = launch(systemTheme: "light")
        openSettings(in: app)
        XCTAssertEqual(element(ID.themeRow, in: app).value as? String, "Claro")

        openHelp(in: app)
        tapQuestion("storage", expecting: open, in: app)

        XCTAssertGreaterThan(try backgroundBrightness(in: app), 0.8)
    }

    func testGivenDarkThemeWhenOpeningHelpThenBackgroundIsDark() throws {
        let app = launch(systemTheme: "dark")
        openSettings(in: app)
        XCTAssertEqual(element(ID.themeRow, in: app).value as? String, "Oscuro")

        openHelp(in: app)
        tapQuestion("storage", expecting: open, in: app)

        XCTAssertLessThan(try backgroundBrightness(in: app), 0.3)
    }

    // MARK: - Texto grande (RF-36, CL-6)

    func testGivenLargestTextWhenOpeningAllQuestionsThenLastAnswerCanBeReached() throws {
        let app = launch(extraArguments: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        openSettings(in: app)
        openHelp(in: app)

        for question in questions {
            scrollUntilHittable(element(ID.question(question.id), in: app), in: app)
            tapQuestion(question.id, expecting: open, in: app)
        }

        let window = app.windows.firstMatch.frame
        let lastAnswer = element(ID.answer("theme"), in: app)
        for _ in 0..<10 where lastAnswer.frame.maxY > window.maxY {
            app.swipeUp()
        }
        let screen = try app.snapshot()
        XCTAssertEqual(openQuestions(in: screen), questions.map(\.id))
        XCTAssertEqual(answers(in: screen), questions.map(\.id))
        let answer = try XCTUnwrap(find(ID.answer("theme"), in: screen))
        XCTAssertEqual(answer.label, "Ve a Ajustes → Tema y elige Claro u Oscuro.")
        XCTAssertLessThanOrEqual(answer.frame.maxY, window.maxY, "CL-6: no se llega al final de la última respuesta")
        // Una sola línea de este tamaño ronda los 50 pt: si no crece, el ajuste no se aplicó.
        XCTAssertGreaterThan(answer.frame.height, 90, "El texto más grande no se aplicó")
        for item in findAll(prefix: ID.answerPrefix, in: screen) + visibleQuestions(in: screen) {
            XCTAssertGreaterThanOrEqual(item.frame.minX, window.minX, "RF-36: \(item.label)")
            XCTAssertLessThanOrEqual(item.frame.maxX, window.maxX, "RF-36: \(item.label)")
        }
    }

    // MARK: - Helpers

    private func launch(systemTheme: String = "light", extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments =
            ["-UITesting", "-UITestingSystemTheme", systemTheme, "-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
            + extraArguments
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
            file: file, line: line)
    }

    /// Desde "Ajustes", desplazando si la fila no se ve (última sección, y más abajo con texto grande).
    private func openHelp(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = element(ID.helpRow, in: app)
        XCTAssertTrue(row.waitForExistence(timeout: timeout), app.debugDescription, file: file, line: line)
        scrollUntilHittable(row, in: app, file: file, line: line)
        row.tap()
        XCTAssertTrue(
            waitUntilHittable(element(ID.backButton, in: app)), app.debugDescription, file: file, line: line)
        // Fin de la transición: hasta entonces "Ajustes" sigue debajo.
        XCTAssertTrue(
            element(ID.settingsScreen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line)
    }

    /// Desliza desde el borde izquierdo, a media altura, hasta esa fracción del ancho.
    private func swipeFromLeftEdge(
        to fraction: CGFloat, velocity: XCUIGestureVelocity = .default, holding: TimeInterval = 0,
        in app: XCUIApplication
    ) {
        let window = app.windows.firstMatch
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: velocity, thenHoldForDuration: holding)
    }

    private func assertBackInSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            element(ID.screen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line)
        XCTAssertTrue(
            waitUntilHittable(element(ID.helpRow, in: app)), app.debugDescription, file: file, line: line)
    }

    private func tapQuestion(
        _ id: String, expecting value: String, in app: XCUIApplication, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let question = element(ID.question(id), in: app)
        XCTAssertTrue(waitUntilHittable(question), app.debugDescription, file: file, line: line)
        question.tap()
        XCTAssertTrue(
            waitForValue(value, of: question), "\(id): \(String(describing: question.value))", file: file, line: line)
    }

    private func search(
        _ text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let field = element(ID.searchField, in: app)
        XCTAssertTrue(waitUntilHittable(field), app.debugDescription, file: file, line: line)
        field.tap()
        field.typeText(text)
        XCTAssertTrue(
            waitForValue(text, of: field), "Buscador: \(String(describing: field.value))", file: file, line: line)
    }

    private func assertSearch(
        _ text: String, shows expected: [String], file: StaticString = #filePath, line: UInt = #line
    ) {
        let app = launch()
        openSettings(in: app)
        openHelp(in: app)

        search(text, in: app, file: file, line: line)

        XCTAssertTrue(waitForQuestions(expected, in: app), app.debugDescription, file: file, line: line)
        XCTAssertFalse(element(ID.noResults, in: app).exists, file: file, line: line)
    }

    private func assertSearchRemains(
        _ text: String, showing expected: [String], in app: XCUIApplication, file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let screen = try app.snapshot()
        XCTAssertEqual(find(ID.searchField, in: screen)?.value as? String, text, file: file, line: line)
        XCTAssertEqual(questionIDs(in: screen), expected, file: file, line: line)
    }

    private func assertStartsFromScratch(
        _ screen: any XCUIElementSnapshot, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(isEmptySearch(in: screen), "Buscador con texto (RF-30)", file: file, line: line)
        XCTAssertNil(find(ID.searchClearButton, in: screen), file: file, line: line)
        XCTAssertEqual(questionIDs(in: screen), questions.map(\.id), file: file, line: line)
        XCTAssertEqual(
            visibleQuestions(in: screen).map { $0.value as? String },
            Array(repeating: closed, count: questions.count), "RF-10, RF-31", file: file, line: line)
        XCTAssertEqual(answers(in: screen), [], "RF-10", file: file, line: line)
    }

    /// Un `TextField` vacío expone como valor su texto de ayuda (o nada).
    private func isEmptySearch(in screen: any XCUIElementSnapshot) -> Bool {
        guard let field = find(ID.searchField, in: screen) else { return false }
        let value = field.value as? String
        return value == nil || value == "" || value == searchPlaceholder
    }

    private func scrollUntilHittable(
        _ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        for _ in 0..<15 where !element.isHittable {
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(element.isHittable, app.debugDescription, file: file, line: line)
    }

    /// Brillo (0 a 1) del fondo junto al borde izquierdo, a media altura, donde no hay contenido.
    private func backgroundBrightness(in app: XCUIApplication) throws -> CGFloat {
        let image = try XCTUnwrap(app.screenshot().image.cgImage)
        let area = CGRect(x: image.width / 100, y: image.height / 2, width: 4, height: 4)
        let sample = try XCTUnwrap(image.cropping(to: area))
        var pixel: [UInt8] = [0, 0, 0, 0]
        let context = try XCTUnwrap(
            CGContext(
                data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (CGFloat(pixel[0]) + CGFloat(pixel[1]) + CGFloat(pixel[2])) / (3 * 255)
    }

    // MARK: - Esperas (sin `sleep`)

    private func wait(for format: String, _ arguments: [Any] = [], on element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: format, argumentArray: arguments)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func waitUntil(_ condition: @escaping @MainActor () -> Bool) -> Bool {
        let predicate = NSPredicate { _, _ in MainActor.assumeIsolated { condition() } }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func waitUntilHittable(_ element: XCUIElement) -> Bool {
        wait(for: "exists == true AND hittable == true", on: element)
    }

    private func waitForValue(_ value: String, of element: XCUIElement) -> Bool {
        wait(for: "exists == true AND value == %@", [value], on: element)
    }

    private func waitForLabel(_ label: String, of element: XCUIElement) -> Bool {
        wait(for: "exists == true AND label == %@", [label], on: element)
    }

    private func waitForQuestions(_ ids: [String], in app: XCUIApplication) -> Bool {
        waitUntil { (try? app.snapshot()).map { self.questionIDs(in: $0) } == ids }
    }

    // MARK: - Instantáneas (una sola consulta a la app)

    private func findAll(prefix: String, in snapshot: any XCUIElementSnapshot) -> [any XCUIElementSnapshot] {
        let own: [any XCUIElementSnapshot] = snapshot.identifier.hasPrefix(prefix) ? [snapshot] : []
        return own + snapshot.children.flatMap { findAll(prefix: prefix, in: $0) }
    }

    private func find(_ identifier: String, in snapshot: any XCUIElementSnapshot) -> (any XCUIElementSnapshot)? {
        findAll(prefix: identifier, in: snapshot).first { $0.identifier == identifier }
    }

    /// Las preguntas que se muestran, de arriba abajo.
    private func visibleQuestions(in screen: any XCUIElementSnapshot) -> [any XCUIElementSnapshot] {
        findAll(prefix: ID.questionPrefix, in: screen).sorted { $0.frame.minY < $1.frame.minY }
    }

    private func questionIDs(in screen: any XCUIElementSnapshot) -> [String] {
        visibleQuestions(in: screen).map { String($0.identifier.dropFirst(ID.questionPrefix.count)) }
    }

    private func openQuestions(in screen: any XCUIElementSnapshot) -> [String] {
        visibleQuestions(in: screen).filter { $0.value as? String == open }
            .map { String($0.identifier.dropFirst(ID.questionPrefix.count)) }
    }

    private func answers(in screen: any XCUIElementSnapshot) -> [String] {
        findAll(prefix: ID.answerPrefix, in: screen).sorted { $0.frame.minY < $1.frame.minY }
            .map { String($0.identifier.dropFirst(ID.answerPrefix.count)) }
    }
}
