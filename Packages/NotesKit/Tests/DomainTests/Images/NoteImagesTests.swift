import Testing

@testable import Domain

/// Reglas de las imágenes dentro del contenido (spec 010, plan D-2 a D-4).
struct NoteImagesTests {
    private let image = NoteImage.fixture()
    private let other = NoteImage.fixture(pixelWidth: 32, pixelHeight: 32)

    // MARK: - Bloques ↔ contenido (D-2)

    @Test(
        "given blocks with images between text and tasks when converted to content and back then blocks are unchanged"
    )
    func blocksRoundTrip() {
        let blocks: [NoteBlock] = [
            .text(.styled(("Recibo", .bold), (" de hoy", []))),
            .image(image),
            .task(NoteTask(text: "Pagar", isDone: true)),
            .image(other),
            .text("Fin"),
        ]

        let content = NoteContent(blocks: blocks)

        #expect(content.blocks == blocks)
    }

    @Test("given an image block when converted to content then it is a line with only U+FFFC of kind image")
    func imageBlockBecomesMarkerLine() {
        let content = NoteContent(blocks: [.text("Antes"), .image(image), .text("Después")])

        #expect(content.lines == ["Antes", .imageMarker, "Después"])
        #expect(content.lineKinds == [.text, .image(image), .text])
        #expect(content.lineKinds[1].isTask == false)
        #expect(content.lineKinds[1].isImage)
    }

    @Test("given two images in a row when converted to blocks then each is its own block without text between")
    func consecutiveImagesStaySeparateBlocks() {
        let content = NoteContent.lines((.imageMarker, .image(image)), (.imageMarker, .image(other)), ("", .text))

        #expect(content.blocks == [.image(image), .image(other), .text("")])
    }

    @Test("given content with images when listing images then returns them in order")
    func imagesInOrder() {
        let content = NoteContent(blocks: [.image(other), .text("a"), .image(image)])

        #expect(NoteImages.images(in: content) == [other, image])
    }

    @Test("given note with images when reading imageIDs then returns the id of each image")
    func noteImageIDs() {
        let note = Note.fixture(blocks: [.text("a"), .image(image), .task(NoteTask(text: "b")), .image(other)])

        #expect(note.imageIDs == [image.id, other.id])
    }

    // MARK: - insert: párrafos (RF-16 a RF-18, RF-22)

    @Test(
        "given cursor in the middle of Llamar mañana when inserting then splits it keeping each part's format and cursor goes to the second part (CL-15)"
    )
    func insertInMiddleSplitsKeepingStyles() {
        let content = NoteContent.lines((.styled(("Llamar ", .underline), ("mañana", .bold)), .text))

        let result = NoteImages.insert(image, at: 7, in: content)

        #expect(
            result.content
                == .lines(
                    (.styled(("Llamar ", .underline)), .text),
                    (.imageMarker, .image(image)),
                    (.styled(("mañana", .bold)), .text)
                ))
        #expect(result.cursor == 10)
    }

    @Test(
        "given cursor at the start of the content when inserting then the image goes first and the text follows without empty lines (CL-3)"
    )
    func insertAtStartOfContent() {
        let content = NoteContent.lines(("Hola", .text))

        let result = NoteImages.insert(image, at: 0, in: content)

        #expect(result.content == .lines((.imageMarker, .image(image)), ("Hola", .text)))
        #expect(result.cursor == 2)
    }

    @Test("given cursor at the start of a later paragraph when inserting then the image goes between the paragraphs")
    func insertAtStartOfLaterParagraph() {
        let content = NoteContent.lines(("Uno", .text), ("Dos", .text))

        let result = NoteImages.insert(image, at: 4, in: content)

        #expect(result.content == .lines(("Uno", .text), (.imageMarker, .image(image)), ("Dos", .text)))
        #expect(result.cursor == 6)
    }

    @Test("given cursor at the end of a paragraph followed by another when inserting then no empty line is created")
    func insertAtEndOfParagraphBeforeAnother() {
        let content = NoteContent.lines(("Hola", .text), ("Adiós", .text))

        let result = NoteImages.insert(image, at: 4, in: content)

        #expect(result.content == .lines(("Hola", .text), (.imageMarker, .image(image)), ("Adiós", .text)))
        #expect(result.cursor == 7)
    }

    @Test(
        "given cursor at the end of the last paragraph when inserting then adds an empty text line after the image with the cursor on it (CL-4)"
    )
    func insertAtEndOfContent() {
        let content = NoteContent.lines(("Hola", .text))

        let result = NoteImages.insert(image, at: 4, in: content)

        #expect(result.content == .lines(("Hola", .text), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 7)
    }

    @Test("given a cursor past the end of the content when inserting then it is clamped to the end")
    func insertWithCursorPastEnd() {
        let content = NoteContent.lines(("Hola", .text))

        let result = NoteImages.insert(image, at: 99, in: content)

        #expect(result.content == .lines(("Hola", .text), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 7)
    }

    @Test("given a negative cursor when inserting then it is clamped to the start")
    func insertWithNegativeCursor() {
        let content = NoteContent.lines(("Hola", .text))

        let result = NoteImages.insert(image, at: -3, in: content)

        #expect(result.content == .lines((.imageMarker, .image(image)), ("Hola", .text)))
        #expect(result.cursor == 2)
    }

    @Test("given cursor in an empty text line between paragraphs when inserting then the empty line becomes the image")
    func insertInEmptyLineBetweenParagraphs() {
        let content = NoteContent.lines(("Uno", .text), ("", .text), ("Dos", .text))

        let result = NoteImages.insert(image, at: 4, in: content)

        #expect(result.content == .lines(("Uno", .text), (.imageMarker, .image(image)), ("Dos", .text)))
        #expect(result.cursor == 6)
    }

    // MARK: - insert: al final (RF-19 a RF-21)

    @Test("given cursor in a task when inserting then the task is unchanged and the image goes at the end (CL-16)")
    func insertInTaskGoesToEnd() {
        let content = NoteContent.lines(("Leche", .pending), ("Pan", .done))

        let result = NoteImages.insert(image, at: 2, in: content)

        #expect(
            result.content
                == .lines(("Leche", .pending), ("Pan", .done), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 12)
    }

    @Test("given nil cursor when inserting then the image goes at the end and the cursor after it (CL-17)")
    func insertWithNilCursorGoesToEnd() {
        let content = NoteContent.lines(("Uno", .text), ("Dos", .text))

        let result = NoteImages.insert(image, at: nil, in: content)

        #expect(
            result.content == .lines(("Uno", .text), ("Dos", .text), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 10)
    }

    @Test("given nil cursor and a trailing empty text line when inserting then reuses that line for the image")
    func insertWithNilCursorReusesTrailingEmptyLine() {
        let content = NoteContent.lines(("Hola", .text), ("", .text))

        let result = NoteImages.insert(image, at: nil, in: content)

        #expect(result.content == .lines(("Hola", .text), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 7)
    }

    @Test("given nil cursor and a trailing empty task when inserting then the task stays and the image goes after it")
    func insertWithNilCursorKeepsTrailingEmptyTask() {
        let content = NoteContent.lines(("Leche", .pending), ("", .pending))

        let result = NoteImages.insert(image, at: nil, in: content)

        #expect(
            result.content
                == .lines(("Leche", .pending), ("", .pending), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 9)
    }

    @Test("given empty content when inserting with nil cursor then content is the image and an empty line")
    func insertInEmptyContentWithNilCursor() {
        let result = NoteImages.insert(image, at: nil, in: NoteContent(blocks: []))

        #expect(result.content == .lines((.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 2)
    }

    @Test("given empty content when inserting at cursor zero then content is the image and an empty line")
    func insertInEmptyContentAtZero() {
        let result = NoteImages.insert(image, at: 0, in: NoteContent(blocks: []))

        #expect(result.content == .lines((.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 2)
    }

    @Test("given cursor on an image line when inserting then the new image goes at the end")
    func insertOnImageLineGoesToEnd() {
        let content = NoteContent.lines((.imageMarker, .image(other)), ("Texto", .text))

        let result = NoteImages.insert(image, at: 0, in: content)

        #expect(
            result.content
                == .lines(
                    (.imageMarker, .image(other)), ("Texto", .text), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 10)
    }

    // MARK: - insert: varias imágenes (RF-24)

    @Test(
        "given an image just inserted when inserting another at the returned cursor then they stay one after the other"
    )
    func consecutiveInsertions() {
        let first = NoteImages.insert(other, at: nil, in: NoteContent(blocks: []))

        let result = NoteImages.insert(image, at: first.cursor, in: first.content)

        #expect(result.content == .lines((.imageMarker, .image(other)), (.imageMarker, .image(image)), ("", .text)))
        #expect(result.cursor == 4)
    }

    @Test(
        "given text between two images when inserting before the second one then the existing images keep their place"
    )
    func insertKeepsExistingImages() {
        let content = NoteContent.lines((.imageMarker, .image(other)), ("ab", .text), ("", .text))

        let result = NoteImages.insert(image, at: 3, in: content)

        #expect(
            result.content
                == .lines(
                    (.imageMarker, .image(other)), ("a", .text), (.imageMarker, .image(image)), ("b", .text),
                    ("", .text)))
        #expect(result.cursor == 6)
    }

    // MARK: - remove (RF-33, CL-2)

    @Test("given image between paragraphs when removing it then only its line disappears")
    func removeImageBetweenParagraphs() {
        let content = NoteContent.lines(("Uno", .text), (.imageMarker, .image(image)), ("Dos", .text))

        let result = NoteImages.remove(image.id, from: content)

        #expect(result == .lines(("Uno", .text), ("Dos", .text)))
    }

    @Test("given content with only an image when removing it then content is a single empty text line (CL-2)")
    func removeOnlyImage() {
        let content = NoteContent.lines((.imageMarker, .image(image)), ("", .text))

        let result = NoteImages.remove(image.id, from: content)

        #expect(result == NoteContent(blocks: []))
    }

    @Test("given two images when removing one then the other stays")
    func removeOneOfTwo() {
        let content = NoteContent.lines((.imageMarker, .image(other)), (.imageMarker, .image(image)), ("", .text))

        let result = NoteImages.remove(other.id, from: content)

        #expect(result == .lines((.imageMarker, .image(image)), ("", .text)))
    }

    @Test("given an unknown id when removing then content is unchanged")
    func removeUnknownID() {
        let content = NoteContent.lines(("Uno", .text), (.imageMarker, .image(image)), ("", .text))

        let result = NoteImages.remove(NoteImageID(), from: content)

        #expect(result == content)
    }

    // MARK: - normalize (D-4)

    @Test("given well formed content when normalizing then it is unchanged")
    func normalizeKeepsWellFormedContent() {
        let content = NoteContent.lines(
            (.styled(("Uno", .bold)), .text), (.imageMarker, .image(image)), ("Leche", .done), ("", .text))

        #expect(NoteImages.normalize(content) == content)
    }

    @Test("given text typed after the marker on an image line when normalizing then it moves to its own line below")
    func normalizeMovesTextAfterMarkerBelow() {
        let content = NoteContent(text: "\u{FFFC}abc\nFin", lineKinds: [.image(image), .text])

        let result = NoteImages.normalize(content)

        #expect(result == .lines((.imageMarker, .image(image)), ("abc", .text), ("Fin", .text)))
    }

    @Test("given text typed before the marker on an image line when normalizing then it moves to its own line above")
    func normalizeMovesTextBeforeMarkerAbove() {
        let content = NoteContent(text: "abc\u{FFFC}\nFin", lineKinds: [.image(image), .text])

        let result = NoteImages.normalize(content)

        #expect(result == .lines(("abc", .text), (.imageMarker, .image(image)), ("Fin", .text)))
    }

    @Test("given a stray U+FFFC in a text line when normalizing then it is dropped and the text is kept")
    func normalizeDropsStrayMarker() {
        let content = NoteContent.lines((.styled(("a\u{FFFC}", .bold), ("b", [])), .text))

        let result = NoteImages.normalize(content)

        #expect(result == .lines((.styled(("a", .bold), ("b", [])), .text)))
    }

    @Test("given a styled image line when normalizing then the image line has no format (RF-42)")
    func normalizeUnstylesImageLine() {
        let content = NoteContent.lines((.styled(("\u{FFFC}", .bold)), .image(image)), ("", .text))

        let result = NoteImages.normalize(content)

        #expect(result == .lines((.imageMarker, .image(image)), ("", .text)))
        #expect(result.lines[0].isPlain)
    }

    @Test("given an image as the last line when normalizing then adds an empty text line after it")
    func normalizeAddsTextLineAfterLastImage() {
        let content = NoteContent.lines(("Uno", .text), (.imageMarker, .image(image)))

        let result = NoteImages.normalize(content)

        #expect(result == .lines(("Uno", .text), (.imageMarker, .image(image)), ("", .text)))
    }

    @Test("given an image line that lost its marker when normalizing then it becomes a text line")
    func normalizeTurnsImageLineWithoutMarkerIntoText() {
        let content = NoteContent.lines(("Uno", .text), ("abc", .image(image)))

        let result = NoteImages.normalize(content)

        #expect(result == .lines(("Uno", .text), ("abc", .text)))
    }

    @Test("given empty lines left by the user between paragraphs when normalizing then they are kept")
    func normalizeKeepsUserEmptyLines() {
        let content = NoteContent.lines(("Uno", .text), ("", .text), ("", .text), ("Dos", .text))

        #expect(NoteImages.normalize(content) == content)
    }
}
