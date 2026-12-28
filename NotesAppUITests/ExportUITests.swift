import XCTest

/// Pruebas de UI de "Exportar notas" (spec 015, T-23): abrir la pantalla desde "Ajustes", elegir notas y
/// guardar con el selector de archivos del sistema.
///
/// La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de ejemplo.
///
/// El selector es del sistema: se reconoce por su botón "Guardar" y se cierra deslizando, porque el nombre
/// del botón de cerrar cambia ("Cancelar" o "Cerrar"). La única prueba que guarda deja en cada ejecución
/// un `NotesAppUITests-<segundos>.zip` (unos 64 KB) en la última carpeta usada del simulador.
///
/// Fuera de alcance aquí:
/// - Contenido y nombres de los archivos, fallos al exportar, cancelar durante la preparación e imágenes
///   omitidas: pruebas unitarias (con 6 notas la preparación dura demasiado poco para tocar nada).
/// - Pantalla sin notas (RF-4) y nota "Sin título" (RF-8): pruebas del ViewModel y previews.
/// - Anuncios de VoiceOver, texto grande y colores: pruebas unitarias, previews y demo manual.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class ExportUITests: XCTestCase {
    /// Copia de `ExportAccessibilityID`, `SettingsAccessibilityID`, `NoteListAccessibilityID` y
    /// `NoteEditorAccessibilityID` (el target de UI no enlaza `Presentation`).
    private enum ID {
        static let exportScreen = "export.screen"
        static let exportBackButton = "export.backButton"
        static let counter = "export.counter"
        static let toggleAllButton = "export.toggleAllButton"
        static let row = "export.row"
        static let exportButton = "export.exportButton"
        static let error = "export.error"
        static let failureBanner = "export.failureBanner"

        static let exportRow = "settings.exportRow"
        static let exportBanner = "settings.exportBanner"

        static let listCard = "noteList.card"
        static let newNoteButton = "noteList.newNoteButton"
        static let settingsButton = "noteList.settingsButton"
        static let undoBanner = "noteList.undoBanner"

        static let moreButton = "noteEditor.moreButton"
        static let deleteMenuItem = "noteEditor.menu.delete"
    }

    private let timeout: TimeInterval = 10
    /// Preparar el archivo y abrir el selector del sistema tarda más que un cambio de pantalla.
    private let pickerTimeout: TimeInterval = 30
    /// Orden de "Mis notas" con el filtro "Todas": la fijada primero.
    private let sampleTitles = [
        "Reunión de equipo", "La compra", "Ideas sueltas", "Escapada", "Para leer", "Una buena idea",
    ]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Abrir y volver (RF-1 a RF-3, RF-6, RF-8, RF-9, RF-14, RF-15)

    func testGivenSettingsWhenOpeningExportThenListsNotesInOrderUnselectedAndBackReturnsToSettings() throws {
        let app = launch()
        openSettings(in: app)
        XCTAssertTrue(element(ID.exportRow, in: app).isEnabled)

        openExport(in: app)

        XCTAssertEqual(rowTitles(in: try app.snapshot()), sampleTitles)
        try assertSelection([], counter: "0 seleccionadas", toggle: "Seleccionar todas", in: app)

        closeExport(in: app)
        XCTAssertFalse(element(ID.exportBanner, in: app).exists)
    }

    // MARK: - Papelera (RF-7)

    func testGivenDeletedNoteWhenOpeningExportThenItIsNotListed() throws {
        let app = launch()
        deleteNote(titled: "Ideas sueltas", in: app)
        openSettings(in: app)

        openExport(in: app)

        XCTAssertEqual(rowTitles(in: try app.snapshot()), sampleTitles.filter { $0 != "Ideas sueltas" })
    }

    // MARK: - Selección (RF-10 a RF-15, RF-63 a RF-65)

    func testGivenExportWhenSelectingOneAllAndNoneThenCounterAndButtonsFollow() throws {
        let app = launch()
        openSettings(in: app)
        openExport(in: app)

        tapRow("La compra", in: app)
        try assertSelection(["La compra"], counter: "1 seleccionada", toggle: "Seleccionar todas", in: app)

        tapRow("La compra", in: app)
        try assertSelection([], counter: "0 seleccionadas", toggle: "Seleccionar todas", in: app)

        element(ID.toggleAllButton, in: app).tap()
        try assertSelection(sampleTitles, counter: "6 seleccionadas", toggle: "Quitar selección", in: app)

        tapRow("Escapada", in: app)
        try assertSelection(
            sampleTitles.filter { $0 != "Escapada" }, counter: "5 seleccionadas", toggle: "Seleccionar todas",
            in: app
        )

        tapRow("Escapada", in: app)
        try assertSelection(sampleTitles, counter: "6 seleccionadas", toggle: "Quitar selección", in: app)

        element(ID.toggleAllButton, in: app).tap()
        try assertSelection([], counter: "0 seleccionadas", toggle: "Seleccionar todas", in: app)
    }

    // MARK: - Volver a entrar (RF-3, RF-9, CL-19)

    func testGivenSelectedNotesWhenLeavingAndReopeningExportThenNothingIsSelected() throws {
        let app = launch()
        openSettings(in: app)
        openExport(in: app)
        tapRow("La compra", in: app)
        tapRow("Ideas sueltas", in: app)
        try assertSelection(
            ["La compra", "Ideas sueltas"], counter: "2 seleccionadas", toggle: "Seleccionar todas", in: app
        )

        closeExport(in: app)
        openExport(in: app)

        try assertSelection([], counter: "0 seleccionadas", toggle: "Seleccionar todas", in: app)
    }

    // MARK: - Selector del sistema (RF-17, RF-26, RF-30 a RF-32)

    func testGivenSelectedNotesWhenClosingFilePickerThenSelectionIsKept() throws {
        let app = launch()
        openSettings(in: app)
        openExport(in: app)
        tapRow("La compra", in: app)
        tapRow("Ideas sueltas", in: app)
        element(ID.exportButton, in: app).tap()
        waitForFilePicker(in: app)

        swipeFilePickerDown(in: app)

        XCTAssertTrue(waitUntilHittable(element(ID.exportButton, in: app)), app.debugDescription)
        try assertSelection(
            ["La compra", "Ideas sueltas"], counter: "2 seleccionadas", toggle: "Seleccionar todas", in: app
        )
        XCTAssertFalse(element(ID.failureBanner, in: app).exists, "Cerrar el selector no es un fallo.")
    }

    func testGivenAllNotesWhenSavingFileThenSettingsShowsBannerAndNextExportStartsUnselected() throws {
        let app = launch()
        openSettings(in: app)
        openExport(in: app)
        element(ID.toggleAllButton, in: app).tap()
        element(ID.exportButton, in: app).tap()
        waitForFilePicker(in: app)

        try saveFile(in: app)

        // El aviso dura 5 s: se lee todo de una sola instantánea.
        let settings = try app.snapshot()
        let banner = try XCTUnwrap(find(ID.exportBanner, in: settings), "El aviso ya no está.")
        XCTAssertTrue(contains(label: "6 notas exportadas", in: banner), "Aviso: \(banner.dictionaryRepresentation)")
        XCTAssertNotNil(find(ID.exportRow, in: settings), "Debería haber vuelto a \"Ajustes\".")
        XCTAssertTrue(
            element(ID.exportBanner, in: app).waitForNonExistence(timeout: timeout), "El aviso no se oculta."
        )
        XCTAssertFalse(element(ID.exportScreen, in: app).exists, app.debugDescription)

        openExport(in: app)
        try assertSelection([], counter: "0 seleccionadas", toggle: "Seleccionar todas", in: app)
    }

    // MARK: - Error de carga (RF-5, RF-16)

    func testGivenUnavailableStorageWhenOpeningExportThenShowsErrorWithoutListControls() throws {
        let app = launch(extraArguments: ["-UITestingLoadFailure"])
        openSettings(in: app)

        openExport(in: app, waitingFor: ID.error)

        let screen = try app.snapshot()
        XCTAssertEqual(find(ID.error, in: screen)?.label, "No se pudieron cargar las notas")
        for identifier in [ID.counter, ID.toggleAllButton, ID.exportButton, ID.row] {
            XCTAssertNil(find(identifier, in: screen), "\(identifier) no debería mostrarse (RF-16).")
        }
    }

    // MARK: - Helpers

    private func launch(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments =
            ["-UITesting"] + extraArguments + ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        return app
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func card(titled title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: ID.listCard)
            .matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    private func row(titled title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: ID.row)
            .matching(NSPredicate(format: "label == %@", title)).firstMatch
    }

    private func tapRow(
        _ title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let row = row(titled: title, in: app)
        XCTAssertTrue(waitUntilHittable(row), app.debugDescription, file: file, line: line)
        row.tap()
    }

    /// Títulos de las filas, de arriba abajo.
    private func rowTitles(in snapshot: any XCUIElementSnapshot) -> [String] {
        findAll(ID.row, in: snapshot).sorted { $0.frame.minY < $1.frame.minY }.map(\.label)
    }

    /// Espera al contador y comprueba en una sola instantánea las filas seleccionadas y los dos botones.
    private func assertSelection(
        _ titles: [String], counter: String, toggle: String, in app: XCUIApplication,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        XCTAssertTrue(
            waitForLabel(counter, of: element(ID.counter, in: app)), app.debugDescription, file: file, line: line
        )
        let screen = try app.snapshot()
        let selected = findAll(ID.row, in: screen).filter(\.isSelected).map(\.label)
        XCTAssertEqual(Set(selected), Set(titles), file: file, line: line)
        XCTAssertEqual(find(ID.toggleAllButton, in: screen)?.label, toggle, file: file, line: line)
        let export = try XCTUnwrap(find(ID.exportButton, in: screen), "Falta \"Exportar\"", file: file, line: line)
        XCTAssertEqual(export.label, "Exportar", file: file, line: line)
        XCTAssertEqual(export.isEnabled, !titles.isEmpty, "\"Exportar\" habilitado", file: file, line: line)
    }

    // MARK: Navegación

    private func openSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.settingsButton, in: app)
        XCTAssertTrue(waitUntilHittable(button), app.debugDescription, file: file, line: line)
        button.tap()
        XCTAssertTrue(
            element(ID.exportRow, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    private func openExport(
        in app: XCUIApplication, waitingFor identifier: String = ID.counter,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let row = element(ID.exportRow, in: app)
        if !row.isHittable { app.swipeUp() }
        XCTAssertTrue(waitUntilHittable(row), app.debugDescription, file: file, line: line)
        row.tap()
        XCTAssertTrue(
            waitUntilHittable(element(identifier, in: app)), app.debugDescription, file: file, line: line
        )
    }

    /// Vuelve de "Exportar notas" y comprueba que se llega a "Ajustes" (RF-3).
    private func closeExport(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        element(ID.exportBackButton, in: app).tap()
        XCTAssertTrue(
            element(ID.exportScreen, in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
        XCTAssertTrue(
            element(ID.exportRow, in: app).waitForExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    // MARK: Selector de archivos del sistema

    private func pickerSaveButton(in app: XCUIApplication) -> XCUIElement {
        app.buttons["Guardar"].firstMatch
    }

    /// Espera a que el selector esté abierto y quieto: un toque en "Guardar" durante su animación se pierde.
    private func waitForFilePicker(
        in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let save = pickerSaveButton(in: app)
        XCTAssertTrue(
            wait(for: "exists == true AND hittable == true AND enabled == true", on: save, timeout: pickerTimeout),
            app.debugDescription, file: file, line: line
        )
        waitUntilStill(save, file: file, line: line)
    }

    /// Espera a que el elemento deje de moverse: un toque durante una animación se pierde o cae en otro sitio.
    private func waitUntilStill(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        var lastFrame = CGRect.null
        let isStill = NSPredicate { _, _ in
            let frame = element.frame
            defer { lastFrame = frame }
            return frame == lastFrame
        }
        let expectation = XCTNSPredicateExpectation(predicate: isStill, object: nil)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation], timeout: timeout), .completed, "\(element) no deja de moverse.",
            file: file, line: line
        )
    }

    private func swipeFilePickerDown(
        in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let window = app.windows.firstMatch
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(
            pickerSaveButton(in: app).waitForNonExistence(timeout: timeout), app.debugDescription,
            file: file, line: line
        )
    }

    /// Cambia el nombre propuesto por uno único. El campo no sale siempre: si no está, queda el propuesto.
    private func renameFile(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let field = app.textFields["DOCPicker.filenameTextField"].firstMatch
        guard field.exists else { return }
        let name = "NotesAppUITests-\(Int(Date().timeIntervalSince1970))"
        field.tap()
        let deletions = (field.value as? String ?? "").count + 2
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: deletions) + name)
        XCTAssertEqual(field.value as? String, name, file: file, line: line)
        waitForFilePicker(in: app, file: file, line: line)
    }

    /// Guarda con un nombre único y espera el aviso de "Ajustes".
    ///
    /// Nunca responde "Reemplazar" ni "Conservar ambos": en el simulador (iOS 27.1) las dos pueden hacer
    /// perder un archivo que ya estaba, y podría ser del usuario. Si el sistema pregunta (solo si no se pudo
    /// cambiar el nombre), pulsa "Detener" y se salta la prueba. La alerta es de SpringBoard, no de la app.
    private func saveFile(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws {
        renameFile(in: app, file: file, line: line)
        pickerSaveButton(in: app).tap()
        let banner = element(ID.exportBanner, in: app)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let stop = springboard.alerts["Reemplazar ítem existente"].buttons["Detener"].firstMatch
        let deadline = Date().addingTimeInterval(pickerTimeout)
        while Date() < deadline {
            if banner.waitForExistence(timeout: 1) { return }
            if stop.exists {
                waitUntilStill(stop, file: file, line: line)
                stop.tap()
                throw XCTSkip("Ya existe un archivo con el nombre propuesto y no se pudo cambiar: no se toca.")
            }
        }
        XCTFail("No salió el aviso de \"Ajustes\".\n\(app.debugDescription)", file: file, line: line)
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

    private func wait(
        for format: String, _ arguments: [Any] = [], on element: XCUIElement, timeout: TimeInterval = 10
    ) -> Bool {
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
