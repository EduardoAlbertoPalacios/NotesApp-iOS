import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Imágenes en el editor (spec 010; plan D-15, D-17, D-19 a D-21; T-20): diálogo de origen,
/// cámara, inserción en la posición correcta, errores, borrado, deshacer y guardado automático.
/// Las reglas puras de `NoteImages` se prueban en `DomainTests`.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelImageTests {
    private let clock = ManualClock()
    private let repository = FakeNoteRepository()
    private let image = NoteImage.fixture()
    private let savedAt = Date.fixture.addingTimeInterval(120)

    private func makeViewModel(
        _ destination: NoteEditorTarget = .newNote(category: nil),
        imageRepository: FakeNoteImageRepository? = nil,
        cameraAccess: FakeCameraAccess = FakeCameraAccess()
    ) -> NoteEditorViewModel {
        let images = imageRepository ?? FakeNoteImageRepository(importResult: image)
        return NoteEditorViewModel(
            destination: destination,
            saveNote: SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(savedAt)),
            deleteNote: DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(.fixture)),
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: FakeSettingsRepository()),
            getAutosave: GetAutosaveUseCase(settings: FakeSettingsRepository(isAutosaveEnabled: true)),
            keepDraft: KeepNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            discardDraft: DiscardNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            importImage: ImportNoteImageUseCase(repository: images),
            loadImageData: LoadNoteImageDataUseCase(repository: images),
            cameraAccess: cameraAccess,
            clock: clock,
            dateProvider: FixedDateProvider(.fixture)
        )
    }

    /// Editor de una nota existente con `blocks`.
    private func makeNoteViewModel(
        _ blocks: [NoteBlock],
        imageRepository: FakeNoteImageRepository? = nil
    ) -> (NoteEditorViewModel, Note) {
        let note = Note.fixture(title: "Compras", blocks: blocks)
        return (makeViewModel(.note(note), imageRepository: imageRepository), note)
    }

    /// Como `FormattedTextView`: el contenido toma el foco y avisa de dónde queda el cursor.
    private func focusContent(_ viewModel: NoteEditorViewModel, at selection: Range<Int>) {
        viewModel.send(.fieldFocused(.content))
        viewModel.send(.selectionChanged(selection))
    }

    private func focusTitle(_ viewModel: NoteEditorViewModel, at selection: Range<Int>) {
        viewModel.send(.fieldFocused(.title))
        viewModel.send(.titleSelectionChanged(selection))
    }

    /// Escribe `text` en el contenido una pulsación cada vez, como `FormattedTextView`.
    private func typeInContent(_ text: String, _ viewModel: NoteEditorViewModel) {
        for character in text {
            guard let selection = viewModel.state.selection else {
                Issue.record("El contenido no tiene el cursor")
                return
            }
            let typed = String(character)
            let plain = viewModel.state.content.text.plainText as NSString
            let result = plain.replacingCharacters(in: NSRange(selection), with: typed)
            let cursor = selection.lowerBound + typed.utf16.count
            viewModel.send(.contentChanged(plainText: result, selection: cursor..<cursor))
        }
    }

    /// Botón "Imagen", "Fototeca" y elegir una foto. Antes de elegirla, la fototeca quita el foco
    /// al campo, como en la app.
    private func pickFromLibrary(_ viewModel: NoteEditorViewModel) {
        viewModel.send(.imageButtonTapped)
        viewModel.send(.imageSourceChosen(.library))
        if let field = viewModel.state.focusedField { viewModel.send(.fieldUnfocused(field)) }
        viewModel.send(.imagePicked(.imageFixture))
    }

    /// Espera a que la imagen esté en el contenido.
    private func waitForImage(_ viewModel: NoteEditorViewModel) async {
        await waitUntil { NoteImages.images(in: viewModel.state.content).contains(image) }
    }

    /// "Llamar mañana" partido por la imagen (CL-15).
    private var splitContent: NoteContent {
        .lines((NoteText("Llamar "), .text), (.imageMarker, .image(image)), (NoteText("mañana"), .text))
    }

    // MARK: - Botón "Imagen" y diálogo de origen (RF-1 a RF-3)

    @Test("given a new editor when nothing happened then no image dialog, picker or alert is shown")
    func initialImageState() {
        let viewModel = makeViewModel()

        #expect(viewModel.state.isImageSourceDialogPresented == false)
        #expect(viewModel.state.imagePicker == nil)
        #expect(viewModel.state.imageAlert == nil)
    }

    @Test(
        "given any focus when the image button is tapped then the source dialog opens without changing the note (RF-1)")
    func imageButtonOpensDialog() {
        let (viewModel, note) = makeNoteViewModel([.text("Llamar mañana")])
        focusContent(viewModel, at: 7..<7)

        viewModel.send(.imageButtonTapped)

        #expect(viewModel.state.isImageSourceDialogPresented)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given the source dialog open when it is dismissed then it closes and the note does not change (RF-3)")
    func dialogDismissedChangesNothing() async {
        let (viewModel, note) = makeNoteViewModel([.text("Llamar mañana")])
        viewModel.send(.imageButtonTapped)

        viewModel.send(.imageSourceDialogDismissed)
        await yieldMany()

        #expect(viewModel.state.isImageSourceDialogPresented == false)
        #expect(viewModel.state.imagePicker == nil)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(clock.sleeperCount == 0)
    }

    @Test("given the source dialog when library is chosen then the dialog closes and the photo library opens (RF-4)")
    func libraryChosenOpensLibrary() {
        let viewModel = makeViewModel()
        viewModel.send(.imageButtonTapped)

        viewModel.send(.imageSourceChosen(.library))

        #expect(viewModel.state.isImageSourceDialogPresented == false)
        #expect(viewModel.state.imagePicker == .library)
    }

    @Test("given camera access when camera is chosen then the dialog closes and the camera opens (RF-8)")
    func cameraChosenWithAccessOpensCamera() async {
        let camera = FakeCameraAccess(isGranted: true)
        let viewModel = makeViewModel(cameraAccess: camera)
        viewModel.send(.imageButtonTapped)

        viewModel.send(.imageSourceChosen(.camera))
        await waitUntil { viewModel.state.imagePicker != nil }

        #expect(viewModel.state.isImageSourceDialogPresented == false)
        #expect(viewModel.state.imagePicker == .camera)
        #expect(viewModel.state.imageAlert == nil)
        #expect(camera.requestCount == 1)
    }

    @Test("given camera access denied when camera is chosen then shows the camera denied alert and no picker (RF-11)")
    func cameraChosenWithoutAccessShowsAlert() async {
        let note = Note.fixture(blocks: [.text("Hola")])
        let viewModel = makeViewModel(.note(note), cameraAccess: FakeCameraAccess(isGranted: false))
        viewModel.send(.imageButtonTapped)

        viewModel.send(.imageSourceChosen(.camera))
        await waitUntil { viewModel.state.imageAlert != nil }

        #expect(viewModel.state.imageAlert == .cameraDenied)
        #expect(viewModel.state.imagePicker == nil)
        #expect(viewModel.state.isImageSourceDialogPresented == false)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
    }

    @Test(
        "given a picker open when it is dismissed without an image then it closes and the note does not change (RF-7, RF-10)"
    )
    func pickerDismissedChangesNothing() async {
        let imageRepository = FakeNoteImageRepository(importResult: image)
        let (viewModel, note) = makeNoteViewModel([.text("Hola")], imageRepository: imageRepository)
        viewModel.send(.imageButtonTapped)
        viewModel.send(.imageSourceChosen(.library))

        viewModel.send(.imagePickerDismissed)
        await yieldMany()

        #expect(viewModel.state.imagePicker == nil)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(imageRepository.importedData.isEmpty)
        #expect(clock.sleeperCount == 0)
    }

    // MARK: - Posición de la imagen (RF-16 a RF-22)

    @Test(
        "given the cursor in the middle of a paragraph when a photo is picked then splits it around the image (RF-17, CL-15)"
    )
    func pickedImageSplitsParagraphAtRememberedCursor() async {
        let imageRepository = FakeNoteImageRepository(importResult: image)
        let (viewModel, _) = makeNoteViewModel([.text("Llamar mañana")], imageRepository: imageRepository)
        focusContent(viewModel, at: 7..<7)

        pickFromLibrary(viewModel)
        await waitForImage(viewModel)

        #expect(viewModel.state.content == splitContent)
        #expect(viewModel.state.imagePicker == nil)
        #expect(imageRepository.importedData == [.imageFixture])
    }

    @Test(
        "given the cursor moved after tapping the image button when a photo is picked then uses the cursor at the tap")
    func pickedImageUsesCursorFromButtonTap() async {
        let (viewModel, _) = makeNoteViewModel([.text("Llamar mañana")])
        focusContent(viewModel, at: 7..<7)

        viewModel.send(.imageButtonTapped)
        viewModel.send(.selectionChanged(0..<0))
        viewModel.send(.imageSourceChosen(.library))
        viewModel.send(.imagePicked(.imageFixture))
        await waitForImage(viewModel)

        #expect(viewModel.state.content == splitContent)
    }

    @Test(
        "given the cursor at the start of the content when a photo is picked then the text stays after the image (CL-3)"
    )
    func pickedImageAtStart() async {
        let (viewModel, _) = makeNoteViewModel([.text("Hola")])
        focusContent(viewModel, at: 0..<0)

        pickFromLibrary(viewModel)
        await waitForImage(viewModel)

        #expect(viewModel.state.content == .lines((.imageMarker, .image(image)), (NoteText("Hola"), .text)))
        #expect(viewModel.state.selection == 2..<2)
    }

    @Test(
        "given the focus in the title when a photo is picked then the title stays and the image goes at the end (RF-20, CL-17)"
    )
    func pickedImageWithTitleFocusGoesToEnd() async {
        let (viewModel, note) = makeNoteViewModel([.text("Hola")])
        focusTitle(viewModel, at: 2..<2)

        pickFromLibrary(viewModel)
        await waitForImage(viewModel)

        #expect(viewModel.state.title == note.title)
        #expect(
            viewModel.state.content
                == .lines((NoteText("Hola"), .text), (.imageMarker, .image(image)), (NoteText(), .text)))
        #expect(viewModel.state.selection == 7..<7)
    }

    @Test("given no field focused when a photo is picked then the image goes at the end (RF-21)")
    func pickedImageWithoutFocusGoesToEnd() async {
        let (viewModel, _) = makeNoteViewModel([.text("Hola")])

        pickFromLibrary(viewModel)
        await waitForImage(viewModel)

        #expect(
            viewModel.state.content
                == .lines((NoteText("Hola"), .text), (.imageMarker, .image(image)), (NoteText(), .text)))
        #expect(viewModel.state.selection == 7..<7)
    }

    @Test(
        "given the cursor in a task when a photo is picked then the task does not change and the image goes at the end (RF-19, CL-16)"
    )
    func pickedImageInTaskGoesToEnd() async {
        let (viewModel, _) = makeNoteViewModel([.task(NoteTask(text: "Leche")), .text("Fin")])
        focusContent(viewModel, at: 2..<2)

        pickFromLibrary(viewModel)
        await waitForImage(viewModel)

        #expect(
            viewModel.state.content
                == .lines(
                    (NoteText("Leche"), .pending), (NoteText("Fin"), .text), (.imageMarker, .image(image)),
                    (NoteText(), .text)))
    }

    @Test(
        "given a new empty note when a photo is picked then the content is the image and an empty line after it (CL-1)")
    func pickedImageInEmptyNewNote() async {
        let viewModel = makeViewModel()

        pickFromLibrary(viewModel)
        await waitForImage(viewModel)

        #expect(viewModel.state.content == .lines((.imageMarker, .image(image)), (NoteText(), .text)))
        #expect(viewModel.state.selection == 2..<2)
        #expect(viewModel.state.isContentEmpty == false)
    }

    @Test(
        "given the cursor in the middle of a paragraph when an image is pasted then it is inserted at the current cursor (RF-13, RF-16)"
    )
    func pastedImageUsesCurrentCursor() async {
        let (viewModel, _) = makeNoteViewModel([.text("Llamar mañana")])
        focusContent(viewModel, at: 0..<0)
        viewModel.send(.imageButtonTapped)
        viewModel.send(.imageSourceDialogDismissed)
        viewModel.send(.selectionChanged(7..<7))

        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)

        #expect(viewModel.state.content == splitContent)
    }

    @Test("given the focus in the title when an image is pasted then it goes at the end of the content")
    func pastedImageWithTitleFocusGoesToEnd() async {
        let (viewModel, note) = makeNoteViewModel([.text("Hola")])
        focusTitle(viewModel, at: 2..<2)

        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)

        #expect(viewModel.state.title == note.title)
        #expect(
            viewModel.state.content
                == .lines((NoteText("Hola"), .text), (.imageMarker, .image(image)), (NoteText(), .text)))
    }

    // MARK: - Tras insertar (RF-22, RF-36 a RF-41)

    @Test(
        "given an inserted image then the content is focused with the cursor after the image and a cursor request (RF-22)"
    )
    func insertionMovesCursorAfterImage() async {
        let (viewModel, _) = makeNoteViewModel([.text("Llamar mañana")])
        focusTitle(viewModel, at: 0..<0)
        focusContent(viewModel, at: 7..<7)

        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)

        #expect(viewModel.state.focusedField == .content)
        #expect(viewModel.state.titleSelection == nil)
        #expect(viewModel.state.selection == 10..<10)
        #expect(viewModel.state.typingStyles == [])
        #expect(viewModel.state.cursorRequest?.cursor == .content(10..<10))
    }

    @Test(
        "given the focus in the title when a photo is picked then the cursor request moves to the content after the image"
    )
    func insertionFromTitleRequestsContentCursor() async {
        let (viewModel, _) = makeNoteViewModel([.text("Hola")])
        focusTitle(viewModel, at: 2..<2)

        pickFromLibrary(viewModel)
        await waitForImage(viewModel)

        #expect(viewModel.state.focusedField == .content)
        #expect(viewModel.state.titleSelection == nil)
        #expect(viewModel.state.cursorRequest?.cursor == .content(7..<7))
    }

    @Test(
        "given an image that split a paragraph when undo then the paragraph is joined again and redo reinserts it (RF-38, RF-40, CL-9, CL-19)"
    )
    func undoAndRedoInsertion() async {
        let (viewModel, note) = makeNoteViewModel([.text("Llamar mañana")])
        focusContent(viewModel, at: 7..<7)
        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)
        let canUndoAfterInsertion = viewModel.state.canUndo

        viewModel.send(.undoRequested)
        let undone = viewModel.state
        viewModel.send(.redoRequested)

        #expect(canUndoAfterInsertion)
        #expect(undone.content == NoteContent(blocks: note.blocks))
        #expect(undone.selection == 7..<7)
        #expect(undone.canRedo)
        #expect(viewModel.state.content == splitContent)
        #expect(viewModel.state.selection == 10..<10)
        #expect(viewModel.state.canRedo == false)
    }

    @Test(
        "given typing just before when an image is inserted then undo removes only the image, not the typing (RF-36, RF-41)"
    )
    func insertionIsNotMergedWithPreviousTyping() async {
        let (viewModel, _) = makeNoteViewModel([.text("Hola")])
        focusContent(viewModel, at: 4..<4)
        typeInContent("!", viewModel)

        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)
        viewModel.send(.undoRequested)
        let afterFirstUndo = viewModel.state.content
        viewModel.send(.undoRequested)

        #expect(afterFirstUndo == NoteContent(blocks: [.text("Hola!")]))
        #expect(viewModel.state.content == NoteContent(blocks: [.text("Hola")]))
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given an inserted image when typing after it then undo removes only the typing and keeps the image (RF-41)")
    func typingAfterInsertionIsItsOwnStep() async {
        let (viewModel, _) = makeNoteViewModel([.text("Hola")])
        focusContent(viewModel, at: 4..<4)
        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)
        let inserted = viewModel.state.content

        typeInContent("Fin", viewModel)
        viewModel.send(.undoRequested)

        #expect(viewModel.state.content == inserted)
        #expect(viewModel.state.canUndo)
    }

    @Test(
        "given an inserted image when the autosave delay passes then saves the note with the image block (RF-44, RF-45)"
    )
    func insertionIsAutosaved() async throws {
        let (viewModel, note) = makeNoteViewModel([.text("Llamar mañana")])
        focusContent(viewModel, at: 7..<7)
        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)

        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: NoteEditorViewModel.autosaveDelay)
        await waitUntil { repository.saveCallCount == 1 }
        await waitUntil { viewModel.state.saveStatus == .saved }

        let saved = try #require(repository.notes.first { $0.id == note.id })
        #expect(saved.blocks == [.text("Llamar "), .image(image), .text("mañana")])
    }

    @Test("given a new note with only an image when the autosave delay passes then the note is saved (RF-46, CL-1)")
    func newNoteWithOnlyImageIsSaved() async throws {
        let viewModel = makeViewModel()
        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)

        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: NoteEditorViewModel.autosaveDelay)
        await waitUntil { repository.saveCallCount == 1 }

        let saved = try #require(repository.notes.first)
        #expect(saved.blocks.contains(.image(image)))
    }

    // MARK: - Errores (RF-52 a RF-55, RF-58)

    @Test(
        "given the import fails when a photo is picked then shows the alert and keeps title and content (RF-52 to RF-55, RF-58)",
        arguments: [
            (NoteImageError.unreadable, NoteImageMessage.unreadable),
            (.notEnoughSpace, .notEnoughSpace),
            (.storage, .unreadable),
            (.notFound, .unreadable),
        ]
    )
    func importFailureShowsAlertAndKeepsNote(error: NoteImageError, message: NoteImageMessage) async {
        let imageRepository = FakeNoteImageRepository(importFailure: error)
        let (viewModel, note) = makeNoteViewModel([.text("Llamar mañana")], imageRepository: imageRepository)
        focusContent(viewModel, at: 7..<7)

        pickFromLibrary(viewModel)
        await waitUntil { viewModel.state.imageAlert != nil }
        await yieldMany()

        #expect(viewModel.state.imageAlert == message)
        #expect(viewModel.state.title == note.title)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.canUndo == false)
        #expect(viewModel.state.imagePicker == nil)
        #expect(clock.sleeperCount == 0)
    }

    @Test("given the import fails when an image is pasted then shows the alert and records nothing")
    func pasteFailureShowsAlert() async {
        let imageRepository = FakeNoteImageRepository(importFailure: .notEnoughSpace)
        let (viewModel, note) = makeNoteViewModel([.text("Hola")], imageRepository: imageRepository)
        focusContent(viewModel, at: 4..<4)

        viewModel.send(.imagePasted(.imageFixture))
        await waitUntil { viewModel.state.imageAlert != nil }

        #expect(viewModel.state.imageAlert == .notEnoughSpace)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.selection == 4..<4)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given an image alert when it is dismissed then the alert is cleared")
    func imageAlertDismissed() async {
        let viewModel = makeViewModel(imageRepository: FakeNoteImageRepository(importFailure: .unreadable))
        viewModel.send(.imagePasted(.imageFixture))
        await waitUntil { viewModel.state.imageAlert != nil }

        viewModel.send(.imageAlertDismissed)

        #expect(viewModel.state.imageAlert == nil)
    }

    // MARK: - Borrar (RF-31, RF-33, RF-37, RF-39)

    @Test(
        "given a note with an image when delete image is tapped then removes it as an undoable step (RF-33, RF-37, RF-39)"
    )
    func deleteImageTappedIsUndoable() {
        let (viewModel, note) = makeNoteViewModel([.text("Antes"), .image(image), .text("Después")])
        focusContent(viewModel, at: 10..<10)

        viewModel.send(.deleteImageTapped(image.id))
        let removed = viewModel.state
        viewModel.send(.undoRequested)

        #expect(removed.content == .lines((NoteText("Antes"), .text), (NoteText("Después"), .text)))
        #expect(removed.selection == 6..<6)
        #expect(removed.canUndo)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given a note with an image when delete image is tapped then the autosave stores the note without it (RF-44)")
    func deleteImageTappedIsAutosaved() async throws {
        let (viewModel, note) = makeNoteViewModel([.text("Antes"), .image(image), .text("Después")])

        viewModel.send(.deleteImageTapped(image.id))
        await waitUntil { clock.sleeperCount == 1 }
        clock.advance(by: NoteEditorViewModel.autosaveDelay)
        await waitUntil { repository.saveCallCount == 1 }

        let saved = try #require(repository.notes.first { $0.id == note.id })
        #expect(saved.blocks == [.text("Antes\nDespués")])
    }

    @Test("given an id that is not in the note when delete image is tapped then nothing changes")
    func deleteUnknownImageDoesNothing() async {
        let (viewModel, _) = makeNoteViewModel([.text("Antes"), .image(image), .text("Después")])
        let initial = viewModel.state

        viewModel.send(.deleteImageTapped(NoteImageID()))
        await yieldMany()

        #expect(viewModel.state == initial)
        #expect(clock.sleeperCount == 0)
    }

    @Test(
        "given the cursor at the start of the line after an image when deleting backward then removes the image (RF-31)"
    )
    func deleteBackwardAfterImageRemovesIt() {
        let (viewModel, note) = makeNoteViewModel([.text("Antes"), .image(image), .text("Después")])
        focusContent(viewModel, at: 8..<8)

        viewModel.send(.deleteBackwardAtLineStart(line: 2))
        let removed = viewModel.state
        viewModel.send(.undoRequested)

        #expect(removed.content == .lines((NoteText("Antes"), .text), (NoteText("Después"), .text)))
        #expect(removed.selection == 6..<6)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
    }

    // MARK: - Formato (RF-42)

    @Test(
        "given a selection spanning an image when bold is applied then only the text is bold and applying again removes it (RF-42)"
    )
    func boldOverImageAppliesOnlyToText() {
        let (viewModel, note) = makeNoteViewModel([.text("Antes"), .image(image), .text("Después")])
        let length = NoteContent(blocks: note.blocks).text.length
        focusContent(viewModel, at: 0..<length)

        viewModel.send(.formatOptionTapped(.bold))
        let bolded = viewModel.state
        viewModel.send(.formatOptionTapped(.bold))

        #expect(
            bolded.content
                == .lines(
                    (.styled(("Antes", .bold)), .text), (.imageMarker, .image(image)),
                    (.styled(("Después", .bold)), .text)))
        #expect(bolded.formatMenuActiveStyles.contains(.bold))
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
    }

    // MARK: - Al salir

    @Test(
        "given a new note with only an unsaved image when delete tapped then it enters the trash and keeps the image file"
    )
    func deletingUnsavedImageNoteKeepsImage() async {
        let imageRepository = FakeNoteImageRepository(importResult: image)
        let viewModel = makeViewModel(imageRepository: imageRepository)
        focusContent(viewModel, at: 0..<0)
        viewModel.send(.imagePasted(.imageFixture))
        await waitForImage(viewModel)
        var effects = viewModel.effects().makeAsyncIterator()

        viewModel.send(.deleteTapped)
        _ = await effects.next()

        #expect(repository.trash.map(\.note.imageIDs) == [[image.id]])
        #expect(repository.saveCallCount == 0)
        #expect(imageRepository.currentIDs == [image.id])
        #expect(imageRepository.deletedBatches.isEmpty)
    }

    @Test("given the note was deleted when image intents arrive then they are ignored")
    func imageIntentsIgnoredAfterDeleting() async {
        let imageRepository = FakeNoteImageRepository(importResult: image)
        let other = NoteImage.fixture()
        let (viewModel, _) = makeNoteViewModel(
            [.text("Hola"), .image(other), .text("Fin")], imageRepository: imageRepository)
        focusContent(viewModel, at: 2..<2)
        var effects = viewModel.effects().makeAsyncIterator()
        viewModel.send(.deleteTapped)
        _ = await effects.next()
        let before = viewModel.state

        viewModel.send(.imageButtonTapped)
        viewModel.send(.imagePasted(.imageFixture))
        viewModel.send(.imagePicked(.imageFixture))
        viewModel.send(.deleteImageTapped(other.id))
        await yieldMany()

        #expect(viewModel.state.isImageSourceDialogPresented == false)
        #expect(viewModel.state.content == before.content)
        #expect(viewModel.state.canUndo == false)
    }

    @Test("given back was just tapped when the image button or a paste arrives then they are ignored")
    func imageIntentsIgnoredWhileLeaving() async {
        let imageRepository = FakeNoteImageRepository(importResult: image)
        let (viewModel, note) = makeNoteViewModel([.text("Hola")], imageRepository: imageRepository)
        focusContent(viewModel, at: 2..<2)

        viewModel.send(.backTapped)
        viewModel.send(.imageButtonTapped)
        viewModel.send(.imagePasted(.imageFixture))
        await yieldMany()

        #expect(viewModel.state.isImageSourceDialogPresented == false)
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
        #expect(imageRepository.importedData.isEmpty)
    }
}
