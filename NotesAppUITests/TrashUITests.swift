import XCTest

/// Pruebas de UI de la papelera (spec 014, T-27).
///
/// La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de ejemplo, "Mis notas" en
/// cuadrícula y sin plazo elegido (30 días). Con `-UITestingTrash` la papelera empieza además con
/// "Vencida" (40 días), "Vence mañana" (29 días) y "Reciente" (hoy).
///
/// Cada consulta de XCUITest tarda alrededor de 1 s y los avisos duran 5 s: las comprobaciones se
/// agrupan en una sola instantánea y cada prueba recorre un flujo completo.
///
/// Fuera de alcance aquí:
/// - Fallos al restaurar, eliminar, vaciar o guardar el plazo, y paso del tiempo con la pantalla
///   abierta: pruebas unitarias con fakes y `ManualClock`.
/// - Conservar la papelera y el plazo al relanzar: `-UITesting` empieza siempre de cero; pruebas
///   unitarias y demo manual.
/// - Anuncios de VoiceOver, texto grande y colores: pruebas unitarias, previews y demo manual.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class TrashUITests: XCTestCase {
    /// Copia de `TrashAccessibilityID`, `NoteListAccessibilityID`, `SettingsAccessibilityID` y
    /// `NoteEditorAccessibilityID` (el target de UI no enlaza `Presentation`).
    private enum ID {
        static let trashScreen = "trash.screen"
        static let trashBackButton = "trash.backButton"
        static let retentionButton = "trash.retentionButton"
        static let trashCounter = "trash.counter"
        static let emptyButton = "trash.emptyButton"
        static let trashCard = "trash.card"
        static let trashEmptyState = "trash.emptyState"
        static let trashBanner = "trash.banner"
        static let restoreAction = "trash.action.restore"
        static let deleteAction = "trash.action.delete"
        static let confirmationAccept = "trash.confirmation.accept"
        static let confirmationCancel = "trash.confirmation.cancel"
        static func retentionOption(_ rawValue: String) -> String { "trash.retentionOption.\(rawValue)" }

        static let listCounter = "noteList.counter"
        static let listCard = "noteList.card"
        static let gridOption = "noteList.viewOption.grid"
        static let newNoteButton = "noteList.newNoteButton"
        static let settingsButton = "noteList.settingsButton"
        static let undoBanner = "noteList.undoBanner"
        static let undoButton = "noteList.undoButton"

        static let settingsBackButton = "settings.backButton"
        static let trashRow = "settings.trashRow"

        static let titleField = "noteEditor.titleField"
        static let moreButton = "noteEditor.moreButton"
        static let deleteMenuItem = "noteEditor.menu.delete"
    }

    private let timeout: TimeInterval = 10
    private let usualCounter = "6 notas · un espacio para tus ideas"
    private let counterWithoutOne = "5 notas · un espacio para tus ideas"
    /// Etiquetas de las notas de `-UITestingTrash`, con el plazo de 30 días.
    private let recentLabel = "Reciente. Texto de la nota. Se eliminará en 30 días"
    private let tomorrowLabel = "Vence mañana. Texto de la nota. Se eliminará mañana"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Eliminar y restaurar (RF-1, RF-8, RF-20, RF-21, RF-29, RF-30, RF-32, RF-33)

    func testGivenNoteDeletedInEditorWhenRestoringItFromTrashThenItReturnsToNoteList() throws {
        let app = launch()
        let title = "Ideas sueltas"
        let labelBefore = card(titled: title, in: app).label
        deleteNote(titled: title, in: app)
        openSettings(in: app)
        assertTrashRow("Papelera, 1 nota", in: app)
        openTrash(in: app)

        let trash = try app.snapshot()
        let cards = findAll(ID.trashCard, in: trash)
        XCTAssertEqual(cards.count, 1, "Tarjetas: \(cards.map(\.label))")
        let label = try XCTUnwrap(cards.first).label
        XCTAssertTrue(label.hasPrefix("\(title). Un café, una libreta"), "Etiqueta: \(label)")
        XCTAssertTrue(label.hasSuffix("Se eliminará en 30 días"), "Etiqueta: \(label)")
        XCTAssertEqual(find(ID.trashCounter, in: trash)?.label, "1 nota")

        openActions(ofCardTitled: title, in: app)
        element(ID.restoreAction, in: app).tap()

        XCTAssertTrue(element(ID.trashBanner, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        let restored = try app.snapshot()
        let banner = try XCTUnwrap(find(ID.trashBanner, in: restored), "El aviso ya no está.")
        XCTAssertTrue(contains(label: "Nota restaurada", in: banner), "Aviso: \(banner.dictionaryRepresentation)")
        XCTAssertTrue(element(ID.trashEmptyState, in: app).waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(
            element(ID.trashBanner, in: app).waitForNonExistence(timeout: timeout), "El aviso no se oculta."
        )

        closeTrash(in: app)
        assertTrashRow("Papelera, Vacía", in: app)
        closeSettings(in: app)
        XCTAssertTrue(waitForLabel(usualCounter, of: element(ID.listCounter, in: app)), app.debugDescription)
        XCTAssertEqual(card(titled: title, in: app).label, labelBefore)
    }

    // MARK: - Aviso de "Mis notas" (RF-10 a RF-13)

    func testGivenUndoBannerWhenOpeningSettingsThenBannerHidesAndUndoTakesNoteOutOfTrash() throws {
        let app = launch()
        deleteNote(titled: "Ideas sueltas", in: app)
        let bannerShownAt = Date()
        element(ID.settingsButton, in: app).tap()
        element(ID.settingsBackButton, in: app).tap()
        XCTAssertTrue(waitUntilHittable(element(ID.settingsButton, in: app)), app.debugDescription)
        let list = try app.snapshot()
        // Si se tardara más de 5 s, el aviso podría haber caducado solo y la prueba no diría nada de RF-12.
        print("TrashUITests: vuelta de Ajustes en \(Date().timeIntervalSince(bannerShownAt)) s")
        XCTAssertNil(find(ID.undoBanner, in: list), "El aviso debería ocultarse al abrir Ajustes.")
        XCTAssertEqual(find(ID.listCounter, in: list)?.label, counterWithoutOne)

        deleteNote(titled: "Escapada", in: app)
        let banner = try XCTUnwrap(find(ID.undoBanner, in: try app.snapshot()), "El aviso ya no está.")
        XCTAssertTrue(
            contains(label: "Nota movida a la papelera", in: banner), "Aviso: \(banner.dictionaryRepresentation)"
        )
        element(ID.undoButton, in: app).tap()
        XCTAssertTrue(waitForLabel(counterWithoutOne, of: element(ID.listCounter, in: app)), app.debugDescription)

        openSettings(in: app)
        assertTrashRow("Papelera, 1 nota", in: app)
        openTrash(in: app)
        let labels = findAll(ID.trashCard, in: try app.snapshot()).map(\.label)
        XCTAssertEqual(labels.count, 1, "Tarjetas: \(labels)")
        XCTAssertTrue(labels.first?.hasPrefix("Ideas sueltas") == true, "Tarjetas: \(labels)")
    }

    // MARK: - Lista y eliminar definitivamente (RF-17, RF-22, RF-23, RF-25, RF-26, RF-31, RF-36 a RF-38, RF-65)

    func testGivenTrashedNotesWhenDeletingOneForeverThenOnlyConfirmingRemovesIt() throws {
        let app = launch(withTrash: true)
        XCTAssertTrue(element(ID.gridOption, in: app).isSelected, "\"Mis notas\" debería estar en cuadrícula.")
        openSettings(in: app)
        assertTrashRow("Papelera, 2 notas", in: app)
        openTrash(in: app)

        // "Vencida" no aparece y la eliminada más recientemente va primero.
        try assertTrash([recentLabel, tomorrowLabel], in: app)
        let screen = try app.snapshot()
        let cards = findAll(ID.trashCard, in: screen)
        XCTAssertEqual(cards[0].frame.minX, cards[1].frame.minX, accuracy: 1)
        XCTAssertEqual(cards[0].frame.width, cards[1].frame.width, accuracy: 1)
        XCTAssertLessThan(cards[0].frame.maxY, cards[1].frame.minY)
        let back = try XCTUnwrap(find(ID.trashBackButton, in: screen))
        let retention = try XCTUnwrap(find(ID.retentionButton, in: screen))
        XCTAssertGreaterThan(
            cards[0].frame.width, (retention.frame.maxX - back.frame.minX) * 0.8, "La tarjeta no ocupa todo el ancho."
        )

        // Cerrar la hoja sin elegir no cambia nada.
        openActions(ofCardTitled: "Reciente", in: app)
        swipeSheetDown(from: ID.restoreAction, in: app)
        XCTAssertEqual(app.alerts.count, 0)
        try assertTrash([recentLabel, tomorrowLabel], in: app)

        openActions(ofCardTitled: "Reciente", in: app)
        element(ID.deleteAction, in: app).tap()
        try answerAlert(
            "¿Eliminar definitivamente?", message: "No podrás recuperarla.", confirm: "Eliminar", tapping: "Cancelar",
            in: app)
        try assertTrash([recentLabel, tomorrowLabel], in: app)

        openActions(ofCardTitled: "Reciente", in: app)
        element(ID.deleteAction, in: app).tap()
        try answerAlert(
            "¿Eliminar definitivamente?", message: "No podrás recuperarla.", confirm: "Eliminar", tapping: "Eliminar",
            in: app)
        try assertTrash([tomorrowLabel], in: app)

        closeTrash(in: app)
        assertTrashRow("Papelera, 1 nota", in: app)
    }

    // MARK: - Vaciar (RF-18, RF-27, RF-41 a RF-45, RF-48)

    func testGivenTrashedNotesWhenEmptyingTrashThenOnlyConfirmingRemovesThemAll() throws {
        let app = launch(withTrash: true)
        openSettings(in: app)
        openTrash(in: app)
        let title = "¿Vaciar la papelera?"
        let message = "Se eliminarán definitivamente 2 notas."

        element(ID.emptyButton, in: app).tap()
        try answerAlert(title, message: message, confirm: "Vaciar", tapping: "Cancelar", in: app)
        try assertTrash([recentLabel, tomorrowLabel], in: app)

        element(ID.emptyButton, in: app).tap()
        try answerAlert(title, message: message, confirm: "Vaciar", tapping: "Vaciar", in: app)

        let emptyState = element(ID.trashEmptyState, in: app)
        XCTAssertTrue(emptyState.waitForExistence(timeout: timeout), app.debugDescription)
        let screen = try app.snapshot()
        XCTAssertEqual(find(ID.trashEmptyState, in: screen)?.label, "La papelera está vacía")
        XCTAssertNil(find(ID.emptyButton, in: screen))
        XCTAssertNil(find(ID.trashCounter, in: screen))
        XCTAssertTrue(findAll(ID.trashCard, in: screen).isEmpty)

        // El plazo se puede elegir también con la papelera vacía.
        openRetentionSheet(in: app)
        element(ID.retentionOption("days7"), in: app).tap()
        assertRetention("7 días", in: app)
        XCTAssertEqual(app.alerts.count, 0)

        closeTrash(in: app)
        assertTrashRow("Papelera, Vacía", in: app)
    }

    // MARK: - Plazo (RF-49 a RF-58, RF-69, RF-70)

    func testGivenTrashedNotesWhenChangingRetentionThenOnlyShorteningItAsksAndDeletesExpiredNotes() throws {
        let app = launch(withTrash: true)
        openSettings(in: app)
        openTrash(in: app)
        assertRetention("30 días", in: app)

        openRetentionSheet(in: app)
        let sheet = try app.snapshot()
        XCTAssertTrue(contains(label: "Vaciar automáticamente", in: sheet))
        let options = try ["days7", "days30", "days90", "never"].map {
            try XCTUnwrap(find(ID.retentionOption($0), in: sheet), $0)
        }
        XCTAssertEqual(options.map(\.label), ["7 días", "30 días", "90 días", "Nunca"])
        XCTAssertEqual(options.map(\.isSelected), [false, true, false, false])
        XCTAssertEqual(options.map(\.frame.minY), options.map(\.frame.minY).sorted())
        swipeSheetDown(from: ID.retentionOption("days7"), in: app)
        assertRetention("30 días", in: app)

        // Alargar no afecta a ninguna nota: se aplica sin preguntar.
        openRetentionSheet(in: app)
        element(ID.retentionOption("days90"), in: app).tap()
        assertRetention("90 días", in: app)
        XCTAssertEqual(app.alerts.count, 0)
        let longerLabels = [
            "Reciente. Texto de la nota. Se eliminará en 90 días",
            "Vence mañana. Texto de la nota. Se eliminará en 61 días",
        ]
        try assertTrash(longerLabels, in: app)

        let title = "¿Cambiar el plazo?"
        let message = "1 nota lleva más de 7 días en la papelera y se eliminará definitivamente."
        openRetentionSheet(in: app)
        element(ID.retentionOption("days7"), in: app).tap()
        try answerAlert(title, message: message, confirm: "Eliminar", tapping: "Cancelar", in: app)
        assertRetention("90 días", in: app)
        try assertTrash(longerLabels, in: app)

        openRetentionSheet(in: app)
        element(ID.retentionOption("days7"), in: app).tap()
        try answerAlert(title, message: message, confirm: "Eliminar", tapping: "Eliminar", in: app)
        assertRetention("7 días", in: app)
        try assertTrash(["Reciente. Texto de la nota. Se eliminará en 7 días"], in: app)
    }

    // MARK: - Helpers

    /// Lanza la app y espera las 6 notas de ejemplo.
    private func launch(
        withTrash: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments =
            ["-UITesting"] + (withTrash ? ["-UITestingTrash"] : [])
            + ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        XCTAssertTrue(
            waitForLabel(usualCounter, of: element(ID.listCounter, in: app)), app.debugDescription,
            file: file, line: line
        )
        return app
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func card(
        _ identifier: String = ID.listCard, titled title: String, in app: XCUIApplication
    ) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier)
            .matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    // MARK: Papelera

    /// Espera a que la papelera muestre exactamente esas tarjetas, de arriba abajo, y su contador.
    private func assertTrash(
        _ labels: [String], in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let counter = labels.count == 1 ? "1 nota" : "\(labels.count) notas"
        let deadline = Date(timeIntervalSinceNow: timeout)
        var shown: [String] = []
        var shownCounter: String?
        repeat {
            let screen = try app.snapshot()
            shown = findAll(ID.trashCard, in: screen).sorted { $0.frame.minY < $1.frame.minY }.map(\.label)
            shownCounter = find(ID.trashCounter, in: screen)?.label
            if shown == labels, shownCounter == counter { return }
        } while Date() < deadline
        XCTAssertEqual(shown, labels, file: file, line: line)
        XCTAssertEqual(shownCounter, counter, file: file, line: line)
    }

    private func openActions(
        ofCardTitled title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let card = card(ID.trashCard, titled: title, in: app)
        XCTAssertTrue(waitUntilHittable(card), app.debugDescription, file: file, line: line)
        card.tap()
        let restore = element(ID.restoreAction, in: app)
        let delete = element(ID.deleteAction, in: app)
        XCTAssertTrue(waitUntilHittable(restore), app.debugDescription, file: file, line: line)
        XCTAssertTrue(waitUntilHittable(delete), app.debugDescription, file: file, line: line)
        XCTAssertEqual(restore.label, "Restaurar", file: file, line: line)
        XCTAssertEqual(delete.label, "Eliminar definitivamente", file: file, line: line)
        XCTAssertLessThan(restore.frame.minY, delete.frame.minY, file: file, line: line)
        // El título de la hoja es el de la nota, no toda la etiqueta de la tarjeta.
        XCTAssertTrue(app.staticTexts[title].exists, app.debugDescription, file: file, line: line)
    }

    private func openRetentionSheet(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.retentionButton, in: app)
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription, file: file, line: line)
        button.tap()
        XCTAssertTrue(
            waitUntilHittable(element(ID.retentionOption("never"), in: app)), app.debugDescription,
            file: file, line: line
        )
    }

    /// Espera a que la hoja esté cerrada y el botón del plazo se lea con ese valor.
    private func assertRetention(
        _ name: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            element(ID.retentionOption("never"), in: app).waitForNonExistence(timeout: timeout),
            app.debugDescription, file: file, line: line
        )
        let button = element(ID.retentionButton, in: app)
        XCTAssertTrue(
            wait(for: "exists == true AND value == %@", [name], on: button), app.debugDescription,
            file: file, line: line
        )
        XCTAssertEqual(button.label, "Vaciar automáticamente", file: file, line: line)
    }

    /// Arrastra la hoja hacia abajo desde encima de su primera opción (zona del título) hasta el pie de
    /// la pantalla y espera a que se cierre. La hoja no tiene botón de cerrar.
    private func swipeSheetDown(
        from firstOption: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let first = element(firstOption, in: app)
        let start = first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -0.8))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(
            first.waitForNonExistence(timeout: timeout), app.debugDescription, file: file, line: line
        )
    }

    /// Comprueba el título, el texto y los botones de la confirmación, y toca uno.
    private func answerAlert(
        _ title: String, message: String, confirm: String, tapping button: String, in app: XCUIApplication,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let alert = app.alerts[title]
        XCTAssertTrue(alert.waitForExistence(timeout: timeout), app.debugDescription, file: file, line: line)
        XCTAssertTrue(alert.staticTexts[message].exists, alert.debugDescription, file: file, line: line)
        // Por identificador y con `firstMatch`: la alerta repite cada botón en el árbol de accesibilidad.
        let accept = alert.buttons.matching(identifier: ID.confirmationAccept).firstMatch
        let cancel = alert.buttons.matching(identifier: ID.confirmationCancel).firstMatch
        XCTAssertTrue(accept.exists, alert.debugDescription, file: file, line: line)
        XCTAssertTrue(cancel.exists, alert.debugDescription, file: file, line: line)
        XCTAssertEqual(accept.label, confirm, file: file, line: line)
        XCTAssertEqual(cancel.label, "Cancelar", file: file, line: line)
        (button == confirm ? accept : cancel).tap()
        XCTAssertTrue(
            alert.waitForNonExistence(timeout: timeout), app.debugDescription, file: file, line: line
        )
    }

    // MARK: Navegación

    private func openSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.settingsButton, in: app)
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription, file: file, line: line)
        button.tap()
        XCTAssertTrue(
            element(ID.trashRow, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    private func closeSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.settingsBackButton, in: app)
        if !button.isHittable { app.swipeDown() }
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription, file: file, line: line)
        button.tap()
        XCTAssertTrue(
            button.waitForNonExistence(timeout: timeout), app.debugDescription, file: file, line: line
        )
    }

    /// La fila se lee con su título y su descripción (RF-71).
    private func assertTrashRow(
        _ label: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let row = element(ID.trashRow, in: app)
        XCTAssertTrue(
            waitForLabel(label, of: row), "Etiqueta: \(row.label)", file: file, line: line
        )
        XCTAssertTrue(row.isEnabled, file: file, line: line)
    }

    private func openTrash(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = element(ID.trashRow, in: app)
        if !row.isHittable { app.swipeUp() }
        XCTAssertTrue(waitUntilHittable(row), app.debugDescription, file: file, line: line)
        row.tap()
        XCTAssertTrue(
            waitUntilHittable(element(ID.retentionButton, in: app)), app.debugDescription, file: file, line: line
        )
    }

    /// Vuelve de la papelera y comprueba que se llega a "Ajustes" (RF-21).
    private func closeTrash(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        element(ID.trashBackButton, in: app).tap()
        XCTAssertTrue(
            element(ID.trashScreen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
        XCTAssertTrue(
            element(ID.trashRow, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    // MARK: Editor

    /// Abre la nota, la elimina desde el menú ⋯ y espera el aviso de "Mis notas". La opción del menú se
    /// anima y queda sobre el botón de volver: se espera a que sea tocable y se reintenta una vez (como
    /// en `NoteDeletionUITests`).
    private func deleteNote(
        titled title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let card = card(titled: title, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: timeout), app.debugDescription, file: file, line: line)
        tapOnScreen(card, in: app)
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
            element(ID.undoBanner, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    /// Toca la tarjeta cerca de su borde superior, después de desplazar la lista si hace falta: "Nueva
    /// nota" y el aviso "Deshacer" flotan sobre las tarjetas.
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

    // MARK: - Esperas (sin `sleep`)

    private func wait(for format: String, _ arguments: [Any] = [], on element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: format, argumentArray: arguments)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func waitUntilHittable(_ element: XCUIElement) -> Bool {
        wait(for: "exists == true AND hittable == true", on: element)
    }

    private func waitForLabel(_ label: String, of element: XCUIElement) -> Bool {
        wait(for: "exists == true AND label == %@", [label], on: element)
    }

    // MARK: - Instantáneas (una sola consulta a la app)

    private func findAll(_ identifier: String, in snapshot: any XCUIElementSnapshot) -> [any XCUIElementSnapshot] {
        let own: [any XCUIElementSnapshot] = snapshot.identifier == identifier ? [snapshot] : []
        return own + snapshot.children.flatMap { findAll(identifier, in: $0) }
    }

    private func find(_ identifier: String, in snapshot: any XCUIElementSnapshot) -> (any XCUIElementSnapshot)? {
        findAll(identifier, in: snapshot).first
    }

    private func contains(label: String, in snapshot: any XCUIElementSnapshot) -> Bool {
        snapshot.label == label || snapshot.children.contains { contains(label: label, in: $0) }
    }
}
