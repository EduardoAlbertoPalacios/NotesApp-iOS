import UIKit
import XCTest

/// Pruebas de UI de las imágenes en las notas (spec 010, T-27): pegar una imagen en el contenido y
/// en el título, verla en el editor y en la tarjeta, borrarla con la tecla de borrar y con el menú
/// "Eliminar imagen", recuperarla con «Deshacer» y el diálogo del botón "Imagen".
/// La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de ejemplo y un directorio
/// de imágenes propio.
///
/// La imagen se genera en el proceso de pruebas y se pone en `UIPasteboard.general`, que el
/// simulador comparte con la app (plan 010, Paso 6).
///
/// El valor accesible del contenido es su texto plano (líneas separadas por `\n`); una línea de
/// imagen es solo U+FFFC. Cada imagen del editor es un elemento `noteEditor.image.<línea>`.
///
/// Fuera de alcance aquí:
/// - Elegir una foto de la fototeca (`PHPickerViewController` corre fuera de la app) y la cámara
///   (el simulador no tiene): demo manual (T-30).
/// - Rehacer: no hay botón; ⇧⌘Z y agitar se prueban en `NoteUndoUITests` para el texto.
/// - "Cámara" ausente en el simulador (RF-2, CL-11): en `iPhone Duo` (iOS 27.1)
///   `UIImagePickerController.isSourceTypeAvailable(.camera)` devuelve `true` y el diálogo muestra
///   "Cámara". Comprobación pendiente hasta decidir si es un error de producción o de la spec.
/// - Eliminar una nota con imagen y recuperarla con "Deshacer" (CL-8): el aviso de 5 s es
///   intermitente en XCUITest (ver `MEMORY.md`); el borrado de archivos se prueba en PresentationTests.
@MainActor
final class NoteImagesUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID` y `NoteEditorAccessibilityID` (el target de UI no
    /// enlaza `Presentation`).
    private enum ID {
        static let listCounter = "noteList.counter"
        static let listCard = "noteList.card"
        static let newNoteButton = "noteList.newNoteButton"
        static let undoBanner = "noteList.undoBanner"
        static let backButton = "noteEditor.backButton"
        static let titleField = "noteEditor.titleField"
        static let content = "noteEditor.content"
        static let undoButton = "noteEditor.toolbar.undo"
        static let imageButton = "noteEditor.toolbar.image"
        static let deleteImageMenuItem = "noteEditor.image.menu.delete"
        static let imageSourceLibrary = "noteEditor.imageSource.library"

        static func image(_ line: Int) -> String { "noteEditor.image.\(line)" }
    }

    private let timeout: TimeInterval = 10
    private let marker = "\u{FFFC}"
    /// Párrafo de más de una línea: tocar el centro de la primera línea deja el cursor en medio.
    private let paragraph = "Llamar mañana a la agencia para confirmar el hotel, el coche y la hora del vuelo de vuelta"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Pegar en el contenido (RF-13, RF-16 a RF-18, RF-49, RF-59, CL-15)

    func testGivenImageInPasteboardWhenPastingInMiddleOfParagraphThenSplitsItAndShowsImageInEditorAndCard() throws {
        try putImageInPasteboard()
        let app = launch()
        let (before, after) = createNoteWithImageInMiddle(titled: "Con foto", in: app)

        XCTAssertFalse(before.isEmpty, "RF-17: el párrafo se parte")
        XCTAssertFalse(after.isEmpty, "RF-17: el párrafo se parte")
        XCTAssertEqual(before + after, paragraph, "CL-15: cada parte conserva su texto")

        goBackToList(in: app)
        let card = card(titled: "Con foto", in: app)
        XCTAssertTrue(card.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertTrue(card.label.contains(". Imagen. "), "RF-49, RF-59: \(card.label)")
    }

    func testGivenImageInPasteboardWhenPastingInEmptyNewNoteThenNoteWithOnlyTheImageAppearsInList() throws {
        try putImageInPasteboard()
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        content.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout), app.debugDescription)

        let start = content.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0))
            .withOffset(CGVector(dx: 0, dy: 12))
        pasteFromEditMenu(tapping: start, in: app)

        XCTAssertTrue(element(ID.image(0), in: app).waitForExistence(timeout: timeout), app.debugDescription)
        goBackToList(in: app)
        let card = cards(in: app).matching(NSPredicate(format: "label BEGINSWITH %@", "Sin título. Imagen")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: timeout), "CL-1, RF-46\n\(app.debugDescription)")
    }

    // MARK: - Pegar en el título (RF-14, CL-18)

    func testGivenImageInPasteboardWhenPastingInTitleThenNothingChanges() throws {
        try putImageInPasteboard()
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)
        let title = element(ID.titleField, in: app)
        let content = element(ID.content, in: app)
        let originalContent = try XCTUnwrap(content.value as? String)
        title.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout), app.debugDescription)

        // Si el título no ofrece "Pegar" con solo una imagen, tampoco puede cambiar nada.
        let pasteItem = menuItem(["Paste", "Pegar"], in: app)
        for _ in 1...3 where !pasteItem.exists {
            title.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
            _ = pasteItem.waitForExistence(timeout: 3)
        }
        if pasteItem.exists { pasteItem.tap() }

        XCTAssertFalse(imageElements(in: app).firstMatch.waitForExistence(timeout: 2), "CL-18\n\(app.debugDescription)")
        XCTAssertEqual(title.value as? String, "Ideas sueltas", "CL-18")
        XCTAssertEqual(content.value as? String, originalContent, "CL-18")
        XCTAssertFalse(element(ID.undoButton, in: app).isEnabled, "CL-18: no hay nada que deshacer")
    }

    // MARK: - Borrar (RF-31 a RF-33, RF-37 a RF-39)

    func testGivenImageWhenDeletingBackwardAtStartOfNextLineThenRemovesImageAndUndoRestoresIt() throws {
        try putImageInPasteboard()
        let app = launch()
        let (before, after) = createNoteWithImageInMiddle(titled: "Borrar con tecla", in: app)
        let content = element(ID.content, in: app)
        let image = element(ID.image(1), in: app)

        // Al principio de la línea que sigue a la imagen: borde izquierdo, justo debajo de ella.
        let imageFrame = image.frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: content.frame.minX + 2, dy: imageFrame.maxY + 18))
            .tap()
        app.typeText(XCUIKeyboardKey.delete.rawValue)

        XCTAssertTrue(image.waitForNonExistence(timeout: timeout), "RF-31\n\(app.debugDescription)")
        XCTAssertTrue(
            waitForValue(before + "\n" + after, of: content), "RF-31: \(String(describing: content.value))"
        )

        tapUndo(in: app)

        XCTAssertTrue(image.waitForExistence(timeout: timeout), "RF-39\n\(app.debugDescription)")
        XCTAssertTrue(
            waitForValue([before, marker, after].joined(separator: "\n"), of: content),
            "RF-39: \(String(describing: content.value))"
        )
    }

    func testGivenImageWhenChoosingDeleteImageInItsMenuThenRemovesImageAndUndoRestoresIt() throws {
        try putImageInPasteboard()
        let app = launch()
        let (before, after) = createNoteWithImageInMiddle(titled: "Borrar con menú", in: app)
        let content = element(ID.content, in: app)
        let image = element(ID.image(1), in: app)

        image.press(forDuration: 1.2)
        let deleteItem = element(ID.deleteImageMenuItem, in: app)
        XCTAssertTrue(deleteItem.waitForExistence(timeout: timeout), "RF-32\n\(app.debugDescription)")
        XCTAssertEqual(deleteItem.label, "Eliminar imagen", "RF-32")
        deleteItem.tap()

        XCTAssertTrue(image.waitForNonExistence(timeout: timeout), "RF-33\n\(app.debugDescription)")
        XCTAssertTrue(
            waitForValue(before + "\n" + after, of: content), "RF-33: \(String(describing: content.value))"
        )

        tapUndo(in: app)

        XCTAssertTrue(image.waitForExistence(timeout: timeout), "RF-39\n\(app.debugDescription)")
        XCTAssertTrue(
            waitForValue([before, marker, after].joined(separator: "\n"), of: content),
            "RF-39: \(String(describing: content.value))"
        )
    }

    func testGivenPastedImageWhenTappingUndoThenRemovesImageAndJoinsTheParagraphAgain() throws {
        try putImageInPasteboard()
        let app = launch()
        _ = createNoteWithImageInMiddle(titled: "Deshacer pegado", in: app)
        let content = element(ID.content, in: app)

        tapUndo(in: app)

        XCTAssertTrue(element(ID.image(1), in: app).waitForNonExistence(timeout: timeout), "RF-38")
        XCTAssertTrue(waitForValue(paragraph, of: content), "CL-19: \(String(describing: content.value))")
    }

    // MARK: - Botón "Imagen" (RF-1, RF-3)

    func testGivenNoteWhenTappingImageButtonThenOffersPhotoLibraryAndDismissingChangesNothing() {
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)
        let content = element(ID.content, in: app)
        let originalContent = content.value as? String
        let button = element(ID.imageButton, in: app)
        XCTAssertTrue(button.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(button.label, "Imagen", "RF-61")

        button.tap()

        let library = element(ID.imageSourceLibrary, in: app)
        XCTAssertTrue(library.waitForExistence(timeout: timeout), "RF-1\n\(app.debugDescription)")
        XCTAssertEqual(library.label, "Fototeca", "RF-1")

        let cancel = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancelar", "Cancel"])).firstMatch
        if cancel.exists {
            cancel.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        }
        XCTAssertTrue(library.waitForNonExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(content.value as? String, originalContent, "RF-3")
        XCTAssertFalse(imageElements(in: app).firstMatch.exists, "RF-3")
    }

    // MARK: - Helpers

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        // Idioma fijo: los textos de la app solo existen en español.
        app.launchArguments = ["-UITesting", "-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        return app
    }

    /// PNG de 600 × 400 px en el portapapeles, sin texto. Se vacía al terminar: el portapapeles del
    /// simulador sobrevive a la prueba y cambia el menú de edición de otras.
    private func putImageInPasteboard() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 400), format: format)
        let image = renderer.image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 600, height: 400))
            UIColor.systemOrange.setFill()
            context.fill(CGRect(x: 150, y: 100, width: 300, height: 200))
        }
        let png = try XCTUnwrap(image.pngData())
        UIPasteboard.general.items = []
        UIPasteboard.general.setData(png, forPasteboardType: "public.png")
        addTeardownBlock { @MainActor in UIPasteboard.general.items = [] }
    }

    /// Nota nueva con `title` y `paragraph`; pega la imagen con el cursor en medio de la primera
    /// línea del párrafo. Devuelve las dos partes del párrafo, ya comprobado que el contenido es
    /// `antes`, la imagen (línea 1) y `después`.
    private func createNoteWithImageInMiddle(
        titled title: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> (before: String, after: String) {
        openNewNote(in: app)
        type(title, into: element(ID.titleField, in: app))
        let content = element(ID.content, in: app)
        type(paragraph, into: content)
        XCTAssertTrue(
            waitForValue(paragraph, of: content), "Valor: \(String(describing: content.value))", file: file, line: line
        )

        // Centro de la primera línea: el toque deja el cursor en un límite de palabra en medio del párrafo.
        let middle = content.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
            .withOffset(CGVector(dx: 0, dy: 12))
        pasteFromEditMenu(tapping: middle, in: app, file: file, line: line)

        let image = element(ID.image(1), in: app)
        XCTAssertTrue(
            image.waitForExistence(timeout: timeout), "RF-13, RF-18\n\(app.debugDescription)", file: file, line: line
        )
        XCTAssertEqual(image.label, "Imagen", "RF-59", file: file, line: line)
        let lines = ((content.value as? String) ?? "").components(separatedBy: "\n")
        XCTAssertEqual(lines.count, 3, "RF-17, RF-18: \(lines)", file: file, line: line)
        XCTAssertEqual(lines.dropFirst().first, marker, "RF-18: \(lines)", file: file, line: line)
        guard lines.count == 3 else { return ("", "") }
        return (lines[0], lines[2])
    }

    /// Toca `point` para poner el cursor y vuelve a tocarlo (un toque sobre el cursor muestra el
    /// menú de edición) hasta que aparece "Pegar"; lo elige.
    private func pasteFromEditMenu(
        tapping point: XCUICoordinate,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let pasteItem = menuItem(["Paste", "Pegar"], in: app)
        point.tap()
        for _ in 1...3 where !pasteItem.exists {
            point.tap()
            _ = pasteItem.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(pasteItem.exists, "No apareció \"Pegar\".\n\(app.debugDescription)", file: file, line: line)
        pasteItem.tap()
    }

    /// Opción del menú de edición por su etiqueta, en cualquier tipo de elemento (ver `MEMORY.md`).
    private func menuItem(_ labels: [String], in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", labels)).firstMatch
    }

    private func imageElements(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(
            NSPredicate(
                format: "identifier BEGINSWITH %@ AND identifier != %@", "noteEditor.image.", ID.deleteImageMenuItem
            )
        )
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func cards(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: ID.listCard)
    }

    private func card(titled title: String, in app: XCUIApplication) -> XCUIElement {
        cards(in: app).matching(NSPredicate(format: "label BEGINSWITH %@", title + ".")).firstMatch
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

    /// Toca la tarjeta cerca de su borde superior, después de desplazar la lista si hace falta: "Nueva
    /// nota", el aviso "Deshacer" y el teclado flotan sobre la lista (ver `NoteFormattingUITests`).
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

    private func tapUndo(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(ID.undoButton, in: app)
        XCTAssertTrue(wait(for: "enabled == true", on: button), app.debugDescription, file: file, line: line)
        button.tap()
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
