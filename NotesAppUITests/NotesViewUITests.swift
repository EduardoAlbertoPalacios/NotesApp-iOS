import XCTest

/// Pruebas de UI de la vista de notas, "Cuadrícula" o "Lista" (spec 012, T-22).
///
/// La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de ejemplo, todas sin
/// categoría, y ajustes en un suite propio que se borra al lanzar, así que la vista de partida es
/// "Cuadrícula".
///
/// Fuera de alcance aquí:
/// - Aspecto de la tarjeta de lista (cuatro líneas, etiqueta, imagen), texto grande y VoiceOver real:
///   pruebas unitarias, previews y demo manual (T-25).
/// - Conservar la vista al relanzar y fallo al guardarla: `-UITesting` borra los ajustes en cada
///   arranque; pruebas unitarias y demo manual.
/// - Tocar fuera de la hoja: XCUITest no lo hace de forma fiable (plan 005, Riesgos).
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class NotesViewUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID`, `SettingsAccessibilityID` y `NoteEditorAccessibilityID`
    /// (el target de UI no enlaza `Presentation`).
    private enum ID {
        static let listCounter = "noteList.counter"
        static let searchField = "noteList.searchField"
        static let filterAll = "noteList.filter.all"
        static let filterWork = "noteList.filter.work"
        static let gridOption = "noteList.viewOption.grid"
        static let listOption = "noteList.viewOption.list"
        /// Contenedor de las tarjetas, el mismo en las dos vistas.
        static let container = "noteList.grid"
        static let listCard = "noteList.card"
        static let listError = "noteList.error"
        static let emptyState = "noteList.emptyState"
        static let newNoteButton = "noteList.newNoteButton"
        static let undoBanner = "noteList.undoBanner"
        static let settingsButton = "noteList.settingsButton"

        static let settingsScreen = "settings.screen"
        static let settingsBackButton = "settings.backButton"
        static let notesViewRow = "settings.notesViewRow"
        static let notesViewSheet = "settings.notesViewSheet"
        static let sheetGridOption = "settings.notesViewOption.grid"
        static let sheetListOption = "settings.notesViewOption.list"

        static let editorBackButton = "noteEditor.backButton"
        static let titleField = "noteEditor.titleField"
        static let categoryWork = "noteEditor.category.work"
        static let moreButton = "noteEditor.moreButton"
        static let deleteMenuItem = "noteEditor.menu.delete"
    }

    private let timeout: TimeInterval = 10
    private let minimumTapHeight: CGFloat = 44
    private let usualCounter = "6 notas · un espacio para tus ideas"
    private let notesViewLabel = "Vista de notas, Organiza tu pantalla de inicio"
    /// En el orden de "Mis notas" (spec 001, RF-8).
    private let sampleTitles = [
        "Reunión de equipo",
        "La compra",
        "Ideas sueltas",
        "Escapada",
        "Para leer",
        "Una buena idea",
    ]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Selector de "Mis notas" (RF-1 a RF-4, RF-16, RF-45, RF-46)

    func testGivenFreshLaunchWhenListAppearsThenSelectorShowsGridSelectedBetweenFiltersAndCards() throws {
        let app = launchWithSampleNotes()

        let screen = try app.snapshot()
        let grid = try XCTUnwrap(find(ID.gridOption, in: screen), app.debugDescription)
        let list = try XCTUnwrap(find(ID.listOption, in: screen), app.debugDescription)
        XCTAssertEqual(grid.label, "Cuadrícula")
        XCTAssertEqual(list.label, "Lista")
        XCTAssertTrue(grid.isSelected)
        XCTAssertFalse(list.isSelected)
        XCTAssertLessThan(grid.frame.maxX, list.frame.minX, "\"Cuadrícula\" debería ir antes que \"Lista\".")

        let filter = try XCTUnwrap(find(ID.filterAll, in: screen), app.debugDescription)
        let container = try XCTUnwrap(find(ID.container, in: screen), app.debugDescription)
        for option in [grid, list] {
            XCTAssertGreaterThanOrEqual(option.frame.height, minimumTapHeight, option.label)
            XCTAssertGreaterThanOrEqual(option.frame.width, minimumTapHeight, option.label)
            XCTAssertGreaterThanOrEqual(option.frame.minY, filter.frame.maxY, option.label)
            XCTAssertLessThanOrEqual(option.frame.maxY, container.frame.minY, option.label)
        }
    }

    func testGivenGridWhenTappingListAndThenGridThenCardsSwitchBetweenOneAndTwoColumns() throws {
        let app = launchWithSampleNotes()
        let initial = try waitForCards(columns: 2, in: app)
        XCTAssertEqual(initial.titles.count, sampleTitles.count)

        selectView(ID.listOption, in: app)

        assertSelectedView(ID.listOption, in: try app.snapshot())
        let list = try waitForCards(columns: 1, in: app)
        XCTAssertEqual(list.titles.count, sampleTitles.count)
        XCTAssertEqual(
            list.container.width, initial.container.width, accuracy: 1, "El ancho del contenido no debería cambiar."
        )

        // Tocar la opción marcada no cambia nada (RF-4).
        element(ID.listOption, in: app).tap()
        assertSelectedView(ID.listOption, in: try app.snapshot())
        _ = try waitForCards(columns: 1, in: app)

        selectView(ID.gridOption, in: app)

        assertSelectedView(ID.gridOption, in: try app.snapshot())
        let grid = try waitForCards(columns: 2, in: app)
        XCTAssertEqual(grid.titles.count, sampleTitles.count)
    }

    // MARK: - Orden (RF-33)

    func testGivenSampleNotesWhenSwitchingViewThenOrderIsTheSame() throws {
        let app = launchWithSampleNotes()
        XCTAssertEqual(try waitForCards(columns: 2, in: app).titles, sampleTitles)

        selectView(ID.listOption, in: app)

        XCTAssertEqual(try waitForCards(columns: 1, in: app).titles, sampleTitles)
    }

    // MARK: - "Ajustes" y "Mis notas" coinciden (RF-6, RF-7, RF-11, RF-14, RF-47)

    func testGivenGridWhenChoosingListInSettingsThenRowAndNoteListShowList() throws {
        let app = launchWithSampleNotes()
        openSettings(in: app)
        let row = element(ID.notesViewRow, in: app)
        XCTAssertTrue(waitForValue("Cuadrícula", of: row), app.debugDescription)
        XCTAssertEqual(row.label, notesViewLabel)
        XCTAssertTrue(row.isEnabled)
        openNotesViewSheet(in: app)

        element(ID.sheetListOption, in: app).tap()

        assertSheetClosedAndViewIs("Lista", in: app)
        closeSettings(in: app)
        XCTAssertTrue(waitUntilSelected(element(ID.listOption, in: app)), app.debugDescription)
        assertSelectedView(ID.listOption, in: try app.snapshot())
        _ = try waitForCards(columns: 1, in: app)
    }

    func testGivenListChosenInNoteListWhenOpeningSettingsThenRowShowsList() {
        let app = launchWithSampleNotes()
        selectView(ID.listOption, in: app)

        openSettings(in: app)

        XCTAssertTrue(waitForValue("Lista", of: element(ID.notesViewRow, in: app)), app.debugDescription)
    }

    // MARK: - Hoja "Vista de notas" (RF-8 a RF-13, RF-45, RF-46)

    func testGivenGridWhenOpeningSheetThenGridIsSelectedAndChoosingListClosesItAndMarksList() throws {
        let app = launchWithSampleNotes()
        openSettings(in: app)

        openNotesViewSheet(in: app)

        let sheet = try app.snapshot()
        XCTAssertNotNil(find(ID.notesViewSheet, in: sheet), app.debugDescription)
        let grid = try XCTUnwrap(find(ID.sheetGridOption, in: sheet), app.debugDescription)
        let list = try XCTUnwrap(find(ID.sheetListOption, in: sheet), app.debugDescription)
        XCTAssertEqual(grid.label, "Cuadrícula")
        XCTAssertEqual(list.label, "Lista")
        XCTAssertTrue(grid.isSelected)
        XCTAssertFalse(list.isSelected)
        XCTAssertLessThanOrEqual(grid.frame.maxY, list.frame.minY, "\"Cuadrícula\" debería ir antes que \"Lista\".")
        XCTAssertGreaterThanOrEqual(grid.frame.height, minimumTapHeight)
        XCTAssertGreaterThanOrEqual(list.frame.height, minimumTapHeight)

        element(ID.sheetListOption, in: app).tap()

        assertSheetClosedAndViewIs("Lista", in: app)
        openNotesViewSheet(in: app)
        let reopened = try app.snapshot()
        XCTAssertEqual(find(ID.sheetListOption, in: reopened)?.isSelected, true)
        XCTAssertEqual(find(ID.sheetGridOption, in: reopened)?.isSelected, false)
    }

    func testGivenGridWhenChoosingGridInSheetThenSheetClosesAndRowIsUnchanged() {
        let app = launchWithSampleNotes()
        openSettings(in: app)
        openNotesViewSheet(in: app)

        element(ID.sheetGridOption, in: app).tap()

        assertSheetClosedAndViewIs("Cuadrícula", in: app)
    }

    func testGivenNotesViewSheetWhenSwipingDownThenSheetClosesAndRowIsUnchanged() throws {
        let app = launchWithSampleNotes()
        openSettings(in: app)
        openNotesViewSheet(in: app)

        swipeSheetDown(in: app)

        assertSheetClosedAndViewIs("Cuadrícula", in: app)
        openNotesViewSheet(in: app)
        XCTAssertEqual(find(ID.sheetGridOption, in: try app.snapshot())?.isSelected, true)
    }

    // MARK: - Filtro y búsqueda (RF-34 a RF-36)

    func testGivenWorkFilterWhenSwitchingViewThenFilterIsKept() throws {
        let app = launchWithSampleNotes()
        assignWork(toNoteTitled: "Ideas sueltas", in: app)
        let filter = element(ID.filterWork, in: app)
        XCTAssertTrue(waitUntilHittable(filter), app.debugDescription)
        filter.tap()
        XCTAssertTrue(waitUntilSelected(filter), app.debugDescription)

        for (option, columns) in [(ID.listOption, 1), (ID.gridOption, 2)] {
            selectView(option, in: app)

            XCTAssertEqual(try waitForCards(columns: columns, in: app).titles, ["Ideas sueltas"])
            let screen = try app.snapshot()
            XCTAssertEqual(find(ID.filterWork, in: screen)?.isSelected, true)
            XCTAssertEqual(find(ID.filterAll, in: screen)?.isSelected, false)
            XCTAssertEqual(find(ID.listCounter, in: screen)?.label, "1 nota · un espacio para tus ideas")
        }
    }

    func testGivenActiveSearchWhenSwitchingViewThenTextAndResultsAreKept() throws {
        let app = launchWithSampleNotes()
        let field = element(ID.searchField, in: app)
        XCTAssertTrue(waitUntilHittable(field), app.debugDescription)
        field.tap()
        // "Buscar" del teclado lo cierra: así no tapa las tarjetas ni el selector.
        field.typeText("cafe\n")
        XCTAssertTrue(waitForLabel("2 resultados", of: element(ID.listCounter, in: app)), app.debugDescription)

        for (option, columns) in [(ID.listOption, 1), (ID.gridOption, 2)] {
            selectView(option, in: app)

            XCTAssertEqual(try waitForCards(columns: columns, in: app).titles, ["La compra", "Ideas sueltas"])
            let screen = try app.snapshot()
            XCTAssertEqual(find(ID.searchField, in: screen)?.value as? String, "cafe")
            XCTAssertEqual(find(ID.listCounter, in: screen)?.label, "2 resultados")
        }
    }

    // MARK: - Abrir una nota desde la lista (RF-32)

    func testGivenListWhenTappingCardThenOpensItsNoteAndGoingBackKeepsList() throws {
        let app = launchWithSampleNotes()
        selectView(ID.listOption, in: app)
        _ = try waitForCards(columns: 1, in: app)

        openNote(titled: "Ideas sueltas", in: app)

        XCTAssertEqual(element(ID.titleField, in: app).value as? String, "Ideas sueltas")
        goBackToList(in: app)
        _ = try waitForCards(columns: 1, in: app)
        assertSelectedView(ID.listOption, in: try app.snapshot())
    }

    // MARK: - Etiqueta de VoiceOver (RF-48, RF-49)

    func testGivenNoteWithCategoryWhenSwitchingViewThenOnlyListCardLabelIncludesCategory() {
        let app = launchWithSampleNotes()
        assignWork(toNoteTitled: "Ideas sueltas", in: app)
        let card = card(titled: "Ideas sueltas", in: app)
        let content = "Un café, una libreta y tiempo para crear."
        XCTAssertTrue(card.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(card.label.hasPrefix("Ideas sueltas. \(content)"), "Etiqueta: \(card.label)")
        XCTAssertFalse(card.label.contains("Trabajo"), "Etiqueta: \(card.label)")

        selectView(ID.listOption, in: app)

        XCTAssertTrue(
            wait(for: "label BEGINSWITH %@", ["Ideas sueltas. Trabajo. \(content)"], on: card),
            "Etiqueta: \(card.label)"
        )
        // Las notas sin categoría se leen igual que en la cuadrícula.
        let uncategorized = self.card(titled: "Para leer", in: app).label
        XCTAssertTrue(uncategorized.hasPrefix("Para leer. Hábitos atómicos"), "Etiqueta: \(uncategorized)")
    }

    // MARK: - Selector siempre habilitado (RF-5)

    func testGivenNoNotesWhenTappingListThenSelectorRespondsAndNewNoteIsShownInList() throws {
        let app = launchWithSampleNotes()
        for title in sampleTitles {
            openNote(titled: title, in: app)
            deleteOpenNote(in: app)
        }
        XCTAssertTrue(element(ID.emptyState, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(element(ID.gridOption, in: app).isEnabled)
        XCTAssertTrue(element(ID.listOption, in: app).isEnabled)

        selectView(ID.listOption, in: app)
        let screen = try app.snapshot()
        assertSelectedView(ID.listOption, in: screen)
        XCTAssertNotNil(find(ID.emptyState, in: screen))

        // La vista elegida sin notas se aplica a las que se crean después.
        let newNote = element(ID.newNoteButton, in: app)
        XCTAssertTrue(waitUntilHittable(newNote), app.debugDescription)
        newNote.tap()
        let titleField = element(ID.titleField, in: app)
        XCTAssertTrue(waitUntilHittable(titleField), app.debugDescription)
        titleField.tap()
        titleField.typeText("Primera")
        goBackToList(in: app)
        XCTAssertEqual(try waitForCards(columns: 1, in: app).titles, ["Primera"])
    }

    func testGivenLoadFailureWhenTappingListAndGridThenSelectorResponds() throws {
        let app = launch(extraArguments: ["-UITestingLoadFailure"])
        XCTAssertTrue(element(ID.listError, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        assertSelectedView(ID.gridOption, in: try app.snapshot())
        XCTAssertTrue(element(ID.gridOption, in: app).isEnabled)
        XCTAssertTrue(element(ID.listOption, in: app).isEnabled)

        for option in [ID.listOption, ID.gridOption] {
            selectView(option, in: app)

            let screen = try app.snapshot()
            assertSelectedView(option, in: screen)
            XCTAssertNotNil(find(ID.listError, in: screen))
        }
    }

    // MARK: - Helpers

    private func launch(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments = ["-UITesting"] + extraArguments + ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        return app
    }

    /// Lanza la app y espera las 6 notas de ejemplo.
    private func launchWithSampleNotes(file: StaticString = #filePath, line: UInt = #line) -> XCUIApplication {
        let app = launch()
        XCTAssertTrue(
            waitForLabel(usualCounter, of: element(ID.listCounter, in: app)), app.debugDescription,
            file: file, line: line
        )
        return app
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func card(titled title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: ID.listCard)
            .matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    // MARK: Selector y tarjetas

    /// Toca una opción del selector de "Mis notas" y espera a que quede marcada.
    private func selectView(
        _ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let option = element(identifier, in: app)
        XCTAssertTrue(waitUntilHittable(option), app.debugDescription, file: file, line: line)
        option.tap()
        XCTAssertTrue(
            waitUntilSelected(option), "\(identifier) no quedó marcada.\n\(app.debugDescription)",
            file: file, line: line
        )
    }

    private func assertSelectedView(
        _ identifier: String, in snapshot: any XCUIElementSnapshot, file: StaticString = #filePath, line: UInt = #line
    ) {
        for id in [ID.gridOption, ID.listOption] {
            XCTAssertEqual(find(id, in: snapshot)?.isSelected, id == identifier, id, file: file, line: line)
        }
    }

    private struct CardLayout {
        let container: CGRect
        /// Títulos en el orden de las notas, deducido de la posición de las tarjetas.
        let titles: [String]
    }

    /// Espera a que las tarjetas terminen de colocarse (el cambio de vista se anima) en ese número de
    /// columnas y devuelve su disposición. Cada vuelta es una sola consulta a la app.
    private func waitForCards(
        columns: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) throws -> CardLayout {
        let deadline = Date(timeIntervalSinceNow: timeout)
        var lastFrames = ""
        repeat {
            let screen = try app.snapshot()
            let cards = findAll(ID.listCard, in: screen)
            let container = find(ID.container, in: screen)?.frame ?? .null
            let content = contentFrame(in: screen)
            lastFrames =
                "Contenido: \(content). Contenedor: \(container). "
                + "Tarjetas: \(cards.map { "\($0.label): \($0.frame)" })"
            if let layout = layout(of: cards, container: container, content: content, columns: columns) {
                return layout
            }
        } while Date() < deadline
        XCTFail("Las tarjetas no están en \(columns) columna(s). \(lastFrames)", file: file, line: line)
        throw CardLayoutError.unexpectedLayout
    }

    private enum CardLayoutError: Error {
        case unexpectedLayout
    }

    /// Ancho disponible para las tarjetas, medido con el selector, que ocupa el mismo. El marco del
    /// contenedor no sirve: XCUITest devuelve la unión de sus tarjetas, y con una sola en la cuadrícula
    /// mide una columna.
    private func contentFrame(in snapshot: any XCUIElementSnapshot) -> CGRect {
        guard let grid = find(ID.gridOption, in: snapshot), let list = find(ID.listOption, in: snapshot) else {
            return .null
        }
        let selectorPadding: CGFloat = 4
        return grid.frame.union(list.frame).insetBy(dx: -selectorPadding, dy: -selectorPadding)
    }

    /// `nil` si las tarjetas no llenan el ancho del contenido en ese número de columnas o si se solapan. La nota
    /// *i* va a la columna *i mod n* (spec 001, RF-8).
    private func layout(
        of cards: [any XCUIElementSnapshot], container: CGRect, content: CGRect, columns: Int
    ) -> CardLayout? {
        let spacing: CGFloat = 12
        let tolerance: CGFloat = 1
        guard !cards.isEmpty, !container.isNull, !content.isNull else { return nil }
        let width = (content.width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
        var byColumn = [[any XCUIElementSnapshot]](repeating: [], count: columns)
        for card in cards {
            guard abs(card.frame.width - width) <= tolerance else { return nil }
            let column = Int(((card.frame.minX - content.minX) / (width + spacing)).rounded())
            let columnX = content.minX + CGFloat(column) * (width + spacing)
            guard byColumn.indices.contains(column), abs(card.frame.minX - columnX) <= tolerance else { return nil }
            byColumn[column].append(card)
        }
        for column in byColumn.indices {
            byColumn[column].sort { $0.frame.minY < $1.frame.minY }
            for (upper, lower) in zip(byColumn[column], byColumn[column].dropFirst())
            where lower.frame.minY < upper.frame.maxY {
                return nil
            }
        }
        var ordered: [any XCUIElementSnapshot] = []
        for index in cards.indices {
            let column = byColumn[index % columns]
            guard column.indices.contains(index / columns) else { return nil }
            ordered.append(column[index / columns])
        }
        // La etiqueta empieza por el título, seguido del separador ". ".
        let titles = ordered.map { $0.label.components(separatedBy: ". ").first ?? "" }
        return CardLayout(container: container, titles: titles)
    }

    // MARK: Ajustes

    private func openSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.settingsButton, in: app)
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription, file: file, line: line)
        button.tap()
        XCTAssertTrue(
            element(ID.notesViewRow, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    private func closeSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.settingsBackButton, in: app)
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription, file: file, line: line)
        button.tap()
        XCTAssertTrue(
            element(ID.settingsScreen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    private func openNotesViewSheet(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = element(ID.notesViewRow, in: app)
        XCTAssertTrue(waitUntilHittable(row), app.debugDescription, file: file, line: line)
        row.tap()
        for option in [ID.sheetGridOption, ID.sheetListOption] {
            XCTAssertTrue(
                waitUntilHittable(element(option, in: app)), app.debugDescription, file: file, line: line
            )
        }
    }

    private func assertSheetClosedAndViewIs(
        _ name: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            element(ID.sheetGridOption, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
        XCTAssertFalse(element(ID.sheetListOption, in: app).exists, app.debugDescription, file: file, line: line)
        XCTAssertTrue(
            waitForValue(name, of: element(ID.notesViewRow, in: app)), app.debugDescription, file: file, line: line
        )
    }

    /// Arrastra la hoja hacia abajo desde encima de la primera opción (zona del título) hasta el pie
    /// de la pantalla. La hoja no tiene botón de cerrar.
    private func swipeSheetDown(in app: XCUIApplication) {
        let first = element(ID.sheetGridOption, in: app)
        XCTAssertTrue(waitUntilHittable(first), app.debugDescription)
        let start = first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -0.8))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        start.press(forDuration: 0.1, thenDragTo: end)
    }

    // MARK: Editor

    private func openNote(titled title: String, in app: XCUIApplication) {
        let card = card(titled: title, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: timeout), app.debugDescription)
        tapOnScreen(card, in: app)
        XCTAssertTrue(element(ID.titleField, in: app).waitForExistence(timeout: timeout), app.debugDescription)
    }

    /// Toca la tarjeta cerca de su borde superior, después de desplazar la lista si hace falta: "Nueva
    /// nota" y el aviso "Deshacer" flotan sobre las tarjetas (un toque ahí crearía una nota o desharía
    /// el borrado en lugar de abrir la tarjeta).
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

    /// Asigna "Trabajo" desde el editor (las notas de ejemplo no tienen categoría) y vuelve.
    private func assignWork(toNoteTitled title: String, in app: XCUIApplication) {
        openNote(titled: title, in: app)
        let option = element(ID.categoryWork, in: app)
        XCTAssertTrue(waitUntilHittable(option), app.debugDescription)
        option.tap()
        XCTAssertTrue(waitUntilSelected(option), app.debugDescription)
        goBackToList(in: app)
    }

    /// Elimina la nota abierta desde el menú ⋯ y espera a volver a "Mis notas". La opción se anima y
    /// queda sobre el botón de volver: se espera a que sea tocable y se reintenta una vez (como en
    /// `NoteDeletionUITests`).
    private func deleteOpenNote(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let moreButton = element(ID.moreButton, in: app)
        let deleteItem = element(ID.deleteMenuItem, in: app)
        XCTAssertTrue(waitUntilHittable(moreButton), app.debugDescription, file: file, line: line)
        moreButton.tap()
        if !waitUntilHittable(deleteItem) {
            if deleteItem.exists {
                app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
                _ = deleteItem.waitForNonExistence(timeout: timeout)
            }
            moreButton.tap()
            XCTAssertTrue(waitUntilHittable(deleteItem), app.debugDescription, file: file, line: line)
        }
        deleteItem.tap()
        XCTAssertTrue(
            element(ID.titleField, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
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
