import UIKit
import XCTest

/// Pruebas de UI de deshacer y rehacer en el editor (spec 008): botón «Deshacer», ⌘Z y ⇧⌘Z
/// (`typeKey`) y agitar. La app se lanza con `-UITesting`: almacén en memoria con las 6 notas de
/// ejemplo, todas con la misma fecha; «La compra» tiene las tareas Tomates, Leche de avena,
/// Pan integral (completada) y Café.
///
/// El valor accesible del contenido es su texto plano (líneas separadas por `\n`), con las
/// palabras del formato delante de cada tramo con formato («negrita: viernes», spec 006). Las
/// tareas tienen una casilla `noteEditor.taskCheckbox.<línea>` con «completada»/«pendiente».
///
/// Agitar: XCUITest no sabe agitar. Las pruebas de agitar se saltan salvo que el ejecutor pase la
/// variable `NOTES_SHAKE_DIR` (en `xcodebuild`, `TEST_RUNNER_NOTES_SHAKE_DIR=<carpeta>`) y tenga en
/// marcha un bucle que, al ver `<carpeta>/request`, lo borre, espere 1 s y ejecute
/// `xcrun simctl notify_post booted com.apple.UIKit.SimulatorShake`. Ver `shake(in:)`.
///
/// Fuera de alcance aquí:
/// - Gestos de tres dedos: el simulador no los admite; demo manual.
/// - Agrupación fina de lo escrito (pausas, cambios de tipo) y límite de 100 pasos: PresentationTests y
///   DomainTests (XCUITest no controla el tiempo entre pulsaciones).
/// - Cerrar el teclado tras escribir: deslizar no lo cierra de forma fiable (Paso 1 del plan). El
///   estado «sin campo enfocado» se consigue abriendo una nota sin tocar sus campos y haciendo el
///   cambio con una casilla, que no abre el teclado (spec 007, RF-26).
/// - Giro (RF-47): en `iPhone Duo` la app no gira (la ventana sigue en vertical aunque
///   `XCUIDevice` cambie la orientación); la prueba se salta con un mensaje y queda para la demo.
/// - iPad: el runtime instalado solo admite el simulador `iPhone Duo`.
///
/// ⌘Z y ⇧⌘Z: en el simulador, el primer evento de teclado físico (`typeKey`) de la ejecución se
/// pierde siempre tras escribir con el teclado en pantalla, y a veces también sin haber escrito; el
/// mismo evento repetido sí llega (sonda del Paso 5: con «Deshacer» habilitado y el cursor en el
/// contenido, el primer ⌘Z no cambia nada y el segundo deshace). Por eso `pressShortcut` envía antes
/// ⌘B, que el editor ignora (spec 006, RF-22).
@MainActor
final class NoteUndoUITests: XCTestCase {
    /// Copia de `NoteListAccessibilityID` y `NoteEditorAccessibilityID` (el target de UI no
    /// enlaza `Presentation`).
    private enum ID {
        static let listCounter = "noteList.counter"
        static let listCard = "noteList.card"
        static let newNoteButton = "noteList.newNoteButton"
        static let listUndoButton = "noteList.undoButton"
        static let listUndoBanner = "noteList.undoBanner"
        static let screen = "noteEditor.screen"
        static let backButton = "noteEditor.backButton"
        static let moreButton = "noteEditor.moreButton"
        static let deleteMenuItem = "noteEditor.menu.delete"
        static let titleField = "noteEditor.titleField"
        static let saveStatus = "noteEditor.saveStatus"
        static let formatButton = "noteEditor.toolbar.format"
        static let checklistButton = "noteEditor.toolbar.checklist"
        static let undoButton = "noteEditor.toolbar.undo"
        static let content = "noteEditor.content"
        static let boldOption = "noteEditor.formatOption.bold"

        static func taskCheckbox(_ line: Int) -> String { "noteEditor.taskCheckbox.\(line)" }
    }

    /// Variable de entorno del ejecutor de agitar (ver la documentación de la clase).
    private static let shakeDirectoryVariable = "NOTES_SHAKE_DIR"

    private let timeout: TimeInterval = 10
    private let shoppingText = "Tomates\nLeche de avena\nPan integral\nCafé\n"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() {
        // La orientación del simulador sobrevive a la prueba de giro.
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    // MARK: - Botón deshabilitado al abrir (RF-2, RF-4, RF-49, CL-23)

    func testGivenNewOrExistingNoteWhenOpenedThenUndoButtonIsDisabled() {
        let app = launch()

        openNewNote(in: app)
        let undoButton = element(ID.undoButton, in: app)
        XCTAssertTrue(undoButton.exists, app.debugDescription)
        XCTAssertFalse(undoButton.isEnabled, "Nota nueva (RF-2, RF-4)")
        type("Hola", into: element(ID.content, in: app))
        XCTAssertTrue(wait(for: "enabled == true", on: undoButton), "RF-3\n\(app.debugDescription)")
        goBackToList(in: app)

        openNote(titled: "Ideas sueltas", in: app)
        XCTAssertFalse(element(ID.undoButton, in: app).isEnabled, "Nota existente (RF-2, RF-4)")
    }

    func testGivenEditedNoteWhenLeavingAndReopeningThenUndoButtonIsDisabled() {
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)
        type(" Más", into: element(ID.content, in: app))
        XCTAssertTrue(wait(for: "enabled == true", on: element(ID.undoButton, in: app)), app.debugDescription)

        goBackToList(in: app)
        openNote(titled: "Ideas sueltas", in: app)

        XCTAssertFalse(element(ID.undoButton, in: app).isEnabled, "RF-4, RF-49")
        let content = element(ID.content, in: app)
        XCTAssertTrue(
            (content.value as? String)?.contains("Más") == true, "Valor: \(String(describing: content.value))"
        )
    }

    /// CL-23: el «Deshacer» del aviso de «Mis notas» recupera la nota; el del editor empieza vacío.
    func testGivenEditedNoteWhenDeletingRestoringFromListAndReopeningThenUndoButtonIsDisabled() {
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)
        type(" Más", into: element(ID.content, in: app))
        XCTAssertTrue(wait(for: "enabled == true", on: element(ID.undoButton, in: app)), app.debugDescription)

        tapDeleteInMoreMenu(in: app)
        // El aviso caduca a los 5 s y cada consulta de XCUITest tarda ~1 s: se toca enseguida.
        let listUndo = element(ID.listUndoButton, in: app)
        XCTAssertTrue(listUndo.waitForExistence(timeout: timeout), app.debugDescription)
        listUndo.tap()
        openNote(titled: "Ideas sueltas", in: app)

        XCTAssertFalse(element(ID.undoButton, in: app).isEnabled, "CL-23")
        let content = element(ID.content, in: app)
        XCTAssertTrue(
            (content.value as? String)?.contains("Más") == true, "Valor: \(String(describing: content.value))"
        )
    }

    // MARK: - Escritura (RF-1, RF-28, RF-39, CL-1, CL-10)

    func testGivenHolaMundoTypedWhenTappingUndoTwiceThenUndoesOneWordEachAndEndsEmptyAndDisabled() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("Hola mundo", into: content)
        XCTAssertTrue(waitForValue("Hola mundo", of: content), "Valor: \(String(describing: content.value))")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("Hola ", of: content), "CL-1: \(String(describing: content.value))")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("", of: content), "CL-10: \(String(describing: content.value))")
        XCTAssertTrue(wait(for: "enabled == false", on: element(ID.undoButton, in: app)), "CL-10")
    }

    // MARK: - Pegar (RF-20, CL-3)

    func testGivenSelectedWordWhenPastingAndUndoingThenSelectedWordReturnsAndTypingIsAnotherStep() {
        UIPasteboard.general.string = "PEGADO"
        // El portapapeles del simulador sobrevive a la prueba y cambia el menú de edición de otras.
        addTeardownBlock { UIPasteboard.general.items = [] }
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("uno dos", into: content)
        XCTAssertTrue(waitForValue("uno dos", of: content), "Valor: \(String(describing: content.value))")

        selectWordAtCursor(in: content, app: app)
        tapMenuItem(["Paste", "Pegar"], in: app)
        XCTAssertTrue(waitForValue("uno PEGADO", of: content), "Valor: \(String(describing: content.value))")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("uno dos", of: content), "CL-3: \(String(describing: content.value))")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("uno ", of: content), "RF-20: \(String(describing: content.value))")
    }

    // MARK: - Formato (RF-21, RF-37)

    func testGivenBoldAppliedToSelectionWhenTappingUndoThenFormatIsRemovedAndTextStays() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("viernes", into: content)
        XCTAssertTrue(waitForValue("viernes", of: content), "Valor: \(String(describing: content.value))")
        content.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).doubleTap()

        let formatButton = element(ID.formatButton, in: app)
        XCTAssertTrue(wait(for: "enabled == true", on: formatButton), app.debugDescription)
        formatButton.tap()
        let bold = element(ID.boldOption, in: app)
        XCTAssertTrue(wait(for: "exists == true AND hittable == true", on: bold), app.debugDescription)
        bold.tap()
        XCTAssertTrue(waitForValue("negrita: viernes", of: content), "Valor: \(String(describing: content.value))")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("viernes", of: content), "RF-21: \(String(describing: content.value))")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("", of: content), "Valor: \(String(describing: content.value))")
    }

    // MARK: - Tareas (RF-23, RF-38, CL-4)

    func testGivenTaskCreatedWithEnterAndCheckedWhenTappingUndoTwiceThenUncheckedAndNewTaskRemoved() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        content.tap()
        let checklistButton = element(ID.checklistButton, in: app)
        XCTAssertTrue(wait(for: "enabled == true", on: checklistButton), app.debugDescription)
        checklistButton.tap()
        XCTAssertTrue(element(ID.taskCheckbox(0), in: app).waitForExistence(timeout: timeout), app.debugDescription)
        content.typeText("Leche")
        // El guardado automático llega tras 1 s sin escribir, que también cierra el paso (RF-30):
        // así el Intro siguiente es un paso aparte.
        XCTAssertTrue(element(ID.saveStatus, in: app).waitForExistence(timeout: timeout), app.debugDescription)

        content.typeText("\n")
        let newTask = element(ID.taskCheckbox(1), in: app)
        XCTAssertTrue(newTask.waitForExistence(timeout: timeout), "Intro crea una tarea\n\(app.debugDescription)")
        let first = element(ID.taskCheckbox(0), in: app)
        first.tap()
        XCTAssertTrue(wait(for: "value == 'completada'", on: first), app.debugDescription)

        tapUndo(in: app)
        XCTAssertTrue(wait(for: "value == 'pendiente'", on: first), "RF-23\n\(app.debugDescription)")
        XCTAssertTrue(newTask.exists, "Solo se deshace la casilla")

        tapUndo(in: app)
        XCTAssertTrue(newTask.waitForNonExistence(timeout: timeout), "CL-4\n\(app.debugDescription)")
        XCTAssertTrue(waitForValue("Leche", of: content), "CL-4: \(String(describing: content.value))")
        XCTAssertEqual(first.label, "Leche")
        XCTAssertEqual(first.value as? String, "pendiente")
    }

    // MARK: - Título y contenido (RF-7, RF-40, CL-9)

    func testGivenTitleThenContentTypedWhenTappingUndoTwiceThenUndoesContentThenTitleAndCursorEndsInTitle() {
        let app = launch()
        openNewNote(in: app)
        let title = element(ID.titleField, in: app)
        let content = element(ID.content, in: app)
        type("Viaje", into: title)
        XCTAssertTrue(waitForValue("Viaje", of: title), "Valor: \(String(describing: title.value))")
        type("Maleta", into: content)
        XCTAssertTrue(waitForValue("Maleta", of: content), "Valor: \(String(describing: content.value))")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("", of: content), "CL-9: \(String(describing: content.value))")
        XCTAssertEqual(title.value as? String, "Viaje", "CL-9")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("", of: title), "CL-9: \(String(describing: title.value))")
        XCTAssertTrue(waitUntil { self.hasFocus(title) }, "RF-40: el cursor vuelve al título\n\(app.debugDescription)")
        XCTAssertFalse(hasFocus(content))
        XCTAssertTrue(wait(for: "enabled == false", on: element(ID.undoButton, in: app)))
    }

    // MARK: - Teclado oculto (RF-3, RF-43, RF-44, CL-21)

    func testGivenHiddenKeyboardAndChangeScrolledOffScreenWhenTappingUndoThenShowsKeyboardAndRevealsChange() {
        let app = launch()
        createLongNoteWithTaskOnTop(titled: "Larga", in: app)
        goBackToList(in: app)
        openNote(titled: "Larga", in: app)
        XCTAssertEqual(app.keyboards.count, 0, "Abrir una nota sin tocarla no muestra el teclado")

        let checkbox = element(ID.taskCheckbox(0), in: app)
        XCTAssertTrue(checkbox.waitForExistence(timeout: timeout), app.debugDescription)
        checkbox.tap()
        XCTAssertTrue(wait(for: "value == 'completada'", on: checkbox), app.debugDescription)
        XCTAssertEqual(app.keyboards.count, 0, "La casilla no muestra el teclado (spec 007, RF-26)")
        let undoButton = element(ID.undoButton, in: app)
        XCTAssertTrue(wait(for: "enabled == true", on: undoButton), "RF-3 sin campo enfocado")

        let scrollView = element(ID.screen, in: app)
        for _ in 1...4 where isVisible(checkbox, in: scrollView) {
            scrollView.swipeUp()
        }
        XCTAssertFalse(isVisible(checkbox, in: scrollView), "La tarea debe quedar fuera de la pantalla")
        XCTAssertEqual(app.keyboards.count, 0)

        undoButton.tap()

        XCTAssertTrue(wait(for: "value == 'pendiente'", on: checkbox), "RF-1\n\(app.debugDescription)")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout), "RF-43\n\(app.debugDescription)")
        XCTAssertTrue(waitUntil { self.hasFocus(self.element(ID.content, in: app)) }, "RF-40")
        XCTAssertTrue(waitUntil { self.isVisible(checkbox, in: scrollView) }, "RF-44\n\(app.debugDescription)")
    }

    // MARK: - ⌘Z y ⇧⌘Z (RF-6, RF-11, RF-15, RF-16, CL-17, CL-19, CL-25)

    func testGivenTwoStepsWhenUndoingWithButtonThenCommandZThenUndoesBothFromSameHistory() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("uno dos", into: content)
        XCTAssertTrue(waitForValue("uno dos", of: content), "Valor: \(String(describing: content.value))")

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("uno ", of: content), "Valor: \(String(describing: content.value))")

        pressShortcut([.command], on: content)
        XCTAssertTrue(waitForValue("", of: content), "CL-17: \(String(describing: content.value))")
        XCTAssertTrue(wait(for: "enabled == false", on: element(ID.undoButton, in: app)))
    }

    func testGivenTwoUndoneStepsWhenRedoingOneAndTypingThenCommandShiftZDoesNothing() {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("uno dos tres", into: content)
        XCTAssertTrue(waitForValue("uno dos tres", of: content), "Valor: \(String(describing: content.value))")
        tapUndo(in: app)
        tapUndo(in: app)
        XCTAssertTrue(waitForValue("uno ", of: content), "Valor: \(String(describing: content.value))")

        pressShortcut([.command, .shift], on: content)
        XCTAssertTrue(waitForValue("uno dos ", of: content), "RF-11: \(String(describing: content.value))")

        // El cursor queda tras el paso rehecho (RF-41): lo escrito va al final.
        content.typeText("X")
        XCTAssertTrue(waitForValue("uno dos X", of: content), "Valor: \(String(describing: content.value))")
        pressShortcut([.command, .shift], on: content)
        XCTAssertTrue(valueStays("uno dos X", of: content), "CL-19, RF-15, RF-16: \(String(describing: content.value))")
    }

    /// Investigación del Paso 1: ⌘Z justo después de escribir en el título. Se repite tres veces
    /// seguidas en la misma nota, esperando antes a que el título muestre lo escrito. Sin el ⌘B
    /// previo de `pressShortcut`, el primer intento falla siempre (ver la documentación de la clase).
    func testGivenTextTypedInTitleWhenPressingCommandZThenUndoesItEveryTime() {
        let app = launch()
        openNewNote(in: app)
        let title = element(ID.titleField, in: app)
        title.tap()

        for attempt in 1...3 {
            title.typeText("Hola")
            XCTAssertTrue(waitForValue("Hola", of: title), "Intento \(attempt): \(String(describing: title.value))")
            pressShortcut([.command], on: title)
            XCTAssertTrue(waitForValue("", of: title), "Intento \(attempt), RF-6: \(String(describing: title.value))")
        }
        pressShortcut([.command, .shift], on: title)
        XCTAssertTrue(waitForValue("Hola", of: title), "RF-11: \(String(describing: title.value))")
    }

    func testGivenNoFieldFocusedWhenPressingCommandZThenUndoesShowsKeyboardAndCommandShiftZRedoes() {
        let app = launch()
        openNote(titled: "La compra", in: app)
        let checkbox = element(ID.taskCheckbox(0), in: app)
        XCTAssertTrue(checkbox.waitForExistence(timeout: timeout), app.debugDescription)
        checkbox.tap()
        XCTAssertTrue(wait(for: "value == 'completada'", on: checkbox), app.debugDescription)
        XCTAssertEqual(app.keyboards.count, 0)

        pressShortcut([.command], on: app)

        XCTAssertTrue(wait(for: "value == 'pendiente'", on: checkbox), "CL-25, RF-6\n\(app.debugDescription)")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout), "RF-43\n\(app.debugDescription)")
        XCTAssertEqual(element(ID.content, in: app).value as? String, shoppingText)

        pressShortcut([.command, .shift], on: app)
        XCTAssertTrue(wait(for: "value == 'completada'", on: checkbox), "RF-11\n\(app.debugDescription)")
    }

    // MARK: - Fecha al volver al estado de apertura (RF-52, CL-11)

    /// Si la fecha no se restaurara, la nota editada pasaría a ser la primera de las no fijadas
    /// (la cuadrícula ordena por fecha de última edición) y su tarjeta cambiaría de sitio. La posición se
    /// compara respecto a «Reunión de equipo» (fijada, siempre la primera): abrir «Para leer» desplaza la
    /// lista, y entonces todas las tarjetas suben lo mismo en la pantalla sin cambiar de sitio.
    func testGivenEditedAndSavedNoteWhenUndoingToOpeningStateThenCardKeepsDateAndPosition() {
        let app = launch()
        let note = card(titled: "Para leer", in: app)
        XCTAssertTrue(note.waitForExistence(timeout: timeout), app.debugDescription)
        let labelBefore = note.label
        let framesBefore = cardFrames(in: app)

        openNote(titled: "Para leer", in: app)
        let title = element(ID.titleField, in: app)
        let content = element(ID.content, in: app)
        type(" y más", into: content)
        let saveStatus = element(ID.saveStatus, in: app)
        XCTAssertTrue(saveStatus.waitForExistence(timeout: timeout), "Guardado\n\(app.debugDescription)")

        // « y más» son tres pasos (« », «y », «más»; RF-28): se deshace hasta que no queda ninguno.
        let undoButton = element(ID.undoButton, in: app)
        for _ in 1...3 { tapUndo(in: app) }
        XCTAssertTrue(wait(for: "enabled == false", on: undoButton), "CL-11\n\(app.debugDescription)")
        XCTAssertTrue(waitForValue("Hábitos atómicos", of: content), "CL-11: \(String(describing: content.value))")
        XCTAssertEqual(title.value as? String, "Para leer")
        XCTAssertTrue(saveStatus.waitForExistence(timeout: timeout), app.debugDescription)
        goBackToList(in: app)

        XCTAssertTrue(note.waitForExistence(timeout: timeout), app.debugDescription)
        XCTAssertEqual(note.label, labelBefore, "RF-52")
        assertSameLayout(cardFrames(in: app), framesBefore, relativeToCardTitled: "Reunión de equipo")
    }

    // MARK: - Giro (RF-47)

    func testGivenTypedTextWhenRotatingDeviceThenUndoStillUndoesStepByStep() throws {
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("uno dos", into: content)
        XCTAssertTrue(waitForValue("uno dos", of: content), "Valor: \(String(describing: content.value))")

        XCUIDevice.shared.orientation = .landscapeLeft
        let window = app.windows.firstMatch
        guard waitUntil({ window.frame.width > window.frame.height }) else {
            throw XCTSkip("El simulador no giró a horizontal: RF-47 queda para la demo manual")
        }

        tapUndo(in: app)
        XCTAssertTrue(waitForValue("uno ", of: content), "RF-47: \(String(describing: content.value))")

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(waitUntil { window.frame.width < window.frame.height })
        tapUndo(in: app)
        XCTAssertTrue(waitForValue("", of: content), "RF-47: \(String(describing: content.value))")
    }

    // MARK: - Agitar (RF-6, RF-9, RF-11, CL-18, CL-24), solo con el ejecutor de agitar

    func testGivenTitleTypedAndCursorInContentWhenShakingAndChoosingUndoThenUndoesTitleAndCursorGoesToTitle()
        throws
    {
        try requireShakeRunner()
        let app = launch()
        openNewNote(in: app)
        let title = element(ID.titleField, in: app)
        let content = element(ID.content, in: app)
        type("Hola", into: title)
        XCTAssertTrue(waitForValue("Hola", of: title), "Valor: \(String(describing: title.value))")
        content.tap()
        XCTAssertTrue(waitUntil { self.hasFocus(content) }, app.debugDescription)

        let alert = try shake(in: app)
        XCTAssertEqual(alert.label, "Deshacer", "RF-9")
        XCTAssertEqual(buttonLabels(of: alert), ["Cancelar", "Deshacer"], "RF-9: sin pasos que rehacer")
        alert.buttons["Deshacer"].tap()

        XCTAssertTrue(waitForValue("", of: title), "CL-18: \(String(describing: title.value))")
        XCTAssertTrue(waitUntil { self.hasFocus(title) }, "CL-18, RF-40\n\(app.debugDescription)")
    }

    func testGivenUndoneStepInContentWhenShakingThenOffersRedoAndUndoAndBothWork() throws {
        try requireShakeRunner()
        let app = launch()
        openNewNote(in: app)
        let content = element(ID.content, in: app)
        type("uno dos", into: content)
        XCTAssertTrue(waitForValue("uno dos", of: content), "Valor: \(String(describing: content.value))")
        tapUndo(in: app)
        XCTAssertTrue(waitForValue("uno ", of: content), "Valor: \(String(describing: content.value))")

        var alert = try shake(in: app)
        XCTAssertEqual(alert.label, "Deshacer", "RF-9")
        XCTAssertEqual(buttonLabels(of: alert), ["Cancelar", "Deshacer", "Rehacer"], "RF-9")
        alert.buttons["Rehacer"].tap()
        XCTAssertTrue(waitForValue("uno dos", of: content), "RF-11: \(String(describing: content.value))")
        XCTAssertTrue(alert.waitForNonExistence(timeout: timeout))

        alert = try shake(in: app)
        alert.buttons["Deshacer"].tap()
        XCTAssertTrue(waitForValue("uno ", of: content), "RF-6: \(String(describing: content.value))")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
    }

    func testGivenNoFieldFocusedWhenShakingAndChoosingUndoThenUndoesCheckboxAndShowsKeyboard() throws {
        try requireShakeRunner()
        let app = launch()
        openNote(titled: "La compra", in: app)
        let checkbox = element(ID.taskCheckbox(0), in: app)
        XCTAssertTrue(checkbox.waitForExistence(timeout: timeout), app.debugDescription)
        checkbox.tap()
        XCTAssertTrue(wait(for: "value == 'completada'", on: checkbox), app.debugDescription)
        XCTAssertEqual(app.keyboards.count, 0)

        let alert = try shake(in: app)
        XCTAssertEqual(alert.label, "Deshacer", "RF-9")
        XCTAssertEqual(app.keyboards.count, 0, "Agitar no muestra el teclado por sí solo")
        alert.buttons["Deshacer"].tap()

        XCTAssertTrue(wait(for: "value == 'pendiente'", on: checkbox), "RF-6\n\(app.debugDescription)")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: timeout), "RF-43\n\(app.debugDescription)")
    }

    func testGivenNothingToUndoWhenShakingThenNoAlertAndNoteIsUnchanged() throws {
        try requireShakeRunner()
        let app = launch()
        openNote(titled: "Ideas sueltas", in: app)

        try shake(in: app, expectingAlert: false)

        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 5), "CL-24\n\(app.debugDescription)")
        XCTAssertEqual(element(ID.titleField, in: app).value as? String, "Ideas sueltas")
        XCTAssertEqual(element(ID.content, in: app).value as? String, "Un café, una libreta y tiempo para crear.")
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

    /// Marco de cada tarjeta, por etiqueta, en una sola consulta.
    private func cardFrames(in app: XCUIApplication) -> [String: CGRect] {
        let snapshots = (try? app.snapshot().children) ?? []
        var frames: [String: CGRect] = [:]
        var pending = snapshots
        while let next = pending.popLast() {
            if next.identifier == ID.listCard { frames[next.label] = next.frame }
            pending.append(contentsOf: next.children)
        }
        return frames
    }

    /// Comprueba que están las mismas tarjetas (misma etiqueta, que incluye la fecha), con el mismo tamaño
    /// y la misma `x`, y a la misma altura respecto a la tarjeta de referencia.
    private func assertSameLayout(
        _ frames: [String: CGRect], _ expected: [String: CGRect], relativeToCardTitled title: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let tolerance: CGFloat = 0.5
        XCTAssertEqual(frames.keys.sorted(), expected.keys.sorted(), "RF-52: mismas tarjetas", file: file, line: line)
        guard let reference = frames.first(where: { $0.key.hasPrefix(title) })?.value,
            let expectedReference = expected.first(where: { $0.key.hasPrefix(title) })?.value
        else {
            XCTFail("Falta la tarjeta de referencia «\(title)»", file: file, line: line)
            return
        }
        for (label, old) in expected {
            guard let new = frames[label] else { continue }
            let message = "RF-52: la tarjeta no cambia de sitio: \(label)\nAntes: \(old)\nDespués: \(new)"
            XCTAssertEqual(new.minX, old.minX, accuracy: tolerance, message, file: file, line: line)
            XCTAssertEqual(
                new.minY - reference.minY, old.minY - expectedReference.minY, accuracy: tolerance, message,
                file: file, line: line)
            XCTAssertEqual(new.width, old.width, accuracy: tolerance, message, file: file, line: line)
            XCTAssertEqual(new.height, old.height, accuracy: tolerance, message, file: file, line: line)
        }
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

    /// Toca la tarjeta cerca de su borde superior, después de desplazar la lista si hace falta: con la
    /// fila de filtros de la spec 009 las últimas tarjetas quedan bajo el borde inferior, y "Nueva nota",
    /// el aviso "Deshacer" y el teclado flotan sobre la lista (un toque ahí abriría una nota nueva o
    /// desharía el borrado en lugar de abrir la tarjeta).
    private func tapOnScreen(_ card: XCUIElement, in app: XCUIApplication) {
        let tapOffset: CGFloat = 24
        let margin: CGFloat = 8
        let window = app.windows.firstMatch.frame
        let floating = [
            element(ID.newNoteButton, in: app), element(ID.listUndoBanner, in: app), app.keyboards.firstMatch,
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

    /// Nota con una tarea «Arriba» en la primera línea y muchas líneas de texto debajo, para que la
    /// tarea quede fuera de la pantalla al desplazarse al final. Intro en una tarea vacía sale de
    /// la lista (spec 007, RF-16).
    private func createLongNoteWithTaskOnTop(titled title: String, in app: XCUIApplication) {
        openNewNote(in: app)
        type(title, into: element(ID.titleField, in: app))
        let content = element(ID.content, in: app)
        content.tap()
        let checklistButton = element(ID.checklistButton, in: app)
        XCTAssertTrue(wait(for: "enabled == true", on: checklistButton), app.debugDescription)
        checklistButton.tap()
        XCTAssertTrue(element(ID.taskCheckbox(0), in: app).waitForExistence(timeout: timeout), app.debugDescription)
        let lines = (1...30).map { "Línea \($0)" }.joined(separator: "\n")
        content.typeText("Arriba\n\n" + lines)
        XCTAssertTrue(
            waitForValue("Arriba\n" + lines, of: content), "Valor: \(String(describing: content.value))"
        )
        XCTAssertFalse(element(ID.taskCheckbox(1), in: app).exists)
    }

    /// Selecciona la palabra del cursor con «Seleccionar» del menú de edición, que aparece al tocar
    /// sobre el cursor (al final del texto). Con texto en el portapapeles el menú ofrece «Pegar» y
    /// «Seleccionar», sin «Seleccionar todo».
    private func selectWordAtCursor(in field: XCUIElement, app: XCUIApplication) {
        let item = menuItem(["Select", "Seleccionar"], in: app)
        for _ in 1...3 where !item.exists {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
            _ = item.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(item.exists, "No apareció \"Seleccionar\".\n\(app.debugDescription)")
        item.tap()
    }

    private func menuItem(_ labels: [String], in app: XCUIApplication) -> XCUIElement {
        app.menuItems.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
    }

    /// Toca una opción del menú de edición que ya está abierto (tras «Seleccionar»).
    private func tapMenuItem(_ labels: [String], in app: XCUIApplication) {
        let item = menuItem(labels, in: app)
        XCTAssertTrue(item.waitForExistence(timeout: timeout), "No apareció \(labels).\n\(app.debugDescription)")
        item.tap()
    }

    /// Abre el menú ⋯ y elige "Eliminar nota". El menú se anima: si el toque llega antes de que
    /// la opción responda, el menú sigue abierto y se vuelve a tocar (ver `NoteDeletionUITests`).
    private func tapDeleteInMoreMenu(in app: XCUIApplication) {
        let moreButton = element(ID.moreButton, in: app)
        let deleteItem = element(ID.deleteMenuItem, in: app)
        for _ in 1...3 {
            if !deleteItem.exists {
                XCTAssertTrue(wait(for: "hittable == true", on: moreButton), app.debugDescription)
                moreButton.tap()
            }
            if wait(for: "exists == true AND hittable == true", on: deleteItem) {
                deleteItem.tap()
            }
            if element(ID.titleField, in: app).waitForNonExistence(timeout: 3) { return }
        }
        XCTFail("\"Eliminar nota\" no cerró el editor.\n\(app.debugDescription)")
    }

    /// ⌘Z (`[.command]`) o ⇧⌘Z (`[.command, .shift]`) con teclado físico sobre el campo enfocado,
    /// o sobre la app si no hay ninguno. Antes envía ⌘B, que el editor ignora (spec 006, RF-22),
    /// porque el primer evento de teclado físico se puede perder (ver la documentación de la clase).
    private func pressShortcut(_ modifiers: XCUIElement.KeyModifierFlags, on target: XCUIElement) {
        let before = target.value as? String
        target.typeKey("b", modifierFlags: .command)
        XCTAssertEqual(target.value as? String, before, "⌘B no debe cambiar la nota")
        target.typeKey("z", modifierFlags: modifiers)
    }

    /// Carpeta del ejecutor de agitar; sin ella la prueba se salta antes de lanzar la app.
    @discardableResult
    private func requireShakeRunner() throws -> URL {
        guard let directory = ProcessInfo.processInfo.environment[Self.shakeDirectoryVariable] else {
            throw XCTSkip(
                "Agitar necesita el ejecutor externo: TEST_RUNNER_\(Self.shakeDirectoryVariable)=<carpeta> "
                    + "y el bucle de simctl (ver la documentación de NoteUndoUITests)"
            )
        }
        return URL(fileURLWithPath: directory)
    }

    /// Pide una agitación al ejecutor externo y espera la alerta del sistema (salvo
    /// `expectingAlert: false`, que solo espera a que la agitación se haya enviado).
    @discardableResult
    private func shake(
        in app: XCUIApplication,
        expectingAlert: Bool = true,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> XCUIElement {
        let request = try requireShakeRunner().appendingPathComponent("request")
        try Data().write(to: request)
        XCTAssertTrue(
            waitUntil(timeout: 15) { !FileManager.default.fileExists(atPath: request.path) },
            "El ejecutor de agitar no recogió la petición en \(request.path)", file: file, line: line
        )
        let alert = app.alerts.firstMatch
        if expectingAlert {
            XCTAssertTrue(
                alert.waitForExistence(timeout: 20), "No apareció la alerta de agitar.\n\(app.debugDescription)",
                file: file, line: line
            )
        }
        return alert
    }

    private func buttonLabels(of alert: XCUIElement) -> [String] {
        alert.buttons.allElementsBoundByIndex.map(\.label).sorted()
    }

    private func hasFocus(_ element: XCUIElement) -> Bool {
        (element.value(forKey: "hasKeyboardFocus") as? Bool) ?? false
    }

    /// El centro del elemento está dentro del área visible del editor.
    private func isVisible(_ element: XCUIElement, in scrollView: XCUIElement) -> Bool {
        let frame = element.frame
        return scrollView.frame.contains(CGPoint(x: frame.midX, y: frame.midY))
    }

    private func waitForValue(_ value: String, of element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "value == %@", value)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// El valor no cambia durante 2 s.
    private func valueStays(_ value: String, of element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "value != %@", value)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: 2) == .timedOut && element.value as? String == value
    }

    private func wait(for format: String, on element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func waitUntil(timeout: TimeInterval? = nil, _ condition: @escaping () -> Bool) -> Bool {
        let predicate = NSPredicate { _, _ in condition() }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        return XCTWaiter().wait(for: [expectation], timeout: timeout ?? self.timeout) == .completed
    }
}
