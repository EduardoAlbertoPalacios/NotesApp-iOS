import XCTest

/// Pruebas de UI del filtro por categoría de "Mis notas" (spec 009). La app se lanza con `-UITesting`:
/// almacén en memoria con las 6 notas de ejemplo, todas **sin categoría** (decisión de la spec 002),
/// así que cada prueba asigna las categorías que necesita desde el editor.
///
/// Fuera de alcance aquí:
/// - RF-38 / CL-11 (restaurar la búsqueda pero no el filtro tras un cierre): demo manual;
///   `@SceneStorage` no se puede probar de forma fiable con XCUITest.
/// - Anuncios de VoiceOver (RF-48 a RF-50) y texto grande (RF-51): pruebas unitarias, previews y demo.
/// - CL-7 (eliminar la última nota con un filtro activo): requiere eliminar las 6 notas de ejemplo; lo
///   cubren las pruebas del ViewModel.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class NoteCategoryFilterUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID` y `NoteEditorAccessibilityID` (el target de UI no
    /// enlaza `Presentation`).
    private enum ID {
        static let screen = "noteList.screen"
        static let listCounter = "noteList.counter"
        static let listCard = "noteList.card"
        static let listError = "noteList.error"
        static let newNoteButton = "noteList.newNoteButton"
        static let searchField = "noteList.searchField"
        static let noResults = "noteList.noResults"
        static let emptyCategory = "noteList.emptyCategory"
        static let emptyState = "noteList.emptyState"
        static let filterAll = "noteList.filter.all"
        static let filterWork = "noteList.filter.work"
        static let filterPersonal = "noteList.filter.personal"
        static let undoBanner = "noteList.undoBanner"
        static let undoButton = "noteList.undoButton"
        static let backButton = "noteEditor.backButton"
        static let moreButton = "noteEditor.moreButton"
        static let deleteMenuItem = "noteEditor.menu.delete"
        static let titleField = "noteEditor.titleField"
        static let headerCategory = "noteEditor.header.category"
        static let categoryWork = "noteEditor.category.work"
        static let categoryPersonal = "noteEditor.category.personal"
    }

    private enum LaunchArgument {
        static let uiTesting = "-UITesting"
        static let loadFailure = "-UITestingLoadFailure"
    }

    private let timeout: TimeInterval = 10
    private let sampleNoteCount = 6
    private let searchPlaceholder = "Buscar en tus notas"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Categorías vacías al empezar (CL-1, RF-13, RF-17)

    func testGivenSampleNotesWithoutCategoryWhenSelectingWorkAndPersonalThenShowsEmptyMessageAndZeroNotes() throws {
        let app = launchWithSampleNotes()

        selectFilter(ID.filterWork, in: app)

        XCTAssertTrue(waitForLabel(counter(0), of: element(ID.listCounter, in: app)), app.debugDescription)
        var screen = try app.snapshot()
        XCTAssertEqual(find(ID.emptyCategory, in: screen)?.label, "No tienes notas de Trabajo")
        XCTAssertEqual(findAll(ID.listCard, in: screen).count, 0)
        XCTAssertNil(find(ID.emptyState, in: screen))

        selectFilter(ID.filterPersonal, in: app)

        XCTAssertTrue(
            waitForLabel("No tienes notas de Personal", of: element(ID.emptyCategory, in: app)), app.debugDescription
        )
        screen = try app.snapshot()
        XCTAssertEqual(find(ID.listCounter, in: screen)?.label, counter(0))
        XCTAssertEqual(findAll(ID.listCard, in: screen).count, 0)

        selectFilter(ID.filterAll, in: app)

        XCTAssertTrue(
            waitForLabel(counter(sampleNoteCount), of: element(ID.listCounter, in: app)), app.debugDescription
        )
        screen = try app.snapshot()
        XCTAssertNil(find(ID.emptyCategory, in: screen))
        XCTAssertEqual(findAll(ID.listCard, in: screen).count, sampleNoteCount)
    }

    // MARK: - Asignar una categoría (RF-8 a RF-13)

    func testGivenNoteAssignedToWorkWhenSwitchingFiltersThenAppearsInAllAndWorkButNotInPersonal() throws {
        let app = launchWithSampleNotes()
        assign(categoryOption: ID.categoryWork, toNoteTitled: "Ideas sueltas", in: app)

        // "Todas": todas las notas, con o sin categoría.
        XCTAssertTrue(
            waitForLabel(counter(sampleNoteCount), of: element(ID.listCounter, in: app)), app.debugDescription
        )
        var cards = findAll(ID.listCard, in: try app.snapshot())
        XCTAssertEqual(cards.count, sampleNoteCount)
        XCTAssertTrue(cards.contains { $0.label.hasPrefix("Ideas sueltas") }, "Tarjetas: \(cards.map(\.label))")

        selectFilter(ID.filterWork, in: app)

        XCTAssertTrue(waitForLabel(counter(1), of: element(ID.listCounter, in: app)), app.debugDescription)
        var screen = try app.snapshot()
        cards = findAll(ID.listCard, in: screen)
        XCTAssertEqual(cards.count, 1, "Tarjetas: \(cards.map(\.label))")
        XCTAssertTrue(cards.first?.label.hasPrefix("Ideas sueltas") == true, "Tarjetas: \(cards.map(\.label))")
        XCTAssertNil(find(ID.emptyCategory, in: screen))

        selectFilter(ID.filterPersonal, in: app)

        XCTAssertTrue(waitForLabel(counter(0), of: element(ID.listCounter, in: app)), app.debugDescription)
        screen = try app.snapshot()
        XCTAssertEqual(findAll(ID.listCard, in: screen).count, 0)
        XCTAssertEqual(find(ID.emptyCategory, in: screen)?.label, "No tienes notas de Personal")
    }

    // MARK: - Nota nueva desde un filtro (RF-27, CL-5)

    func testGivenPersonalFilterWhenTappingNewNoteThenEditorOpensWithPersonalSelected() {
        let app = launchWithSampleNotes()
        selectFilter(ID.filterPersonal, in: app)

        openNewNote(in: app)

        let personal = element(ID.categoryPersonal, in: app)
        XCTAssertTrue(personal.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(personal.isSelected, "La categoría Personal no está seleccionada.\n\(app.debugDescription)")
        XCTAssertFalse(element(ID.categoryWork, in: app).isSelected)
        XCTAssertEqual(element(ID.headerCategory, in: app).label, "Personal")

        // Sin escribir nada, la nota se descarta al volver (CL-5) y el filtro sigue en "Personal".
        goBackToList(in: app)

        XCTAssertTrue(
            waitForLabel("No tienes notas de Personal", of: element(ID.emptyCategory, in: app)), app.debugDescription
        )
        XCTAssertEqual(element(ID.listCounter, in: app).label, counter(0))
        XCTAssertTrue(element(ID.filterPersonal, in: app).isSelected)
    }

    // MARK: - Cambiar la categoría con un filtro activo (CL-3, RF-33)

    func testGivenWorkFilterWhenChangingNoteToPersonalAndGoingBackThenItDisappearsAndCounterDrops() throws {
        let app = launchWithSampleNotes()
        assign(categoryOption: ID.categoryWork, toNoteTitled: "Ideas sueltas", in: app)
        assign(categoryOption: ID.categoryWork, toNoteTitled: "Escapada", in: app)
        selectFilter(ID.filterWork, in: app)
        XCTAssertTrue(waitForLabel(counter(2), of: element(ID.listCounter, in: app)), app.debugDescription)

        assign(categoryOption: ID.categoryPersonal, toNoteTitled: "Escapada", in: app)

        XCTAssertTrue(waitForLabel(counter(1), of: element(ID.listCounter, in: app)), app.debugDescription)
        var screen = try app.snapshot()
        XCTAssertEqual(find(ID.filterWork, in: screen)?.isSelected, true)
        var cards = findAll(ID.listCard, in: screen)
        XCTAssertEqual(cards.count, 1, "Tarjetas: \(cards.map(\.label))")
        XCTAssertTrue(cards.first?.label.hasPrefix("Ideas sueltas") == true, "Tarjetas: \(cards.map(\.label))")

        selectFilter(ID.filterPersonal, in: app)

        XCTAssertTrue(waitForLabel(counter(1), of: element(ID.listCounter, in: app)), app.debugDescription)
        screen = try app.snapshot()
        cards = findAll(ID.listCard, in: screen)
        XCTAssertEqual(cards.count, 1, "Tarjetas: \(cards.map(\.label))")
        XCTAssertTrue(cards.first?.label.hasPrefix("Escapada") == true, "Tarjetas: \(cards.map(\.label))")
    }

    // MARK: - Búsqueda con filtro (CL-8, CL-10, RF-20 a RF-25)

    func testGivenActiveSearchWhenSwitchingFiltersThenTextIsKeptAndResultsFollowLastFilter() throws {
        let app = launchWithSampleNotes()
        assign(categoryOption: ID.categoryWork, toNoteTitled: "Reunión de equipo", in: app)
        search("reunion", in: app)
        XCTAssertTrue(waitForLabel(results(1), of: element(ID.listCounter, in: app)), app.debugDescription)

        // "Personal" no tiene la nota: sin resultados y con el mensaje de búsqueda (CL-8).
        selectFilter(ID.filterPersonal, in: app)

        XCTAssertTrue(waitForLabel(results(0), of: element(ID.listCounter, in: app)), app.debugDescription)
        var screen = try app.snapshot()
        XCTAssertEqual(searchValue(in: screen), "reunion")
        XCTAssertEqual(find(ID.noResults, in: screen)?.label, "No hay notas que coincidan con «reunion»")
        XCTAssertNil(find(ID.emptyCategory, in: screen))
        XCTAssertEqual(findAll(ID.listCard, in: screen).count, 0)

        // Cambios seguidos: el texto no cambia y los resultados son los del último filtro (CL-10).
        selectFilter(ID.filterAll, in: app)
        selectFilter(ID.filterWork, in: app)

        XCTAssertTrue(waitForLabel(results(1), of: element(ID.listCounter, in: app)), app.debugDescription)
        screen = try app.snapshot()
        XCTAssertEqual(searchValue(in: screen), "reunion")
        XCTAssertEqual(find(ID.filterWork, in: screen)?.isSelected, true)
        XCTAssertNil(find(ID.noResults, in: screen))
        let cards = findAll(ID.listCard, in: screen)
        XCTAssertEqual(cards.count, 1, "Tarjetas: \(cards.map(\.label))")
        XCTAssertTrue(cards.first?.label.hasPrefix("Reunión de equipo") == true, "Tarjetas: \(cards.map(\.label))")
    }

    // MARK: - Eliminar y deshacer con filtro (CL-6, RF-35, RF-36)

    func testGivenWorkFilterWhenDeletingItsOnlyNoteAndTappingUndoThenEmptyMessageShowsAndNoteReturns() throws {
        let app = launchWithSampleNotes()
        assign(categoryOption: ID.categoryWork, toNoteTitled: "Escapada", in: app)
        selectFilter(ID.filterWork, in: app)
        XCTAssertTrue(waitForLabel(counter(1), of: element(ID.listCounter, in: app)), app.debugDescription)
        openNote(titled: "Escapada", in: app)

        tapDeleteInMoreMenu(in: app)
        // El aviso caduca a los 5 s y cada consulta de XCUITest tarda ~1 s: se espera "Deshacer", se toma
        // una sola instantánea y se toca enseguida.
        let undoButton = element(ID.undoButton, in: app)
        XCTAssertTrue(undoButton.waitForExistence(timeout: timeout), app.debugDescription)
        let afterDelete = try app.snapshot()
        undoButton.tap()

        XCTAssertEqual(find(ID.emptyCategory, in: afterDelete)?.label, "No tienes notas de Trabajo")
        XCTAssertEqual(find(ID.listCounter, in: afterDelete)?.label, counter(0))
        XCTAssertEqual(findAll(ID.listCard, in: afterDelete).count, 0)
        XCTAssertEqual(find(ID.filterWork, in: afterDelete)?.isSelected, true)
        XCTAssertTrue(element(ID.undoBanner, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(waitForLabel(counter(1), of: element(ID.listCounter, in: app)), app.debugDescription)
        let restored = try app.snapshot()
        XCTAssertNil(find(ID.emptyCategory, in: restored))
        XCTAssertEqual(find(ID.filterWork, in: restored)?.isSelected, true)
        let cards = findAll(ID.listCard, in: restored)
        XCTAssertEqual(cards.count, 1, "Tarjetas: \(cards.map(\.label))")
        XCTAssertTrue(cards.first?.label.hasPrefix("Escapada") == true, "Tarjetas: \(cards.map(\.label))")
    }

    // MARK: - Rasgo "seleccionado" (RF-2, RF-5, RF-45, RF-46)

    func testGivenFiltersWhenTappingEachOneThenOnlyTheTappedOneHasSelectedTrait() throws {
        let app = launchWithSampleNotes()
        var screen = try app.snapshot()
        XCTAssertEqual(find(ID.filterAll, in: screen)?.label, "Todas")
        XCTAssertEqual(find(ID.filterWork, in: screen)?.label, "Trabajo")
        XCTAssertEqual(find(ID.filterPersonal, in: screen)?.label, "Personal")
        assertSelectedFilter(ID.filterAll, in: screen)

        selectFilter(ID.filterWork, in: app)
        assertSelectedFilter(ID.filterWork, in: try app.snapshot())

        selectFilter(ID.filterPersonal, in: app)
        assertSelectedFilter(ID.filterPersonal, in: try app.snapshot())

        // Tocar el filtro ya seleccionado no cambia nada (CL-15).
        element(ID.filterPersonal, in: app).tap()
        screen = try app.snapshot()
        assertSelectedFilter(ID.filterPersonal, in: screen)
        XCTAssertEqual(find(ID.emptyCategory, in: screen)?.label, "No tienes notas de Personal")

        selectFilter(ID.filterAll, in: app)
        assertSelectedFilter(ID.filterAll, in: try app.snapshot())
    }

    // MARK: - Filtros deshabilitados (CL-13, RF-40, RF-41, RF-47)

    func testGivenUnavailableStorageWhenScreenAppearsThenFiltersAreDisabledWithAllSelected() throws {
        let app = launch(extraArguments: [LaunchArgument.loadFailure])
        XCTAssertTrue(element(ID.listError, in: app).waitForExistence(timeout: timeout), app.debugDescription)

        for id in [ID.filterAll, ID.filterWork, ID.filterPersonal] {
            let chip = element(id, in: app)
            XCTAssertTrue(chip.exists, "\(id)\n\(app.debugDescription)")
            XCTAssertFalse(chip.isEnabled, id)
        }
        assertSelectedFilter(ID.filterAll, in: try app.snapshot())

        // Tocar un filtro deshabilitado no lo selecciona.
        element(ID.filterWork, in: app).tap()

        let screen = try app.snapshot()
        assertSelectedFilter(ID.filterAll, in: screen)
        XCTAssertNotNil(find(ID.listError, in: screen))
        XCTAssertNil(find(ID.emptyCategory, in: screen))
    }

    // MARK: - Volver arriba al cambiar de filtro (CL-14, RF-44)

    /// Con las 6 notas de ejemplo, la cuadrícula de una categoría nunca es más alta que la pantalla, así
    /// que la prueba no distingue entre "volver arriba" y que el desplazamiento se ajuste solo al
    /// encoger el contenido; comprueba el resultado que ve el usuario: tras cambiar de filtro desde el
    /// final de la cuadrícula, la cabecera vuelve a su sitio.
    func testGivenGridScrolledToBottomWhenSwitchingFilterThenListIsBackAtTop() {
        let app = launchWithSampleNotes()
        assign(categoryOption: ID.categoryWork, toNoteTitled: "Ideas sueltas", in: app)
        let counterElement = element(ID.listCounter, in: app)
        XCTAssertTrue(waitUntilHittable(counterElement), app.debugDescription)
        let counterFrameAtTop = counterElement.frame
        let window = app.windows.firstMatch.frame

        // Al final de la cuadrícula: la última tarjeta se ve entera y la cabecera queda fuera.
        let lastCard = card(titled: "Una buena idea", in: app)
        var swipes = 0
        while !window.contains(lastCard.frame), swipes < 5 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(window.contains(lastCard.frame), "Marco: \(lastCard.frame)")
        XCTAssertFalse(window.contains(counterElement.frame), "La cabecera sigue visible: \(counterElement.frame)")

        // El usuario sube lo justo para ver los filtros, sin llegar a la cabecera.
        let workChip = element(ID.filterWork, in: app)
        let screenArea = element(ID.screen, in: app)
        var drags = 0
        while !(window.contains(workChip.frame) && workChip.isHittable), drags < 8 {
            let start = screenArea.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            let end = screenArea.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
            start.press(forDuration: 0.05, thenDragTo: end)
            drags += 1
        }
        XCTAssertTrue(workChip.isHittable, "El filtro no llegó a verse.\n\(app.debugDescription)")
        XCTAssertLessThan(
            counterElement.frame.minY, counterFrameAtTop.minY - 1,
            "La lista no estaba desplazada antes de cambiar de filtro: \(counterElement.frame)"
        )

        workChip.tap()

        XCTAssertTrue(waitForLabel(counter(1), of: counterElement), app.debugDescription)
        XCTAssertTrue(waitUntilHittable(counterElement), app.debugDescription)
        XCTAssertEqual(counterElement.frame.minY, counterFrameAtTop.minY, accuracy: 1)
        XCTAssertTrue(card(titled: "Ideas sueltas", in: app).isHittable)
    }

    // MARK: - Helpers

    private func launch(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments = [LaunchArgument.uiTesting] + extraArguments
            + ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        return app
    }

    /// Lanza la app y espera las 6 notas de ejemplo con "Todas" seleccionado.
    private func launchWithSampleNotes(file: StaticString = #filePath, line: UInt = #line) -> XCUIApplication {
        let app = launch()
        XCTAssertTrue(
            waitForLabel(counter(sampleNoteCount), of: element(ID.listCounter, in: app)),
            "El contador no es el habitual al lanzar.\n\(app.debugDescription)",
            file: file, line: line
        )
        return app
    }

    /// "1 nota · un espacio para tus ideas" / "6 notas · …".
    private func counter(_ count: Int) -> String {
        "\(count) \(count == 1 ? "nota" : "notas") · un espacio para tus ideas"
    }

    /// "1 resultado" / "0 resultados".
    private func results(_ count: Int) -> String {
        "\(count) \(count == 1 ? "resultado" : "resultados")"
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func card(titled title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: ID.listCard)
            .matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    /// Toca un filtro y espera a que tenga el rasgo "seleccionado".
    private func selectFilter(
        _ identifier: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let chip = element(identifier, in: app)
        XCTAssertTrue(waitUntilHittable(chip), "\(identifier)\n\(app.debugDescription)", file: file, line: line)
        chip.tap()
        let predicate = NSPredicate(format: "selected == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: chip)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation], timeout: timeout), .completed,
            "\(identifier) no quedó seleccionado.\n\(app.debugDescription)", file: file, line: line
        )
    }

    private func assertSelectedFilter(
        _ identifier: String,
        in snapshot: any XCUIElementSnapshot,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        for id in [ID.filterAll, ID.filterWork, ID.filterPersonal] {
            XCTAssertEqual(find(id, in: snapshot)?.isSelected, id == identifier, id, file: file, line: line)
        }
    }

    /// Abre la nota, elige la categoría en el editor y vuelve a "Mis notas" (las notas de ejemplo no
    /// tienen categoría).
    private func assign(
        categoryOption: String,
        toNoteTitled title: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        openNote(titled: title, in: app)
        let option = element(categoryOption, in: app)
        XCTAssertTrue(waitUntilHittable(option), app.debugDescription, file: file, line: line)
        option.tap()
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == true"), object: option)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation], timeout: timeout), .completed,
            "La categoría no quedó seleccionada en el editor.\n\(app.debugDescription)", file: file, line: line
        )
        goBackToList(in: app)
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
        element(ID.backButton, in: app).tap()
        XCTAssertTrue(element(ID.listCounter, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(element(ID.titleField, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)
    }

    private func search(_ text: String, in app: XCUIApplication) {
        let field = element(ID.searchField, in: app)
        XCTAssertTrue(waitUntilHittable(field), app.debugDescription)
        field.tap()
        field.typeText(text)
    }

    /// Un `TextField` vacío expone como valor su texto de ayuda (o nada).
    private func searchValue(in snapshot: any XCUIElementSnapshot) -> String? {
        let value = find(ID.searchField, in: snapshot)?.value as? String
        return value == searchPlaceholder ? "" : value
    }

    /// Abre el menú ⋯ y elige "Eliminar nota" (como en `NoteDeletionUITests`): se espera a que la
    /// opción sea tocable y se reintenta una vez.
    private func tapDeleteInMoreMenu(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let moreButton = element(ID.moreButton, in: app)
        let deleteItem = element(ID.deleteMenuItem, in: app)
        let maxAttempts = 2
        for attempt in 1...maxAttempts {
            XCTAssertTrue(
                waitUntilHittable(moreButton),
                "El botón ⋯ no es tocable (intento \(attempt)).\n\(app.debugDescription)",
                file: file, line: line
            )
            moreButton.tap()
            if waitUntilHittable(deleteItem) {
                deleteItem.tap()
                return
            }
            if deleteItem.exists {
                app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
                _ = deleteItem.waitForNonExistence(timeout: timeout)
            }
        }
        XCTFail(
            "La opción \"Eliminar nota\" del menú ⋯ no apareció tocable tras \(maxAttempts) intentos.\n"
                + app.debugDescription,
            file: file, line: line
        )
    }

    /// Espera a que el elemento exista y sea tocable (`isHittable`), sin `sleep`.
    private func waitUntilHittable(_ element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "exists == true AND hittable == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Espera a que el elemento exista con esa etiqueta, sin `sleep`.
    private func waitForLabel(_ label: String, of element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "exists == true AND label == %@", label)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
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
