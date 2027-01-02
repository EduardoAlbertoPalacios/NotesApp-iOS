import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Fotos de la fototeca cuyos bytes tardan en llegar, y "Salir sin la imagen" (spec 010, RF-62 a RF-65).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorViewModelImageLoadTests {
    private let note = Note.fixture(title: "Compras", blocks: [.text("Leche")], sequence: 3)

    // MARK: - Carga (RF-16, RF-52 a RF-55, RF-62)

    @Test(
        "given a photo loading when its bytes arrive then it goes where the cursor was at the tap (RF-16, RF-62)",
        arguments: [true, false])
    func loadedImageIsInsertedAtRememberedCursor(autosave: Bool) async {
        let editor = ManualSaveHarness(note, autosave: autosave)
        #expect(editor.state.isAddingImage == false)
        editor.send(.fieldFocused(.content))
        editor.send(.selectionChanged(2..<2))

        let load = editor.beginImageLoad()
        await yieldMany()
        #expect(editor.state.isAddingImage)
        #expect(editor.contentImages.isEmpty)
        load.finish()
        await waitUntil { !editor.state.isAddingImage }

        #expect(
            editor.state.content
                == .lines(
                    (NoteText("Le"), .text), (.imageMarker, .image(editor.addedImage)), (NoteText("che"), .text)))
        #expect(editor.images.importedData == [.imageFixture])
        #expect(editor.state.imageAlert == nil)
    }

    @Test("given two photos loading when only one arrives then an image is still being added (RF-62)")
    func isAddingImageUntilLastOneEnds() async {
        let editor = ManualSaveHarness(note)
        let first = editor.beginImageLoad()
        let second = editor.beginImageLoad()

        first.finish()
        await waitUntil { editor.contentImages.count == 1 }
        await yieldMany()
        #expect(editor.state.isAddingImage)
        second.finish()
        await waitUntil { editor.contentImages.count == 2 }
        await yieldMany()

        #expect(editor.state.isAddingImage == false)
    }

    @Test(
        "given a photo loading when it arrives empty and cannot be imported then shows the alert and changes nothing",
        arguments: [true, false], [NoteImageError.unreadable, .notEnoughSpace])
    func failedLoadShowsAlert(autosave: Bool, error: NoteImageError) async {
        let editor = ManualSaveHarness(note, autosave: autosave)
        editor.images.failImports(with: error)
        let load = editor.beginImageLoad()

        load.finish(with: Data())
        await waitUntil { !editor.state.isAddingImage }

        #expect(editor.state.imageAlert == (error == .notEnoughSpace ? .notEnoughSpace : .unreadable))
        #expect(editor.state.content == NoteContent(blocks: note.blocks))
        #expect(editor.state.isWaitingForImageToLeave == false)
    }

    // MARK: - Editar durante la carga (RF-16)

    /// El texto del contenido, con "|" en la línea de cada imagen.
    private func text(of editor: ManualSaveHarness) -> String {
        editor.state.content.text.plainText.replacing("\u{FFFC}", with: "|")
    }

    @Test(
        "given a photo loading when the content is edited then the photo keeps its place in the text",
        arguments: EditDuringImageLoad.all)
    func placeFollowsEdits(edit: EditDuringImageLoad) async {
        let editor = ManualSaveHarness(note)
        let load = editor.beginImageLoad(at: 2)

        editor.edit(edit.range, with: edit.inserted)
        await editor.finishAndWaitForImage(load)

        #expect(text(of: editor) == edit.expected)
        #expect(editor.contentImages == [editor.addedImage])
    }

    @Test("given a photo loading after an emoji when the emoji is replaced by a similar one then none is split")
    func placeAfterReplacedEmoji() async {
        let editor = ManualSaveHarness(.fixture(blocks: [.text("😀Leche")]))
        let load = editor.beginImageLoad(at: 2)

        // Los dos emojis comparten la primera unidad UTF-16.
        editor.edit(0..<2, with: "😁")
        await editor.finishAndWaitForImage(load)

        #expect(text(of: editor) == "😁\n|\nLeche")
    }

    @Test("given no cursor in the content when typing while the photo loads then it still goes at the end")
    func photoWithoutPlaceGoesAtTheEnd() async {
        let editor = ManualSaveHarness(note)
        let load = editor.beginImageLoad()

        editor.edit(0..<0, with: "XY")
        await editor.finishAndWaitForImage(load)

        #expect(text(of: editor) == "XYLeche\n|\n")
    }

    @Test("given two photos loading in different places when one is inserted then the other keeps its place")
    func insertedPhotoMovesLaterPlace() async {
        let editor = ManualSaveHarness(note)
        let first = editor.beginImageLoad(at: 2)
        let second = editor.beginImageLoad(at: 4)
        let secondImage = NoteImage.fixture()

        await editor.finishAndWaitForImage(first)
        editor.images.setImportResult(secondImage)
        await editor.finishAndWaitForImage(second)

        #expect(text(of: editor) == "Le\n|\nch\n|\ne")
        #expect(editor.contentImages == [editor.addedImage, secondImage])
    }

    @Test("given the photo library open when another photo is inserted before then the chosen one keeps its place")
    func insertedPhotoMovesPlaceBeingChosen() async {
        let editor = ManualSaveHarness(note)
        let first = editor.beginImageLoad(at: 2)
        let second = HeldImageLoad()
        editor.moveCursor(to: 4)
        editor.send(.imageButtonTapped)
        editor.send(.imageSourceChosen(.library))
        editor.send(.fieldUnfocused(.content))

        await editor.finishAndWaitForImage(first)
        editor.images.setImportResult(.fixture())
        editor.send(.imagePickerDismissed)
        editor.send(.imageLoadStarted(second.task))
        await editor.finishAndWaitForImage(second)

        #expect(text(of: editor) == "Le\n|\nch\n|\ne")
    }

    /// Empieza a cargar `count` fotos para el mismo lugar del contenido, en el orden en que se eligen.
    private func beginPhotos(_ count: Int, at place: Int, in editor: ManualSaveHarness) -> [ChosenPhoto] {
        (0..<count).map { _ in ChosenPhoto(load: editor.beginImageLoad(at: place), image: .fixture()) }
    }

    private func finish(_ photo: ChosenPhoto, in editor: ManualSaveHarness) async {
        editor.images.setImportResult(photo.image)
        await editor.finishAndWaitForImage(photo.load)
    }

    /// Las líneas con texto o imagen, en orden; cada imagen es "#" y su número de elección. Las vacías
    /// no cuentan: al insertar delante de otra imagen se deja una para poder escribir entre las dos.
    private func filledLines(of editor: ManualSaveHarness, photos: [ChosenPhoto]) -> [String] {
        zip(editor.state.content.lines, editor.state.content.lineKinds).compactMap { line, kind in
            if case .image(let image) = kind {
                return photos.firstIndex { $0.image == image }.map { "#\($0 + 1)" } ?? "#?"
            }
            return line.plainText.isEmpty ? nil : line.plainText
        }
    }

    @Test(
        "given photos chosen for the same place when they arrive in any order then they stay in the order chosen",
        arguments: [[1, 2], [2, 1], [2, 3, 1], [3, 1, 2]])
    func samePlaceKeepsChosenOrder(arrival: [Int]) async {
        let editor = ManualSaveHarness(note)
        let photos = beginPhotos(arrival.count, at: 2, in: editor)

        for number in arrival {
            await finish(photos[number - 1], in: editor)
        }

        #expect(filledLines(of: editor, photos: photos) == ["Le"] + photos.indices.map { "#\($0 + 1)" } + ["che"])
    }

    @Test(
        "given two photos for the same place when typing there between arrivals then no text is split or lost",
        arguments: TypingBetweenArrivals.all)
    func typingBetweenArrivalsKeepsTextAndOrder(typing: TypingBetweenArrivals) async {
        let editor = ManualSaveHarness(note)
        let photos = beginPhotos(2, at: 2, in: editor)

        await finish(photos[typing.arrival[0] - 1], in: editor)
        #expect(text(of: editor) == "Le\n|\nche")
        editor.edit(typing.place..<typing.place, with: "XY")
        await finish(photos[typing.arrival[1] - 1], in: editor)

        #expect(filledLines(of: editor, photos: photos) == typing.expected)
    }

    @Test(
        "given a photo loading when a change before its place is undone then it goes back to its place",
        arguments: 1...4, [true, false])
    func undoMovesPlaceBack(place: Int, isFocused: Bool) async {
        let editor = ManualSaveHarness(note)
        let load = editor.beginImageLoad(at: place)
        editor.edit(0..<0, with: "XY")
        if !isFocused { editor.send(.fieldUnfocused(.content)) }

        editor.send(.undoRequested)
        #expect(text(of: editor) == "Leche")
        await editor.finishAndWaitForImage(load)

        #expect(text(of: editor) == "Leche".prefix(place) + "\n|\n" + "Leche".dropFirst(place))
    }

    @Test(
        "given a photo loading when a change before its place is redone then its place moves again",
        arguments: [true, false])
    func redoMovesPlaceAgain(isFocused: Bool) async {
        let editor = ManualSaveHarness(note)
        // El cambio se deshace antes de elegir la foto: así solo se comprueba rehacer.
        editor.edit(0..<0, with: "XY")
        editor.send(.undoRequested)
        let load = editor.beginImageLoad(at: 2)
        if isFocused { editor.moveCursor(to: 2) }

        editor.send(.redoRequested)
        #expect(text(of: editor) == "XYLeche")
        await editor.finishAndWaitForImage(load)

        #expect(text(of: editor) == "XYLe\n|\nche")
    }

    @Test(
        "given a photo loading when an image before its place is deleted then it keeps its place",
        arguments: [true, false])
    func deletedImageMovesPlace(isFocused: Bool) async {
        let editor = ManualSaveHarness(note)
        editor.moveCursor(to: 0)
        editor.send(.imagePasted(.imageFixture))
        await waitUntil { text(of: editor) == "|\nLeche" }
        editor.images.setImportResult(.fixture())
        let load = editor.beginImageLoad(at: 4)
        if isFocused { editor.moveCursor(to: 4) }

        editor.send(.deleteImageTapped(editor.addedImage.id))
        #expect(text(of: editor) == "Leche")
        await editor.finishAndWaitForImage(load)

        #expect(text(of: editor) == "Le\n|\nche")
    }

    // MARK: - Volver durante la carga (RF-63, RF-65)

    @Test("given autosave on and a photo loading when back tapped then waits, announces it, saves it and closes")
    func automaticBackWaitsForLoad() async {
        let editor = ManualSaveHarness(note, autosave: true)
        let stream = editor.viewModel.effects()
        var effects = stream.makeAsyncIterator()
        let load = editor.beginImageLoad()

        await editor.goBackAndWaitForImage()
        await editor.letTimePass()
        #expect(await effects.next() == .announce(.addingImage))
        #expect(editor.state.isWaitingForImageToLeave)
        #expect(editor.state.isAddingImage)
        #expect(editor.repository.saveCallCount == 0)
        load.finish()

        // El siguiente efecto es el cierre: no hubo ninguno mientras esperaba.
        #expect(await effects.next() == .close)
        #expect(editor.repository.notes.map(\.imageIDs) == [[editor.addedImage.id]])
        #expect(editor.repository.saveCallCount == 1)
        #expect(editor.state.isWaitingForImageToLeave == false)
        #expect(editor.state.isAddingImage == false)
    }

    @Test("given manual saving and a photo loading when back tapped then waits, announces it, inserts it and asks")
    func manualBackWaitsForLoad() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        let load = editor.beginImageLoad()

        await editor.goBackAndWaitForImage()
        await editor.letTimePass()
        #expect(editor.state.isWaitingForImageToLeave)
        #expect(editor.state.isLeaveDialogPresented == false)
        load.finish()
        await waitUntil { editor.state.isLeaveDialogPresented }

        #expect(editor.contentImages == [editor.addedImage])
        #expect(editor.state.leaveDialogOffersSave)
        #expect(editor.state.isWaitingForImageToLeave == false)
        #expect(editor.repository.saveCallCount == 0)
        #expect(await editor.received(from: effects) == [.announce(.addingImage)])
    }

    @Test(
        "given the editor waiting for a photo when it fails then stays with the alert and stops waiting (RF-65)",
        arguments: [true, false])
    func failureWhileWaitingStaysInEditor(autosave: Bool) async {
        let editor = ManualSaveHarness(note, autosave: autosave)
        let staying = editor.viewModel.effects()
        editor.images.failImports(with: .unreadable)
        let load = editor.beginImageLoad()
        await editor.goBackAndWaitForImage()

        load.finish(with: Data())
        await waitUntil { !editor.state.isWaitingForImageToLeave }
        await yieldMany()

        #expect(editor.state.imageAlert == .unreadable)
        #expect(editor.state.isAddingImage == false)
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.state.isDiscardDialogPresented == false)
        #expect(editor.repository.saveCallCount == 0)
        #expect(await editor.received(from: staying) == [.announce(.addingImage)])

        editor.send(.imageAlertDismissed)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        editor.send(.backTapped)
        #expect(await effects.next() == .close)
    }

    @Test("given no image being added when back tapped then closes without announcing", arguments: [true, false])
    func backWithoutPendingImagesDoesNotAnnounce(autosave: Bool) async {
        let editor = ManualSaveHarness(note, autosave: autosave)
        var effects = editor.viewModel.effects().makeAsyncIterator()

        editor.send(.backTapped)

        #expect(await effects.next() == .close)
        #expect(editor.state.isWaitingForImageToLeave == false)
    }

    @Test("given back tapped when a photo starts loading then it is ignored", arguments: [true, false])
    func loadStartedAfterBackIsIgnored(autosave: Bool) async {
        let editor = ManualSaveHarness(note, autosave: autosave)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        let load = HeldImageLoad()

        editor.send(.backTapped)
        editor.send(.imageLoadStarted(load.task))

        #expect(editor.state.isAddingImage == false)
        #expect(await effects.next() == .close)
        await editor.endLate(load)
        #expect(editor.contentImages.isEmpty)
        #expect(editor.images.importedData.isEmpty)
        #expect(editor.repository.saveCallCount == 0)
    }

    // MARK: - "Salir sin la imagen" (RF-64)

    @Test(
        "given autosave on and the editor waiting when leaving without the image then saves the rest and closes",
        arguments: HeldImagePhase.allCases, [true, false])
    func automaticLeaveWithoutImage(phase: HeldImagePhase, hasOtherChanges: Bool) async {
        let editor = ManualSaveHarness(note, autosave: true)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        if hasOtherChanges { editor.setTitle("Otro") }
        _ = await editor.beginImage(heldIn: phase)
        await editor.goBackAndWaitForImage()
        #expect(await effects.next() == .announce(.addingImage))

        editor.send(.leaveWithoutImageTapped)

        #expect(await effects.next() == .close)
        #expect(editor.repository.notes.map(\.title) == [hasOtherChanges ? "Otro" : note.title])
        #expect(editor.repository.notes.map(\.blocks) == [note.blocks])
        #expect(editor.repository.saveCallCount == (hasOtherChanges ? 1 : 0))
        #expect(editor.state.isWaitingForImageToLeave == false)
        #expect(editor.state.isAddingImage == false)
    }

    @Test(
        "given manual saving and no other changes when leaving without the image then closes without asking",
        arguments: HeldImagePhase.allCases)
    func manualLeaveWithoutImageCloses(phase: HeldImagePhase) async {
        let editor = ManualSaveHarness(note)
        var effects = editor.viewModel.effects().makeAsyncIterator()
        _ = await editor.beginImage(heldIn: phase)
        await editor.goBackAndWaitForImage()
        #expect(await effects.next() == .announce(.addingImage))

        editor.send(.leaveWithoutImageTapped)

        #expect(await effects.next() == .close)
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.state.isWaitingForImageToLeave == false)
        #expect(editor.repository.saveCallCount == 0)
    }

    @Test(
        "given manual saving and other changes when leaving without the image then asks and saves only those changes",
        arguments: HeldImagePhase.allCases)
    func manualLeaveWithoutImageAsks(phase: HeldImagePhase) async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        _ = await editor.beginImage(heldIn: phase)
        await editor.goBackAndWaitForImage()

        editor.send(.leaveWithoutImageTapped)
        await waitUntil { editor.state.isLeaveDialogPresented }

        #expect(editor.state.leaveDialogOffersSave)
        #expect(editor.state.isWaitingForImageToLeave == false)
        #expect(editor.state.isAddingImage == false)
        #expect(await editor.received(from: effects) == [.announce(.addingImage)])
        editor.send(.leaveSaveTapped)
        await waitUntil { editor.repository.saveCallCount == 1 }
        #expect(editor.repository.notes.map(\.title) == ["Otro"])
        #expect(editor.repository.notes.map(\.blocks) == [note.blocks])
    }

    @Test(
        "given autosave on and left without the image when it ends or fails later then nothing happens",
        arguments: HeldImagePhase.allCases, [true, false])
    func automaticLateImageIsIgnored(phase: HeldImagePhase, fails: Bool) async {
        let editor = ManualSaveHarness(note, autosave: true)
        let stream = editor.viewModel.effects()
        var effects = stream.makeAsyncIterator()
        editor.setTitle("Otro")
        let load = await editor.beginImage(heldIn: phase)
        await editor.goBackAndWaitForImage()
        #expect(await effects.next() == .announce(.addingImage))
        editor.send(.leaveWithoutImageTapped)
        #expect(await effects.next() == .close)

        if fails { editor.images.failImports(with: .notEnoughSpace) }
        await editor.endLate(load)

        #expect(editor.contentImages.isEmpty)
        #expect(editor.state.imageAlert == nil)
        #expect(editor.repository.saveCallCount == 1)
        #expect(await editor.received(from: stream).isEmpty)
    }

    @Test(
        "given manual saving and the leave dialog after leaving without the image when it ends or fails then is ignored",
        arguments: HeldImagePhase.allCases, [true, false])
    func manualLateImageIsIgnored(phase: HeldImagePhase, fails: Bool) async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        let load = await editor.beginImage(heldIn: phase)
        await editor.goBackAndWaitForImage()
        editor.send(.leaveWithoutImageTapped)
        await waitUntil { editor.state.isLeaveDialogPresented }

        if fails { editor.images.failImports(with: .notEnoughSpace) }
        await editor.endLate(load)

        #expect(editor.contentImages.isEmpty)
        #expect(editor.state.imageAlert == nil)
        #expect(editor.state.isLeaveDialogPresented)
        #expect(editor.repository.saveCallCount == 0)
        #expect(await editor.received(from: effects) == [.announce(.addingImage)])
    }

    @Test(
        "given an image inserted and another loading when leaving without the image then keeps the inserted one",
        arguments: [true, false])
    func leaveWithoutImageKeepsInsertedOne(autosave: Bool) async {
        let editor = ManualSaveHarness(note, autosave: autosave)
        await editor.addImage()
        editor.images.setImportResult(.fixture())
        let load = editor.beginImageLoad()
        await editor.goBackAndWaitForImage()

        editor.send(.leaveWithoutImageTapped)
        if !autosave {
            await waitUntil { editor.state.isLeaveDialogPresented }
            #expect(editor.state.leaveDialogOffersSave)
            editor.send(.leaveSaveTapped)
        }
        await waitUntil { editor.repository.saveCallCount == 1 }
        await editor.endLate(load)

        #expect(editor.contentImages == [editor.addedImage])
        #expect(editor.repository.notes.map(\.imageIDs) == [[editor.addedImage.id]])
        #expect(editor.repository.saveCallCount == 1)
    }

    @Test("given left without the image and cancelled when another is added then back waits for the new one only")
    func backWaitsAgainAfterCancelling() async {
        let editor = ManualSaveHarness(note)
        let effects = editor.viewModel.effects()
        editor.setTitle("Otro")
        let abandoned = editor.beginImageLoad()
        await editor.goBackAndWaitForImage()
        editor.send(.leaveWithoutImageTapped)
        await waitUntil { editor.state.isLeaveDialogPresented }
        editor.send(.leaveCancelled)

        let load = editor.beginImageLoad()
        #expect(editor.state.isAddingImage)
        await editor.goBackAndWaitForImage()
        await editor.endLate(abandoned)
        #expect(editor.state.isWaitingForImageToLeave)
        #expect(editor.state.isAddingImage)
        #expect(editor.state.isLeaveDialogPresented == false)
        #expect(editor.contentImages.isEmpty)
        load.finish()
        await waitUntil { editor.state.isLeaveDialogPresented }

        #expect(editor.contentImages == [editor.addedImage])
        #expect(await editor.received(from: effects) == [.announce(.addingImage), .announce(.addingImage)])
    }

    @Test(
        "given the editor not waiting when leaving without the image is sent then does nothing",
        arguments: [true, false])
    func leaveWithoutImageWhenNotWaiting(autosave: Bool) async {
        let editor = ManualSaveHarness(note, autosave: autosave)
        let effects = editor.viewModel.effects()
        let initial = editor.state
        editor.send(.leaveWithoutImageTapped)
        await yieldMany()
        #expect(editor.state == initial)

        let load = editor.beginImageLoad()
        editor.send(.leaveWithoutImageTapped)
        await yieldMany()
        #expect(editor.state.isAddingImage)
        load.finish()
        await waitUntil { !editor.state.isAddingImage }

        #expect(editor.contentImages == [editor.addedImage])
        #expect(await editor.received(from: effects).isEmpty)
    }

    // MARK: - Eliminar durante la carga

    @Test(
        "given a photo loading when the note is deleted and the bytes arrive then nothing is inserted or saved",
        arguments: [true, false])
    func imageAfterDeletingIsIgnored(autosave: Bool) async {
        let editor = ManualSaveHarness(note, autosave: autosave)
        let stream = editor.viewModel.effects()
        var effects = stream.makeAsyncIterator()
        let load = editor.beginImageLoad()

        editor.send(.deleteTapped)
        #expect(await effects.next() == .deleted(note))
        await editor.endLate(load)

        #expect(editor.contentImages.isEmpty)
        #expect(editor.state.imageAlert == nil)
        #expect(editor.repository.saveCallCount == 0)
        #expect(editor.repository.notes.isEmpty)
        #expect(editor.repository.trash.map(\.note) == [note])
        #expect(await editor.received(from: stream).isEmpty)
    }
}
