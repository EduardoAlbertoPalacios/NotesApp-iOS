import UIKit
import XCTest

/// Pruebas de UI del formato de texto (spec 006): botón "Aa", su menú (Negrita, Subrayado,
/// Tachado), formato al escribir, guardado, búsqueda, "Deshacer", menú de la selección y pegar.
/// La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de ejemplo, sin formato.
///
/// XCUITest no lee atributos de texto. El formato se comprueba con:
/// - el valor accesible del contenido (plan D-12): el texto plano, con las palabras del formato
///   delante de cada tramo con formato ("negrita, subrayado: viernes");
/// - el rasgo `isSelected` de cada opción del menú (RF-7, RF-8, RF-37).
///
/// Fuera de alcance aquí:
/// - ⌘B/⌘I/⌘U (RF-22): `typeKey` no es fiable en el simulador; demo manual.
/// - Lo que escucha VoiceOver (RF-34): demo manual en un iPhone físico (T-25).
/// - Tarjetas con formato (RF-31): la apariencia no es legible con XCUITest; PresentationTests.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
@MainActor
final class NoteFormattingUITests: XCTestCase {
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
        static let formatButton = "noteEditor.toolbar.format"
        static let content = "noteEditor.content"
    }

    /// Opciones del menú "Aa" en su orden (RF-4), con la palabra que antepone el valor accesible.
    private enum Format: String, CaseIterable {
        case bold
        case underline
        case strikethrough

        var identifier: String { "noteEditor.formatOption.\(rawValue)" }

        var spokenName: String {
            switch self {
            case .bold: "negrita"
            case .underline: "subrayado"
            case .strikethrough: "tachado"
            }
        }

        var title: String {
            switch self {
            case .bold: "Negrita"
            case .underline: "Subrayado"
            case .strikethrough: "Tachado"
            }
        }
    }

    private let timeout: TimeInterval = 10
    /// Opciones de formato que no deben salir en el menú de la selección (RF-21). El sistema
    /// puede mostrarlo en inglés aunque la app esté en español.
    private let forbiddenEditMenuItems = [
        "Negrita", "Cursiva", "Subrayado", "Formato", "Bold", "Italic", "Underline", "Format",
    ]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Botón "Aa" (RF-1 a RF-3)

    func testGivenExistingNoteWhenMovingCursorBetweenFieldsThenFormatButtonIsEnabledOnlyInContent() {
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)
        let formatButton = element(ID.formatButton, in: app)

        XCTAssertTrue(formatButton.exists, app.debugDescription)
        XCTAssertFalse(formatButton.isEnabled, "Sin cursor, \"Aa\" debe estar deshabilitado (RF-3)")

        element(ID.titleField, in: app).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout))
        XCTAssertFalse(formatButton.isEnabled, "Con el cursor en el título, \"Aa\" debe estar deshabilitado (RF-2)")

        element(ID.content, in: app).tap()
        XCTAssertTrue(wait(for: "enabled == true", on: formatButton), "RF-1\n\(app.debugDescription)")

        element(ID.titleField, in: app).tap()
        XCTAssertTrue(wait(for: "enabled == false", on: formatButton), "RF-2\n\(app.debugDescription)")
    }

    // MARK: - Formato de una selección (RF-4, RF-5, RF-7, RF-9 a RF-12)

    func testGivenSelectedWordWhenChoosingEachFormatTwiceThenMenuMarksItAndSecondChoiceRemovesIt() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("viernes", into: content)
        selectFirstWord(of: content)

        openFormatMenu(in: app)
        XCTAssertEqual(menuOptionLabels(in: app), ["Negrita", "Subrayado", "Tachado"])

        for format in Format.allCases {
            assertMenu(selected: [], in: app, "Antes de aplicar \(format)")
            choose(format, in: app)
            XCTAssertTrue(
                waitForValue("\(format.spokenName): viernes", of: content),
                "Al aplicar \(format): \(String(describing: content.value))"
            )

            openFormatMenu(in: app)
            assertMenu(selected: [format], in: app, "Tras aplicar \(format)")
            choose(format, in: app)
            XCTAssertTrue(
                waitForValue("viernes", of: content),
                "Al quitar \(format): \(String(describing: content.value))"
            )
            openFormatMenu(in: app)
        }

        // Los tres a la vez se combinan (RF-11).
        for format in Format.allCases {
            if format != .bold { openFormatMenu(in: app) }
            choose(format, in: app)
        }
        XCTAssertTrue(
            waitForValue("negrita, subrayado, tachado: viernes", of: content),
            "Valor: \(String(describing: content.value))"
        )
        openFormatMenu(in: app)
        assertMenu(selected: Set(Format.allCases), in: app, "Con los tres formatos")
    }

    // MARK: - Formato activo al escribir (RF-8, RF-13, RF-15)

    func testGivenNoSelectionWhenActivatingBoldAndTypingThenTypedTextIsBoldAndMenuMarksBold() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        content.tap()

        openFormatMenu(in: app)
        assertMenu(selected: [], in: app, "Contenido vacío")
        choose(.bold, in: app)
        content.typeText("hola")

        XCTAssertTrue(waitForValue("negrita: hola", of: content), "Valor: \(String(describing: content.value))")
        openFormatMenu(in: app)
        assertMenu(selected: [.bold], in: app, "Tras escribir con Negrita activa")
    }

    // MARK: - Cerrar el menú (RF-6)

    func testGivenOpenFormatMenuWhenTappingOutsideThenClosesWithoutChangingFormat() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("viernes", into: content)
        selectFirstWord(of: content)

        openFormatMenu(in: app)
        // Zona vacía de la barra superior, entre "volver" y "fijar", lejos del menú.
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.1)).tap()

        XCTAssertTrue(
            element(Format.bold.identifier, in: app).waitForNonExistence(timeout: timeout), app.debugDescription
        )
        XCTAssertEqual(content.value as? String, "viernes")
        XCTAssertTrue(element(ID.titleField, in: app).exists)
        openFormatMenu(in: app)
        assertMenu(selected: [], in: app, "Tras cerrar el menú tocando fuera")
    }

    // MARK: - Escribir sobre una selección (RF-38)

    func testGivenAlreadyBoldWordWhenSelectingAndTypingOverItThenTypedTextIsBold() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("viernes", into: content)
        selectFirstWord(of: content)
        openFormatMenu(in: app)
        choose(.bold, in: app)
        XCTAssertTrue(waitForValue("negrita: viernes", of: content), "Valor: \(String(describing: content.value))")
        // Se quita la selección y se vuelve a seleccionar la palabra, ya en negrita.
        content.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        selectFirstWord(of: content)

        content.typeText("lunes")

        XCTAssertTrue(waitForValue("negrita: lunes", of: content), "Valor: \(String(describing: content.value))")
    }

    /// Regresión (RF-38): tras aplicar Negrita a la selección, lo escrito encima salía sin formato
    /// porque `applyFormat` no recalculaba `typingStyles`.
    func testGivenBoldSelectionWhenTypingOverItThenTypedTextIsBold() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("viernes", into: content)
        selectFirstWord(of: content)
        openFormatMenu(in: app)
        choose(.bold, in: app)
        XCTAssertTrue(waitForValue("negrita: viernes", of: content), "Valor: \(String(describing: content.value))")

        content.typeText("lunes")

        XCTAssertTrue(waitForValue("negrita: lunes", of: content), "Valor: \(String(describing: content.value))")
    }

    // MARK: - Guardado y reapertura (RF-25, RF-28)

    func testGivenFormattedNoteWhenGoingBackAndReopeningThenShowsSameFormat() {
        let app = launch()
        createFormattedNote(title: "Plan del trimestre", word: "Presupuesto", formats: [.bold, .underline], in: app)
        goBackToList(in: app)

        openNote(titled: "Plan del trimestre", in: app)

        let content = element(ID.content, in: app)
        XCTAssertEqual(content.value as? String, "negrita, subrayado: Presupuesto")
        selectFirstWord(of: content)
        openFormatMenu(in: app)
        assertMenu(selected: [.bold, .underline], in: app, "Al reabrir la nota")
    }

    // MARK: - Búsqueda (RF-32)

    func testGivenFormattedNoteWhenSearchingItsFormattedWordThenFindsIt() {
        let app = launch()
        createFormattedNote(title: "Plan del trimestre", word: "Presupuesto", formats: [.bold], in: app)
        goBackToList(in: app)

        let searchField = element(ID.searchField, in: app)
        XCTAssertTrue(searchField.waitForExistence(timeout: timeout))
        searchField.tap()
        searchField.typeText("presupuesto")

        XCTAssertTrue(
            wait(for: "label == '1 resultado'", on: element(ID.listCounter, in: app)), app.debugDescription
        )
        let results = cards(in: app)
        XCTAssertEqual(results.count, 1)
        XCTAssertTrue(results.firstMatch.label.hasPrefix("Plan del trimestre"), "Etiqueta: \(results.firstMatch.label)")
    }

    // MARK: - Eliminar y "Deshacer" (RF-30)

    func testGivenFormattedNoteWhenDeletingAndUndoingThenRestoredNoteKeepsFormat() {
        let app = launch()
        createFormattedNote(title: "Plan del trimestre", word: "Presupuesto", formats: [.strikethrough], in: app)

        tapDeleteInMoreMenu(in: app)
        // El aviso caduca a los 5 s: se toca "Deshacer" nada más aparecer (MEMORY.md).
        let undoButton = element(ID.undoButton, in: app)
        XCTAssertTrue(undoButton.waitForExistence(timeout: timeout), app.debugDescription)
        undoButton.tap()

        XCTAssertTrue(element(ID.undoBanner, in: app).waitForNonExistence(timeout: timeout), app.debugDescription)
        openNote(titled: "Plan del trimestre", in: app)
        XCTAssertEqual(element(ID.content, in: app).value as? String, "tachado: Presupuesto")
    }

    // MARK: - Menú de la selección (RF-21)

    func testGivenSelectedWordWhenSystemEditMenuAppearsThenItOffersNoFormatOptions() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("viernes", into: content)

        selectFirstWord(of: content)

        let menuItems = app.menuItems
        XCTAssertTrue(menuItems.firstMatch.waitForExistence(timeout: timeout), app.debugDescription)
        let labels = menuItems.allElementsBoundByIndex.map(\.label)
        XCTAssertTrue(
            labels.contains { ["Copy", "Copiar"].contains($0) }, "No es el menú de la selección: \(labels)"
        )
        for forbidden in forbiddenEditMenuItems {
            XCTAssertFalse(labels.contains { $0.localizedCaseInsensitiveContains(forbidden) }, "\(forbidden) en \(labels)")
        }
    }

    // MARK: - Pegar (RF-23, RF-24)

    func testGivenRichTextInPasteboardWhenPastingThenArrivesWithoutFormat() throws {
        try putBoldItalicRichTextInPasteboard("PEGADO")
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        content.tap()

        paste(into: content, in: app)

        XCTAssertTrue(waitForValue("PEGADO", of: content), "Valor: \(String(describing: content.value))")
    }

    func testGivenBoldActiveWhenPastingRichTextThenArrivesOnlyInBold() throws {
        try putBoldItalicRichTextInPasteboard("PEGADO")
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        content.tap()
        openFormatMenu(in: app)
        choose(.bold, in: app)

        paste(into: content, in: app)

        XCTAssertTrue(waitForValue("negrita: PEGADO", of: content), "Valor: \(String(describing: content.value))")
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

    private func openNewNote(in app: XCUIApplication) {
        let button = element(ID.newNoteButton, in: app)
        XCTAssertTrue(button.waitForExistence(timeout: timeout))
        button.tap()
        XCTAssertTrue(element(ID.titleField, in: app).waitForExistence(timeout: timeout), app.debugDescription)
    }

    private func openNote(titled title: String, in app: XCUIApplication) {
        let card = cards(in: app).matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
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

    /// Nota nueva con título y una sola palabra de contenido con `formats`, ya guardada.
    private func createFormattedNote(title: String, word: String, formats: [Format], in app: XCUIApplication) {
        openNewNote(in: app)
        type(title, into: element(ID.titleField, in: app))
        let content = element(ID.content, in: app)
        type(word, into: content)
        selectFirstWord(of: content)
        for format in formats {
            openFormatMenu(in: app)
            choose(format, in: app)
        }
        let expected = formats.map(\.spokenName).joined(separator: ", ") + ": " + word
        XCTAssertTrue(waitForValue(expected, of: content), "Valor: \(String(describing: content.value))")
        XCTAssertTrue(element(ID.saveStatus, in: app).waitForExistence(timeout: timeout), app.debugDescription)
    }

    /// Selecciona la primera palabra con un doble toque sobre ella (el campo ocupa todo el ancho).
    private func selectFirstWord(of field: XCUIElement) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).doubleTap()
    }

    /// Toca "Aa" y espera a que el menú sea tocable (se anima).
    private func openFormatMenu(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.formatButton, in: app)
        XCTAssertTrue(wait(for: "enabled == true", on: button), app.debugDescription, file: file, line: line)
        button.tap()
        XCTAssertTrue(
            wait(for: "exists == true AND hittable == true", on: element(Format.bold.identifier, in: app)),
            "El menú de formato no se abrió.\n\(app.debugDescription)", file: file, line: line
        )
    }

    /// Elige una opción del menú abierto; el menú se cierra (RF-5).
    private func choose(_ format: Format, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        element(format.identifier, in: app).tap()
        XCTAssertTrue(
            element(format.identifier, in: app).waitForNonExistence(timeout: timeout),
            "El menú no se cerró al elegir \(format.title) (RF-5).\n\(app.debugDescription)", file: file, line: line
        )
    }

    private func menuOptionLabels(in app: XCUIApplication) -> [String] {
        let options = Format.allCases.map { element($0.identifier, in: app) }
        // Orden visual de arriba abajo (RF-4).
        return options.sorted { $0.frame.minY < $1.frame.minY }.map(\.label)
    }

    /// Comprueba el nombre y la ✓ (`isSelected`) de cada opción con el menú abierto, y lo deja abierto.
    private func assertMenu(
        selected: Set<Format>,
        in app: XCUIApplication,
        _ context: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        for format in Format.allCases {
            let option = element(format.identifier, in: app)
            XCTAssertEqual(option.label, format.title, context, file: file, line: line)
            XCTAssertEqual(
                option.isSelected, selected.contains(format), "\(context): \(format.title)", file: file, line: line
            )
        }
    }

    /// Abre el menú ⋯ y elige "Eliminar nota" cuando la opción es tocable (se anima, ver
    /// `NoteDeletionUITests`).
    private func tapDeleteInMoreMenu(in app: XCUIApplication) {
        let deleteItem = element(ID.deleteMenuItem, in: app)
        for _ in 1...2 {
            element(ID.moreButton, in: app).tap()
            if wait(for: "exists == true AND hittable == true", on: deleteItem) {
                deleteItem.tap()
                return
            }
        }
        XCTFail("La opción \"Eliminar nota\" no apareció tocable.\n\(app.debugDescription)")
    }

    /// Pega desde el menú de edición (⌘V con `typeKey` no es fiable). Se toca el final del campo,
    /// donde ya está el cursor, para no moverlo: un toque sobre el cursor muestra el menú.
    private func paste(into field: XCUIElement, in app: XCUIApplication) {
        let pasteItem = app.menuItems.matching(NSPredicate(format: "label IN %@", ["Paste", "Pegar"])).firstMatch
        for _ in 1...3 where !pasteItem.exists {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
            _ = pasteItem.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(pasteItem.exists, "No apareció \"Pegar\".\n\(app.debugDescription)")
        pasteItem.tap()
    }

    /// Texto RTF en negrita y cursiva en el portapapeles del simulador, como si viniera de otra app.
    private func putBoldItalicRichTextInPasteboard(_ text: String) throws {
        let descriptor = try XCTUnwrap(
            UIFont.systemFont(ofSize: 24).fontDescriptor.withSymbolicTraits([.traitBold, .traitItalic])
        )
        let source = NSAttributedString(
            string: text,
            attributes: [.font: UIFont(descriptor: descriptor, size: 24), .foregroundColor: UIColor.systemRed]
        )
        let rtf = try source.data(
            from: NSRange(location: 0, length: source.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        UIPasteboard.general.setData(rtf, forPasteboardType: "public.rtf")
    }

    private func waitForValue(_ value: String, of element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "value == %@", value)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func wait(for format: String, on element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
