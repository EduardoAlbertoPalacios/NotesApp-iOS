import Testing

@testable import Domain

/// Reglas para compartir una nota (spec 013, plan D-1, D-2).
struct NoteSharingTests {
    private let empty = NoteContent.lines(("", .text))

    // MARK: - text: título y contenido

    @Test("given title and content when building shared text then joins them with a blank line (RF-11)")
    func titleAndContent() {
        let content = NoteContent.lines(("Leche", .text), ("Pan", .text))

        let text = NoteSharing.text(title: "Compras", content: content)

        #expect(text == "Compras\n\nLeche\nPan")
    }

    @Test("given only title when building shared text then returns only the title (RF-12)")
    func onlyTitle() {
        let text = NoteSharing.text(title: "Compras", content: empty)

        #expect(text == "Compras")
    }

    @Test(
        "given only content when building shared text then returns only the content without placeholder title (RF-13)"
    )
    func onlyContent() {
        let content = NoteContent.lines(("Leche", .text))

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "Leche")
    }

    @Test("given title with surrounding spaces and newlines when building shared text then title is trimmed")
    func titleIsTrimmed() {
        let content = NoteContent.lines(("Leche", .text))

        let text = NoteSharing.text(title: "  Compras \n", content: content)

        #expect(text == "Compras\n\nLeche")
    }

    @Test("given whitespace title and content when building shared text then returns only the content")
    func whitespaceTitleCountsAsEmpty() {
        let content = NoteContent.lines(("Leche", .text))

        let text = NoteSharing.text(title: " \n\t", content: content)

        #expect(text == "Leche")
    }

    @Test("given title and whitespace-only content when building shared text then returns only the title")
    func whitespaceContentCountsAsEmpty() {
        let content = NoteContent.lines(("  ", .text), ("", .text), (" \t", .text))

        let text = NoteSharing.text(title: "Compras", content: content)

        #expect(text == "Compras")
    }

    @Test("given empty title and empty content when building shared text then returns nil")
    func emptyTitleAndContent() {
        #expect(NoteSharing.text(title: "", content: empty) == nil)
    }

    @Test("given whitespace title and whitespace content when building shared text then returns nil")
    func whitespaceTitleAndContent() {
        let content = NoteContent.lines(("  ", .text), ("", .text))

        #expect(NoteSharing.text(title: "  \n ", content: content) == nil)
    }

    // MARK: - text: tareas

    @Test("given pending and done tasks when building shared text then prefixes them with ☐ and ☑ (RF-14, RF-15)")
    func tasksArePrefixed() {
        let content = NoteContent.lines(("Lista", .text), ("Leche", .pending), ("Pan", .done))

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "Lista\n☐ Leche\n☑ Pan")
    }

    @Test("given empty pending and done tasks when building shared text then keeps their prefixes alone")
    func emptyTasksKeepPrefix() {
        let content = NoteContent.lines(("Leche", .pending), ("", .pending), ("", .done))

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "☐ Leche\n☐ \n☑ ")
    }

    @Test("given content with only an empty task when building shared text then shares the task prefix")
    func onlyEmptyTaskIsShared() {
        let content = NoteContent.lines(("", .pending))

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "☐ ")
    }

    @Test("given empty tasks surrounded by blank lines when building shared text then blank lines are trimmed")
    func emptyTasksAreNotTrimmed() {
        let content = NoteContent.lines(("", .text), ("", .done), ("", .text))

        let text = NoteSharing.text(title: "Compras", content: content)

        #expect(text == "Compras\n\n☑ ")
    }

    // MARK: - text: formato

    @Test("given formatted runs in text and tasks when building shared text then shares plain text (RF-16)")
    func formattingIsDropped() {
        let content = NoteContent.lines(
            (.styled(("Reu", .bold), ("nión", [.underline, .strikethrough])), .text),
            (.styled(("Le", .strikethrough), ("che", [])), .done)
        )

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "Reunión\n☑ Leche")
    }

    // MARK: - text: imágenes y líneas en blanco

    @Test("given image at the start when building shared text then omits it without a leading gap (RF-17)")
    func imageAtStartIsOmitted() {
        let content = NoteContent.lines((.imageMarker, .image(.fixture())), ("Hola", .text))

        let text = NoteSharing.text(title: "Viaje", content: content)

        #expect(text == "Viaje\n\nHola")
    }

    @Test("given image between text lines when building shared text then omits its line (RF-17)")
    func imageInMiddleIsOmitted() {
        let content = NoteContent.lines(("Uno", .text), (.imageMarker, .image(.fixture())), ("Dos", .text))

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "Uno\nDos")
    }

    @Test(
        "given image at the end followed by an empty line when building shared text then omits it without a trailing gap"
    )
    func imageAtEndIsOmitted() {
        let content = NoteContent.lines(("Hola", .text), (.imageMarker, .image(.fixture())), ("", .text))

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "Hola")
    }

    @Test("given blank text lines between paragraphs when building shared text then keeps them")
    func interiorBlankLinesAreKept() {
        let content = NoteContent.lines(("Uno", .text), ("", .text), ("", .text), ("Dos", .text))

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "Uno\n\n\nDos")
    }

    @Test("given blank lines around an image between paragraphs when building shared text then keeps the blank lines")
    func blankLinesAroundInteriorImageAreKept() {
        let content = NoteContent.lines(
            ("Uno", .text), ("", .text), (.imageMarker, .image(.fixture())), ("Dos", .text))

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "Uno\n\nDos")
    }

    @Test("given leading and trailing blank text lines when building shared text then trims them (D-2)")
    func leadingAndTrailingBlankLinesAreTrimmed() {
        let content = NoteContent.lines(
            ("", .text), ("  ", .text), ("Hola", .text), ("", .text), (" ", .text))

        let text = NoteSharing.text(title: "Saludo", content: content)

        #expect(text == "Saludo\n\nHola")
    }

    @Test("given content with only images when building shared text then returns nil")
    func onlyImagesHasNoText() {
        let content = NoteContent.lines((.imageMarker, .image(.fixture())), ("", .text))

        #expect(NoteSharing.text(title: "", content: content) == nil)
    }

    @Test("given content built from stored blocks with an image when building shared text then omits the image")
    func contentFromBlocks() {
        let content = NoteContent(blocks: [.text("Uno"), .image(.fixture()), .text("Dos")])

        let text = NoteSharing.text(title: "", content: content)

        #expect(text == "Uno\nDos")
    }

    // MARK: - subject

    @Test("given title with surrounding whitespace when building subject then returns the trimmed title (RF-19)")
    func subjectIsTrimmedTitle() {
        #expect(NoteSharing.subject(title: " Compras\n") == "Compras")
    }

    @Test("given empty title when building subject then returns nil")
    func subjectWithoutTitle() {
        #expect(NoteSharing.subject(title: "") == nil)
    }

    @Test("given whitespace title when building subject then returns nil")
    func subjectWithWhitespaceTitle() {
        #expect(NoteSharing.subject(title: " \n\t ") == nil)
    }

    // MARK: - images

    @Test("given several images when listing shared images then returns them in content order (RF-20, RF-21)")
    func imagesInContentOrder() {
        let first = NoteImage.fixture()
        let second = NoteImage.fixture(pixelWidth: 640, pixelHeight: 480)
        let third = NoteImage.fixture()
        let content = NoteContent.lines(
            (.imageMarker, .image(first)), ("Uno", .text), (.imageMarker, .image(second)),
            ("", .pending), (.imageMarker, .image(third)), ("", .text))

        let images = NoteSharing.images(in: content)

        #expect(images == [first, second, third])
    }

    @Test("given content without images when listing shared images then returns empty")
    func noImages() {
        let content = NoteContent.lines(("Uno", .text), ("Dos", .done))

        #expect(NoteSharing.images(in: content).isEmpty)
    }

    // MARK: - canShare

    @Test("given empty title and content when checking canShare then returns false (RF-2)")
    func cannotShareEmptyNote() {
        #expect(NoteSharing.canShare(title: "", content: empty) == false)
    }

    @Test("given whitespace title and whitespace content when checking canShare then returns false")
    func cannotShareWhitespaceNote() {
        let content = NoteContent.lines((" ", .text), ("", .text), ("\t", .text))

        #expect(NoteSharing.canShare(title: "  \n", content: content) == false)
    }

    @Test("given only title when checking canShare then returns true (RF-3)")
    func canShareOnlyTitle() {
        #expect(NoteSharing.canShare(title: "Compras", content: empty))
    }

    @Test("given only content when checking canShare then returns true")
    func canShareOnlyContent() {
        #expect(NoteSharing.canShare(title: "", content: .lines(("Leche", .text))))
    }

    @Test("given only an image when checking canShare then returns true")
    func canShareOnlyImage() {
        let content = NoteContent.lines((.imageMarker, .image(.fixture())), ("", .text))

        #expect(NoteSharing.canShare(title: "", content: content))
    }

    @Test("given only an empty task when checking canShare then returns true")
    func canShareOnlyEmptyTask() {
        #expect(NoteSharing.canShare(title: "", content: .lines(("", .pending))))
    }
}
