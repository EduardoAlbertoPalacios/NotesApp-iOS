import XCTest

/// Pruebas de UI de la eliminación de notas (spec 003): menú ⋯ del editor, aviso "Nota movida a la
/// papelera" (spec 014) con "Deshacer" en "Mis notas" y estado vacío. La papelera se prueba en
/// `TrashUITests`. La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de ejemplo; solo "Reunión de equipo" está fijada.
///
/// Menú ⋯: es un `Menu` de SwiftUI. Tras tocar `noteEditor.moreButton`, la opción aparece como un
/// botón con el identificador `noteEditor.menu.delete` en el árbol de la app (no hace falta buscarla
/// en `app.collectionViews` ni por texto); se espera con `waitForExistence` porque el menú se anima.
///
/// Fuera de alcance aquí:
/// - Relanzar la app tras eliminar una nota: `-UITesting` usa un almacén en memoria y
///   sin él la app usaría el almacén real del simulador; no hay un modo para relanzar conservando
///   datos (lo mismo que RF-31 de la spec 002 en `NoteEditorUITests`). Lo cubren DataTests.
/// - VoiceOver (RF-13, RF-32) y fallo al deshacer (RF-30, RF-31): pruebas unitarias y demo manual.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class NoteDeletionUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID` y `NoteEditorAccessibilityID` (el target de UI no
    /// enlaza `Presentation`).
    private enum ID {
        static let listCounter = "noteList.counter"
        static let listCard = "noteList.card"
        static let listError = "noteList.error"
        static let newNoteButton = "noteList.newNoteButton"
        static let emptyState = "noteList.emptyState"
        static let undoBanner = "noteList.undoBanner"
        static let undoButton = "noteList.undoButton"
        static let backButton = "noteEditor.backButton"
        static let moreButton = "noteEditor.moreButton"
        static let deleteMenuItem = "noteEditor.menu.delete"
        static let titleField = "noteEditor.titleField"

        static let content = "noteEditor.content"
    }

    private enum LaunchArgument {
        static let uiTesting = "-UITesting"
        static let loadFailure = "-UITestingLoadFailure"
    }

    private let timeout: TimeInterval = 10
    /// El aviso caduca a los 5 s (RF-12); margen para la animación y la lentitud del simulador.
    private let bannerExpiryTimeout: TimeInterval = 8
    private let sampleNoteCount = 6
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

    // MARK: - Menú ⋯ (RF-1 a RF-3)

    func testGivenEditorWhenOpeningMoreMenuThenShowsDeleteAndClosingItKeepsEditorUnchanged() {
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)

        element(ID.moreButton, in: app).tap()
        let deleteItem = element(ID.deleteMenuItem, in: app)
        XCTAssertTrue(deleteItem.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(deleteItem.label, "Eliminar nota")
        XCTAssertEqual(element(ID.moreButton, in: app).label, "Más opciones")

        // Toque fuera del menú, en la zona vacía bajo el contenido.
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()

        XCTAssertTrue(deleteItem.waitForNonExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(element(ID.titleField, in: app).exists)
        XCTAssertEqual(element(ID.titleField, in: app).value as? String, "Ideas sueltas")
        XCTAssertEqual(
            element(ID.content, in: app).value as? String,
            "Un café, una libreta y tiempo para crear."
        )
        XCTAssertFalse(element(ID.listCounter, in: app).exists)
        XCTAssertEqual(app.alerts.count, 0)
    }

    // MARK: - Eliminar y deshacer (RF-4 a RF-6, RF-10, RF-15 a RF-19)

    func testGivenSampleNoteWhenDeletingThenReturnsToListWithoutCardAndShowsBanner() throws {
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)

        deleteOpenNote(in: app, expectingBanner: true)

        // Una sola instantánea: el aviso caduca a los 5 s y cada consulta de XCUITest tarda ~1 s.
        let screen = try app.snapshot()
        let banner = try XCTUnwrap(find(ID.undoBanner, in: screen), app.debugDescription)
        XCTAssertTrue(
            contains(label: "Nota movida a la papelera", in: banner), "Aviso: \(banner.dictionaryRepresentation)"
        )
        XCTAssertEqual(find(ID.undoButton, in: screen)?.label, "Deshacer")
        XCTAssertEqual(find(ID.listCounter, in: screen)?.label, "5 notas · un espacio para tus ideas")
        XCTAssertEqual(findAll(ID.listCard, in: screen).count, sampleNoteCount - 1)
        XCTAssertFalse(findAll(ID.listCard, in: screen).contains { $0.label.hasPrefix("Ideas sueltas") })
        XCTAssertTrue(contains(label: "Mis notas", in: screen))
        XCTAssertFalse(contains(identifier: ID.titleField, in: screen))
    }

    func testGivenDeletedNoteWhenTappingUndoThenCardReturnsInSamePositionAndBannerHides() {
        let app = launch()
        XCTAssertTrue(cards(in: app).firstMatch.waitForExistence(timeout: timeout))
        let title = "Ideas sueltas"
        let before = card(titled: title, in: app)
        let frameBefore = before.frame
        let labelBefore = before.label
        let indexBefore = gridIndex(ofCardTitled: title, in: app)
        XCTAssertNotNil(indexBefore)

        openNote(titled: title, in: app)
        deleteOpenNote(in: app, expectingBanner: true)
        element(ID.undoButton, in: app).tap()

        XCTAssertTrue(waitForNonExistence(of: element(ID.undoBanner, in: app)), app.debugDescription)
        let restored = card(titled: title, in: app)
        XCTAssertTrue(restored.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
        XCTAssertEqual(element(ID.listCounter, in: app).label, "6 notas · un espacio para tus ideas")
        XCTAssertEqual(restored.label, labelBefore)
        XCTAssertEqual(gridIndex(ofCardTitled: title, in: app), indexBefore)
        XCTAssertEqual(restored.frame, frameBefore)
    }

    // MARK: - Caducidad del aviso (RF-12, RF-20; spec 014, RF-11)

    func testGivenBannerWhenWaitingWithoutTouchingThenBannerHidesAndNoteDoesNotReturn() {
        let app = launch()
        openNote(titled: "Escapada", in: app)
        deleteOpenNote(in: app, expectingBanner: true)
        let banner = element(ID.undoBanner, in: app)

        XCTAssertTrue(banner.waitForNonExistence(timeout: bannerExpiryTimeout), app.debugDescription)

        XCTAssertFalse(card(titled: "Escapada", in: app).exists)
        XCTAssertEqual(cards(in: app).count, sampleNoteCount - 1)
        XCTAssertFalse(element(ID.undoButton, in: app).exists)
    }

    func testGivenBannerWhenOpeningAnotherNoteAndGoingBackThenNoBannerAndDeletedNoteStaysGone() {
        let app = launch()
        openNote(titled: "Escapada", in: app)
        deleteOpenNote(in: app, expectingBanner: true)

        openNote(titled: "Para leer", in: app)
        goBackToList(in: app)

        XCTAssertFalse(element(ID.undoBanner, in: app).exists, app.debugDescription)
        XCTAssertFalse(card(titled: "Escapada", in: app).exists)
        XCTAssertEqual(cards(in: app).count, sampleNoteCount - 1)
        XCTAssertEqual(element(ID.listCounter, in: app).label, "5 notas · un espacio para tus ideas")
    }

    // MARK: - Nota nueva (RF-7 a RF-9, RF-17)

    /// XCUITest no garantiza que el menú se toque antes del guardado automático de 1 s; la prueba
    /// elimina lo antes posible y comprueba lo que la spec exige en ambos casos: aviso, la nota no
    /// queda en la lista y "Deshacer" la recupera con lo escrito.
    func testGivenNewNoteWithTextWhenDeletingRightAwayThenUndoRecoversItsText() throws {
        let app = launch()
        openNewNote(in: app)
        let text = "Llamar al dentista"

        type(text, into: element(ID.content, in: app))
        deleteOpenNote(in: app, expectingBanner: true)

        let screen = try app.snapshot()
        XCTAssertEqual(findAll(ID.listCard, in: screen).count, sampleNoteCount)
        XCTAssertFalse(findAll(ID.listCard, in: screen).contains { $0.label.contains(text) })

        element(ID.undoButton, in: app).tap()

        let recovered = card(containing: text, in: app)
        XCTAssertTrue(recovered.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(recovered.label.hasPrefix("Sin título"), "Etiqueta: \(recovered.label)")
        XCTAssertEqual(cards(in: app).count, sampleNoteCount + 1)
        XCTAssertTrue(waitForNonExistence(of: element(ID.undoBanner, in: app)), app.debugDescription)
    }

    func testGivenEmptyNewNoteWhenDeletingThenReturnsToListWithoutBannerOrNewNote() {
        let app = launch()
        openNewNote(in: app)

        deleteOpenNote(in: app, expectingBanner: false)

        XCTAssertFalse(element(ID.undoBanner, in: app).waitForExistence(timeout: 2), app.debugDescription)
        XCTAssertEqual(cards(in: app).count, sampleNoteCount)
        XCTAssertEqual(element(ID.listCounter, in: app).label, "6 notas · un espacio para tus ideas")
        for title in sampleTitles {
            XCTAssertTrue(card(titled: title, in: app).exists, title)
        }
    }

    // MARK: - Estado vacío (RF-24 a RF-26)

    func testGivenAllNotesDeletedWhenListAppearsThenShowsEmptyStateAndUndoRestoresLastNote() throws {
        let app = launch()
        XCTAssertTrue(cards(in: app).firstMatch.waitForExistence(timeout: timeout))

        for remaining in stride(from: sampleNoteCount, to: 0, by: -1) {
            XCTAssertEqual(cards(in: app).count, remaining)
            let first = cards(in: app).firstMatch
            first.tap()
            XCTAssertTrue(element(ID.titleField, in: app).waitForExistence(timeout: timeout), app.debugDescription)
            deleteOpenNote(in: app, expectingBanner: true)
        }

        // Una sola instantánea antes de "Deshacer": el aviso caduca a los 5 s.
        let screen = try app.snapshot()
        let empty = try XCTUnwrap(find(ID.emptyState, in: screen), app.debugDescription)
        XCTAssertTrue(empty.label.contains("Aún no tienes notas."), "Etiqueta: \(empty.label)")
        XCTAssertTrue(empty.label.contains("Crea la primera."), "Etiqueta: \(empty.label)")
        XCTAssertEqual(findAll(ID.listCard, in: screen).count, 0)
        XCTAssertEqual(find(ID.listCounter, in: screen)?.label, "0 notas · un espacio para tus ideas")
        let newNote = try XCTUnwrap(find(ID.newNoteButton, in: screen))
        XCTAssertTrue(screen.frame.contains(newNote.frame), "Marco: \(newNote.frame)")
        XCTAssertNotNil(find(ID.undoButton, in: screen))

        element(ID.undoButton, in: app).tap()
        let emptyState = element(ID.emptyState, in: app)

        XCTAssertTrue(waitForNonExistence(of: emptyState), app.debugDescription)
        XCTAssertTrue(cards(in: app).firstMatch.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(cards(in: app).count, 1)
        XCTAssertEqual(element(ID.listCounter, in: app).label, "1 nota · un espacio para tus ideas")
    }

    // MARK: - Error al eliminar (RF-27 a RF-29)

    func testGivenUnavailableStorageWhenDeletingNewNoteThenShowsAlertAndKeepsEditorText() {
        let app = launch(extraArguments: [LaunchArgument.loadFailure])
        XCTAssertTrue(element(ID.listError, in: app).waitForExistence(timeout: timeout))
        openNewNote(in: app)
        type("Borrador", into: element(ID.titleField, in: app))

        tapDeleteInMoreMenu(in: app)

        let alert = app.alerts["No se pudo eliminar la nota"]
        XCTAssertTrue(alert.waitForExistence(timeout: timeout), app.debugDescription)
        alert.buttons["Aceptar"].tap()

        XCTAssertTrue(waitForNonExistence(of: alert), app.debugDescription)
        XCTAssertTrue(element(ID.titleField, in: app).exists)
        XCTAssertEqual(element(ID.titleField, in: app).value as? String, "Borrador")
        XCTAssertFalse(element(ID.listError, in: app).exists)
        XCTAssertFalse(element(ID.undoBanner, in: app).exists)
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

    /// Índice de la tarjeta en el orden de lectura de la cuadrícula (fila a fila, de izquierda a
    /// derecha). El orden del árbol de accesibilidad no sirve: XCUITest lo ordena por coordenada Y.
    private func gridIndex(ofCardTitled title: String, in app: XCUIApplication) -> Int? {
        let elements: [XCUIElement] = cards(in: app).allElementsBoundByIndex
        let entries: [(label: String, frame: CGRect)] = elements.map { ($0.label, $0.frame) }
        let sorted = entries.sorted { (lhs: (label: String, frame: CGRect), rhs: (label: String, frame: CGRect)) -> Bool in
            let dy: CGFloat = lhs.frame.minY - rhs.frame.minY
            if abs(dy) > 1 { return dy < 0 }
            return lhs.frame.minX < rhs.frame.minX
        }
        return sorted.firstIndex { $0.label.hasPrefix(title) }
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
        XCTAssertTrue(waitForNonExistence(of: element(ID.titleField, in: app)), app.debugDescription)
    }

    /// Abre el menú ⋯ y elige "Eliminar nota" tocando el elemento del menú (nunca una coordenada).
    ///
    /// El menú se anima y su opción queda en la zona de la barra superior, sobre el botón de volver:
    /// si se toca antes de que sea tocable, o el menú ya se ha cerrado, el toque cae en "volver". Por
    /// eso se espera a que la opción exista y sea tocable, y si no lo es se reintenta abrir el menú
    /// una vez.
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
            // El menú no llegó a mostrarse (o se cerró): si quedó a medias, se cierra antes de reintentar.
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

    /// Elimina la nota abierta y espera a volver a "Mis notas". Si se espera el aviso, lo busca
    /// antes que nada: caduca a los 5 s y cada consulta de XCUITest tarda alrededor de 1 s. Solo si
    /// no aparece se diagnostica dónde quedó la app.
    private func deleteOpenNote(
        in app: XCUIApplication,
        expectingBanner: Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        tapDeleteInMoreMenu(in: app, file: file, line: line)
        if expectingBanner {
            guard !element(ID.undoBanner, in: app).waitForExistence(timeout: timeout) else { return }
            XCTFail(bannerMissingReason(in: app), file: file, line: line)
        } else {
            XCTAssertTrue(
                element(ID.listCounter, in: app).waitForExistence(timeout: timeout),
                "Tras \"Eliminar nota\" no se volvió a \"Mis notas\".\n\(app.debugDescription)",
                file: file, line: line
            )
            XCTAssertTrue(
                waitForNonExistence(of: element(ID.titleField, in: app)),
                "Tras \"Eliminar nota\" el editor sigue visible.\n\(app.debugDescription)",
                file: file, line: line
            )
        }
    }

    /// Explica por qué no apareció el aviso "Nota movida a la papelera" según la pantalla en la que quedó la app.
    private func bannerMissingReason(in app: XCUIApplication) -> String {
        let tree = app.debugDescription
        guard let screen = try? app.snapshot() else {
            return "No apareció el aviso \"Nota movida a la papelera\" y no se pudo leer la pantalla.\n\(tree)"
        }
        let inList = contains(identifier: ID.listCounter, in: screen)
        let inEditor = contains(identifier: ID.titleField, in: screen)
        let cardCount = findAll(ID.listCard, in: screen).count
        if inList && !inEditor {
            return "El toque en \"Eliminar nota\" no llegó al menú: la app volvió a \"Mis notas\" sin aviso "
                + "y con \(cardCount) tarjetas (probablemente el toque cayó en \"volver\").\n\(tree)"
        }
        if inEditor {
            return "Tras tocar \"Eliminar nota\" la app sigue en el editor y no apareció el aviso.\n\(tree)"
        }
        return "No apareció el aviso \"Nota movida a la papelera\" tras tocar \"Eliminar nota\".\n\(tree)"
    }

    /// Espera a que el elemento exista y sea tocable (`isHittable`), sin `sleep`.
    private func waitUntilHittable(_ element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "exists == true AND hittable == true")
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

    private func contains(identifier: String, in snapshot: any XCUIElementSnapshot) -> Bool {
        find(identifier, in: snapshot) != nil
    }

    private func contains(label: String, in snapshot: any XCUIElementSnapshot) -> Bool {
        snapshot.label == label || snapshot.children.contains { contains(label: label, in: $0) }
    }

    private func type(_ text: String, into field: XCUIElement) {
        field.tap()
        field.typeText(text)
    }

    private func waitForNonExistence(of element: XCUIElement) -> Bool {
        element.waitForNonExistence(timeout: timeout)
    }
}
