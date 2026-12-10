import Testing

@testable import Domain

/// Edición del contenido con imágenes: escribir, borrar, listas de tareas, formato y deshacer
/// (spec 010, RF-31, RF-34, RF-38, RF-42, RF-43; plan D-4).
struct NoteImagesEditingTests {
    private let image = NoteImage.fixture()
    private let other = NoteImage.fixture(pixelWidth: 32, pixelHeight: 32)

    // MARK: - applyEdit (RF-34)

    @Test("given a selection that includes an image when deleting it then the image is deleted with the text (RF-34)")
    func deletingSelectionWithImageRemovesIt() {
        let content = NoteContent.lines(("Uno", .text), (.imageMarker, .image(image)), ("Dos", .text))

        let result = NoteChecklist.applyEdit(replacing: 2..<7, with: NoteText(), in: content)

        #expect(result.content == .lines(("Unos", .text)))
        #expect(result.cursor == 2)
    }

    @Test("given a selection with exactly an image line when deleting it then the next paragraph stays as text")
    func deletingWholeImageLine() {
        let content = NoteContent.lines(("Uno", .text), (.imageMarker, .image(image)), ("Dos", .text))

        let result = NoteChecklist.applyEdit(replacing: 4..<6, with: NoteText(), in: content)

        #expect(result.content == .lines(("Uno", .text), ("Dos", .text)))
        #expect(result.cursor == 4)
    }

    @Test("given a selection with two images when typing over it then both images are deleted")
    func typingOverSelectionWithImages() {
        let content = NoteContent.lines(
            ("Uno", .text), (.imageMarker, .image(image)), (.imageMarker, .image(other)), ("Dos", .text))

        let result = NoteChecklist.applyEdit(replacing: 3..<8, with: "!", in: content)

        #expect(result.content == .lines(("Uno!Dos", .text)))
        #expect(NoteImages.images(in: result.content).isEmpty)
        #expect(result.cursor == 4)
    }

    @Test("given an edit after an image when applied then the image keeps its line")
    func editAfterImageKeepsIt() {
        let content = NoteContent.lines((.imageMarker, .image(image)), ("Hol", .text))

        let result = NoteChecklist.applyEdit(replacing: 5..<5, with: "a", in: content)

        #expect(result.content == .lines((.imageMarker, .image(image)), ("Hola", .text)))
        #expect(result.cursor == 6)
    }

    @Test("given an edit before an image when applied then the image moves with the text and keeps its line")
    func editBeforeImageShiftsIt() {
        let content = NoteContent.lines(("Ho", .text), (.imageMarker, .image(image)), ("", .text))

        let result = NoteChecklist.applyEdit(replacing: 2..<2, with: "la", in: content)

        #expect(result.content == .lines(("Hola", .text), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 4)
    }

    @Test("given cursor right after the marker of an image line when typing then the text goes to its own line below")
    func typingAfterMarkerMovesTextBelow() {
        let content = NoteContent.lines((.imageMarker, .image(image)), ("", .text))

        let result = NoteChecklist.applyEdit(replacing: 1..<1, with: "a", in: content)

        #expect(result.content == .lines((.imageMarker, .image(image)), ("a", .text), ("", .text)))
        #expect(result.cursor == 3)
    }

    @Test("given cursor right before the marker of an image line when typing then the text goes to its own line above")
    func typingBeforeMarkerMovesTextAbove() {
        let content = NoteContent.lines((.imageMarker, .image(image)), ("", .text))

        let result = NoteChecklist.applyEdit(replacing: 0..<0, with: "a", in: content)

        #expect(result.content == .lines(("a", .text), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 1)
    }

    @Test("given pasted text with U+FFFC when applied then the marker is stripped and no image is created")
    func pastedMarkerIsStripped() {
        let content = NoteContent.lines(("Hola", .text))

        let result = NoteChecklist.applyEdit(replacing: 4..<4, with: "x\u{FFFC}y", in: content)

        #expect(result.content == .lines(("Holaxy", .text)))
        #expect(result.cursor == 6)
    }

    // MARK: - deleteBackward (RF-31, CL-5)

    @Test(
        "given cursor at the start of the line after an image when deleting backward then the image is deleted (RF-31)"
    )
    func deleteBackwardAfterImageRemovesIt() {
        let content = NoteContent.lines(("A", .text), (.imageMarker, .image(image)), ("B", .text))

        let result = NoteChecklist.deleteBackward(atStartOf: 2, of: content)

        #expect(result.content == .lines(("A", .text), ("B", .text)))
        #expect(result.cursor == 2)
    }

    @Test("given a task after an image when deleting backward then the task first becomes text and the image stays")
    func deleteBackwardOnTaskAfterImageTurnsTaskIntoText() {
        let content = NoteContent.lines((.imageMarker, .image(image)), ("Leche", .pending))

        let result = NoteChecklist.deleteBackward(atStartOf: 1, of: content)

        #expect(result.content == .lines((.imageMarker, .image(image)), ("Leche", .text)))
        #expect(result.cursor == 2)
    }

    @Test("given two images in a row when deleting backward twice then they are deleted one by one (CL-5)")
    func deleteBackwardRemovesConsecutiveImagesOneByOne() {
        let content = NoteContent.lines((.imageMarker, .image(other)), (.imageMarker, .image(image)), ("", .text))

        let first = NoteChecklist.deleteBackward(atStartOf: 2, of: content)
        let second = NoteChecklist.deleteBackward(
            atStartOf: first.content.line(at: first.cursor), of: first.content)

        #expect(first.content == .lines((.imageMarker, .image(other)), ("", .text)))
        #expect(first.cursor == 2)
        #expect(second.content == NoteContent(blocks: []))
        #expect(second.cursor == 0)
    }

    @Test("given an empty text line above an image when deleting backward at the image then the empty line is deleted")
    func deleteBackwardAtImageRemovesEmptyLineAbove() {
        let content = NoteContent.lines(("A", .text), ("", .text), (.imageMarker, .image(image)), ("", .text))

        let result = NoteChecklist.deleteBackward(atStartOf: 2, of: content)

        #expect(result.content == .lines(("A", .text), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 2)
    }

    @Test("given text above an image when deleting backward at the image then nothing changes")
    func deleteBackwardAtImageBelowTextDoesNothing() {
        let content = NoteContent.lines(("A", .text), (.imageMarker, .image(image)), ("", .text))

        let result = NoteChecklist.deleteBackward(atStartOf: 1, of: content)

        #expect(result.content == content)
        #expect(result.cursor == 1)
    }

    @Test("given an empty task above an image when deleting backward at the image then nothing changes")
    func deleteBackwardAtImageBelowEmptyTaskDoesNothing() {
        let content = NoteContent.lines(("", .pending), (.imageMarker, .image(image)), ("", .text))

        let result = NoteChecklist.deleteBackward(atStartOf: 1, of: content)

        #expect(result.content == content)
        #expect(result.cursor == 0)
    }

    @Test("given an image as the first line when deleting backward at it then nothing changes")
    func deleteBackwardAtFirstImageDoesNothing() {
        let content = NoteContent.lines((.imageMarker, .image(image)), ("", .text))

        let result = NoteChecklist.deleteBackward(atStartOf: 0, of: content)

        #expect(result.content == content)
        #expect(result.cursor == 0)
    }

    // MARK: - toggleTasks (RF-43)

    @Test(
        "given a selection over text and an image when toggling tasks then the image is not turned into a task (RF-43)"
    )
    func toggleTasksSkipsImages() {
        let content = NoteContent.lines(("A", .text), (.imageMarker, .image(image)), ("B", .text))

        let result = NoteChecklist.toggleTasks(in: 0..<5, of: content)

        #expect(result == .lines(("A", .pending), (.imageMarker, .image(image)), ("B", .pending)))
    }

    @Test("given the cursor on an image line when toggling tasks then nothing changes")
    func toggleTasksOnImageDoesNothing() {
        let content = NoteContent.lines(("A", .text), (.imageMarker, .image(image)), ("B", .text))

        let result = NoteChecklist.toggleTasks(in: 2..<2, of: content)

        #expect(result == content)
    }

    @Test("given a selection over tasks and an image when toggling tasks then tasks become text and the image stays")
    func toggleTasksAllTasksAroundImageBecomeText() {
        let content = NoteContent.lines(("A", .done), (.imageMarker, .image(image)), ("B", .pending))

        let result = NoteChecklist.toggleTasks(in: 0..<5, of: content)

        #expect(result == .lines(("A", .text), (.imageMarker, .image(image)), ("B", .text)))
    }

    // MARK: - Formato (RF-42)

    @Test("given a selection with an image when applying bold and normalizing then only the text is bold (RF-42)")
    func boldOnSelectionWithImageStylesOnlyText() {
        let content = NoteContent.lines(("Uno", .text), (.imageMarker, .image(image)), ("Dos", .text))
        let all = 0..<content.text.length

        let formatted = NoteFormatting.toggle(.bold, in: all, of: content.text)
        let result = NoteImages.normalize(NoteContent(text: formatted, lineKinds: content.lineKinds))

        #expect(
            result
                == .lines(
                    (.styled(("Uno", .bold)), .text), (.imageMarker, .image(image)), (.styled(("Dos", .bold)), .text)))
    }

    @Test("given bold text around an image when reading the format of the whole selection then bold is active")
    func boldAroundImageIsFullyApplied() {
        let content = NoteContent.lines(
            (.styled(("Uno", .bold)), .text), (.imageMarker, .image(image)), (.styled(("Dos", .bold)), .text))

        let styles = NoteFormatting.fullyApplied(in: 0..<content.text.length, of: content.text)

        #expect(styles.contains(.bold))
    }

    // MARK: - Deshacer (RF-38, CL-9, CL-19)

    @Test("given an image that split a paragraph when undoing the insertion then the paragraph is joined again (CL-19)")
    func undoInsertionJoinsParagraph() throws {
        let content = NoteContent.lines((.styled(("Llamar ", []), ("mañana", .bold)), .text))
        let inserted = NoteImages.insert(image, at: 7, in: content)
        let before = NoteEditSnapshot(title: "Hoy", content: content, cursor: .content(7..<7))
        let after = NoteEditSnapshot(
            title: "Hoy", content: inserted.content, cursor: .content(inserted.cursor..<inserted.cursor))
        let history = NoteUndo.recordStandalone(before: before, after: after, in: NoteUndoHistory())

        let undone = try #require(NoteUndo.undo(history))
        let redone = try #require(NoteUndo.redo(undone.history))

        #expect(undone.snapshot.content == content)
        #expect(undone.snapshot.content.lines == [.styled(("Llamar ", []), ("mañana", .bold))])
        #expect(redone.snapshot.content == inserted.content)
    }
}
