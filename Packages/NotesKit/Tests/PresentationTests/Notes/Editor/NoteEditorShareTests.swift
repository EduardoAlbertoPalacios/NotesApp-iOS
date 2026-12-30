import Common
import Domain
import Foundation
import Testing
import UIKit
import UniformTypeIdentifiers

@testable import Presentation

/// Compartir una nota desde el editor (spec 013; plan D-3 a D-10, D-12): cuándo se puede, qué se
/// comparte, imágenes que fallan, avisos y que compartir no toca la nota. Las reglas puras de
/// `NoteSharing` se prueban en `DomainTests`.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorShareTests {
    private let clock = ManualClock()
    private let repository = FakeNoteRepository()
    private let savedAt = Date.fixture.addingTimeInterval(120)

    private func makeViewModel(
        _ destination: NoteEditorTarget = .newNote(category: nil),
        images: FakeNoteImageRepository = FakeNoteImageRepository()
    ) -> NoteEditorViewModel {
        NoteEditorViewModel(
            destination: destination,
            saveNote: SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(savedAt)),
            deleteNote: DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(.fixture)),
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: FakeSettingsRepository()),
            getAutosave: GetAutosaveUseCase(settings: FakeSettingsRepository(isAutosaveEnabled: true)),
            keepDraft: KeepNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            discardDraft: DiscardNoteDraftUseCase(drafts: FakeNoteDraftRepository()),
            importImage: ImportNoteImageUseCase(repository: images),
            loadImageData: LoadNoteImageDataUseCase(repository: images),
            cameraAccess: FakeCameraAccess(),
            clock: clock,
            dateProvider: FixedDateProvider(.fixture)
        )
    }

    /// Toca Compartir y espera a que el menú tenga qué mostrar.
    private func shareAndWait(_ viewModel: NoteEditorViewModel) async throws -> NoteSharePayload {
        viewModel.send(.shareTapped)
        await waitUntil { viewModel.state.share != nil || viewModel.state.shareAlert != nil }
        return try #require(viewModel.state.share)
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

    // MARK: - Botón habilitado (RF-2, RF-3)

    @Test("given an empty new note when nothing is typed then share is disabled")
    func emptyNewNoteCannotShare() {
        let viewModel = makeViewModel()

        #expect(viewModel.state.canShare == false)
    }

    @Test("given a new note when only the title is typed then share is enabled")
    func onlyTitleCanShare() {
        let viewModel = makeViewModel()

        viewModel.send(.titleChanged("Compras"))

        #expect(viewModel.state.canShare)
    }

    @Test("given a new note when only the content is typed then share is enabled")
    func onlyContentCanShare() {
        let viewModel = makeViewModel()

        viewModel.send(.contentChanged(plainText: "Leche", selection: 5..<5))

        #expect(viewModel.state.canShare)
    }

    @Test("given a note with only an image when opened then share is enabled")
    func onlyImageCanShare() {
        let viewModel = makeViewModel(.note(.fixture(title: "", blocks: [.image(.fixture())])))

        #expect(viewModel.state.canShare)
    }

    @Test("given a note with only an empty task when opened then share is enabled")
    func onlyEmptyTaskCanShare() {
        let viewModel = makeViewModel(.note(.fixture(title: "", blocks: [.task(NoteTask(text: NoteText()))])))

        #expect(viewModel.state.canShare)
    }

    @Test("given title and content typed when both are cleared then share is disabled again")
    func clearingDisablesShare() {
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("Compras"))
        viewModel.send(.contentChanged(plainText: "Leche", selection: 5..<5))

        viewModel.send(.titleChanged(""))
        viewModel.send(.contentChanged(plainText: "", selection: 0..<0))

        #expect(viewModel.state.canShare == false)
    }

    @Test("given share disabled when share is tapped then nothing is prepared")
    func disabledShareDoesNothing() async {
        let images = FakeNoteImageRepository()
        let viewModel = makeViewModel(images: images)

        viewModel.send(.shareTapped)
        await yieldMany()

        #expect(viewModel.state.share == nil)
        #expect(viewModel.state.shareAlert == nil)
        #expect(images.imageDataCallCount == 0)
    }

    // MARK: - Texto (RF-6, RF-11 a RF-19)

    @Test("given unsaved title and content when share is tapped before the autosave then the payload uses them")
    func payloadUsesUnsavedChanges() async throws {
        let viewModel = makeViewModel()
        viewModel.send(.titleChanged("Compras"))
        viewModel.send(.contentChanged(plainText: "Leche", selection: 5..<5))

        let payload = try await shareAndWait(viewModel)

        #expect(payload.text == "Compras\n\nLeche")
        #expect(payload.subject == "Compras")
        #expect(payload.images.isEmpty)
        #expect(payload.hasMissingImages == false)
        #expect(repository.saveCallCount == 0)
    }

    @Test("given an existing note with tasks when share is tapped then the payload has its plain text and subject")
    func payloadFromExistingNote() async throws {
        let note = Note.fixture(
            title: "Compras",
            blocks: [.text("Súper"), .task(NoteTask(text: "Leche")), .task(NoteTask(text: "Pan", isDone: true))]
        )
        let viewModel = makeViewModel(.note(note))

        let payload = try await shareAndWait(viewModel)

        #expect(payload.text == "Compras\n\nSúper\n☐ Leche\n☑ Pan")
        #expect(payload.subject == "Compras")
    }

    @Test("given a note without title when share is tapped then the payload has no subject")
    func payloadWithoutTitleHasNoSubject() async throws {
        let viewModel = makeViewModel(.note(.fixture(title: "", blocks: [.text("Leche")])))

        let payload = try await shareAndWait(viewModel)

        #expect(payload.text == "Leche")
        #expect(payload.subject == nil)
    }

    // MARK: - Imágenes (RF-20 a RF-24)

    @Test(
        "given a note with a PNG and a JPEG when share is tapped then both images go in content order with their types"
    )
    func imagesInOrderWithTypes() async throws {
        let png = NoteImage.fixture()
        let jpeg = NoteImage.fixture()
        let pngData = try Data.pngImage()
        let jpegData = try Data.jpegImage()
        let images = FakeNoteImageRepository(images: [png.id: pngData, jpeg.id: jpegData])
        let note = Note.fixture(title: "Viaje", blocks: [.image(jpeg), .text("Playa"), .image(png)])
        let viewModel = makeViewModel(.note(note), images: images)

        let payload = try await shareAndWait(viewModel)

        #expect(
            payload.images == [
                NoteShareImage(data: jpegData, typeIdentifier: UTType.jpeg.identifier),
                NoteShareImage(data: pngData, typeIdentifier: UTType.png.identifier),
            ])
        #expect(payload.text == "Viaje\n\nPlaya")
        #expect(payload.hasMissingImages == false)
    }

    @Test("given an image inserted in this session when share is tapped then it is shared")
    func insertedImageIsShared() async throws {
        let image = NoteImage.fixture()
        let pngData = try Data.pngImage()
        let viewModel = makeViewModel(images: FakeNoteImageRepository(importResult: image))
        viewModel.send(.titleChanged("Foto"))
        viewModel.send(.imageButtonTapped)
        viewModel.send(.imageSourceChosen(.library))
        viewModel.send(.imagePicked(pngData))
        await waitUntil { NoteImages.images(in: viewModel.state.content).contains(image) }

        let payload = try await shareAndWait(viewModel)

        #expect(payload.images == [NoteShareImage(data: pngData, typeIdentifier: UTType.png.identifier)])
        #expect(repository.saveCallCount == 0)
    }

    @Test("given an image removed in this session when share is tapped then it is not shared")
    func removedImageIsNotShared() async throws {
        let removed = NoteImage.fixture()
        let kept = NoteImage.fixture()
        let removedData = try Data.jpegImage()
        let keptData = try Data.pngImage()
        let images = FakeNoteImageRepository(images: [removed.id: removedData, kept.id: keptData])
        let note = Note.fixture(title: "Viaje", blocks: [.image(removed), .text("Playa"), .image(kept)])
        let viewModel = makeViewModel(.note(note), images: images)
        viewModel.send(.deleteImageTapped(removed.id))

        let payload = try await shareAndWait(viewModel)

        #expect(payload.images == [NoteShareImage(data: keptData, typeIdentifier: UTType.png.identifier)])
        #expect(images.imageDataCallCount == 1)
    }

    @Test("given an image that fails to load when share is tapped then it is omitted and no alert shows yet")
    func failingImageIsOmitted() async throws {
        let broken = NoteImage.fixture()
        let kept = NoteImage.fixture()
        let keptData = try Data.pngImage()
        let images = FakeNoteImageRepository(images: [broken.id: try Data.jpegImage(), kept.id: keptData])
        images.failReads(of: broken.id, with: .notFound)
        let note = Note.fixture(title: "Viaje", blocks: [.image(broken), .image(kept)])
        let viewModel = makeViewModel(.note(note), images: images)

        let payload = try await shareAndWait(viewModel)

        #expect(payload.images == [NoteShareImage(data: keptData, typeIdentifier: UTType.png.identifier)])
        #expect(payload.text == "Viaje")
        #expect(payload.hasMissingImages)
        #expect(viewModel.state.shareAlert == nil)
    }

    @Test("given stored bytes that are not an image when share is tapped then that image is omitted")
    func nonImageBytesAreOmitted() async throws {
        let broken = NoteImage.fixture()
        let kept = NoteImage.fixture()
        let keptData = try Data.jpegImage()
        let images = FakeNoteImageRepository(images: [broken.id: .notAnImage, kept.id: keptData])
        let note = Note.fixture(title: "Viaje", blocks: [.image(kept), .image(broken)])
        let viewModel = makeViewModel(.note(note), images: images)

        let payload = try await shareAndWait(viewModel)

        #expect(payload.images == [NoteShareImage(data: keptData, typeIdentifier: UTType.jpeg.identifier)])
        #expect(payload.hasMissingImages)
        #expect(viewModel.state.shareAlert == nil)
    }

    @Test("given a payload with missing images when the menu is dismissed then the some-images alert shows")
    func dismissWithMissingImagesShowsAlert() async throws {
        let broken = NoteImage.fixture()
        let images = FakeNoteImageRepository()
        images.failReads(of: broken.id, with: .storage)
        let viewModel = makeViewModel(.note(.fixture(title: "Viaje", blocks: [.image(broken)])), images: images)
        _ = try await shareAndWait(viewModel)

        viewModel.send(.shareDismissed)

        #expect(viewModel.state.share == nil)
        #expect(viewModel.state.shareAlert == .someImagesFailed)
    }

    @Test("given the some-images alert when it is dismissed then it closes")
    func shareAlertDismissedClearsAlert() async throws {
        let broken = NoteImage.fixture()
        let images = FakeNoteImageRepository()
        images.failReads(of: broken.id, with: .storage)
        let viewModel = makeViewModel(.note(.fixture(title: "Viaje", blocks: [.image(broken)])), images: images)
        _ = try await shareAndWait(viewModel)
        viewModel.send(.shareDismissed)

        viewModel.send(.shareAlertDismissed)

        #expect(viewModel.state.shareAlert == nil)
        #expect(viewModel.state.share == nil)
    }

    @Test(
        "given a note with only images that all fail when share is tapped then no menu opens and the nothing-to-share alert shows"
    )
    func allImagesFailWithoutTextShowsNothingToShare() async {
        let first = NoteImage.fixture()
        let second = NoteImage.fixture()
        let images = FakeNoteImageRepository(images: [second.id: .notAnImage])
        images.failReads(of: first.id, with: .notFound)
        let note = Note.fixture(title: "", blocks: [.image(first), .image(second)])
        let viewModel = makeViewModel(.note(note), images: images)

        viewModel.send(.shareTapped)
        await waitUntil { viewModel.state.shareAlert != nil }

        #expect(viewModel.state.share == nil)
        #expect(viewModel.state.shareAlert == .nothingToShare)
        #expect(images.imageDataCallCount == 2)
    }

    // MARK: - Cerrar el menú (RF-7 a RF-10)

    @Test("given a payload without missing images when the menu is dismissed then it closes without alert or changes")
    func dismissWithoutMissingImages() async throws {
        let note = Note.fixture(title: "Compras", blocks: [.text("Leche")])
        let viewModel = makeViewModel(.note(note))
        _ = try await shareAndWait(viewModel)

        viewModel.send(.shareDismissed)

        #expect(viewModel.state.share == nil)
        #expect(viewModel.state.shareAlert == nil)
        #expect(viewModel.state.title == "Compras")
        #expect(viewModel.state.content == NoteContent(blocks: note.blocks))
    }

    // MARK: - Un solo menú a la vez (plan D-6)

    @Test("given share being prepared when share is tapped again then images are loaded only once")
    func secondTapWhilePreparingIsIgnored() async throws {
        let image = NoteImage.fixture()
        let images = FakeNoteImageRepository(images: [image.id: try Data.pngImage()])
        let viewModel = makeViewModel(.note(.fixture(title: "Foto", blocks: [.image(image)])), images: images)
        images.holdImageData()
        viewModel.send(.shareTapped)
        await waitUntil { images.heldImageDataCount == 1 }

        viewModel.send(.shareTapped)
        await yieldMany()
        images.releaseImageData()
        await waitUntil { viewModel.state.share != nil }
        await yieldMany()

        #expect(images.imageDataCallCount == 1)
        #expect(viewModel.state.share?.images.count == 1)
    }

    @Test("given the menu open when share is tapped again then the payload is not prepared again")
    func secondTapWhilePresentedIsIgnored() async throws {
        let image = NoteImage.fixture()
        let images = FakeNoteImageRepository(images: [image.id: try Data.pngImage()])
        let viewModel = makeViewModel(.note(.fixture(title: "Foto", blocks: [.image(image)])), images: images)
        let payload = try await shareAndWait(viewModel)

        viewModel.send(.shareTapped)
        await yieldMany()

        #expect(images.imageDataCallCount == 1)
        #expect(viewModel.state.share == payload)
    }

    // MARK: - Compartir no cambia la nota (RF-7 a RF-9, plan D-7)

    @Test("given an existing note without edits when shared and the clock advances then nothing is saved")
    func sharingDoesNotSave() async throws {
        let note = Note.fixture(title: "Compras", blocks: [.text("Leche")])
        let viewModel = makeViewModel(.note(note))

        _ = try await shareAndWait(viewModel)
        viewModel.send(.shareDismissed)
        clock.advance(by: .seconds(5))
        await yieldMany()

        #expect(repository.saveCallCount == 0)
        #expect(clock.sleeperCount == 0)
    }

    @Test("given an existing note when shared and dismissed then the header date does not change")
    func sharingKeepsHeaderDate() async throws {
        let note = Note.fixture(title: "Compras", blocks: [.text("Leche")])
        let viewModel = makeViewModel(.note(note))

        _ = try await shareAndWait(viewModel)
        viewModel.send(.shareDismissed)

        #expect(viewModel.state.headerDate == note.updatedAt)
    }

    @Test("given an edit that can be undone when shared and dismissed then undo and redo do not change")
    func sharingKeepsUndoHistory() async throws {
        let viewModel = makeViewModel(.note(.fixture(title: "Compras", blocks: [.text("Leche")])))
        viewModel.send(.fieldFocused(.content))
        viewModel.send(.selectionChanged(5..<5))
        typeInContent("!", viewModel)
        try #require(viewModel.state.canUndo)
        let canRedo = viewModel.state.canRedo

        _ = try await shareAndWait(viewModel)
        viewModel.send(.shareDismissed)

        #expect(viewModel.state.canUndo)
        #expect(viewModel.state.canRedo == canRedo)
        #expect(viewModel.state.content.text.plainText == "Leche!")
    }

    // MARK: - Salir mientras se prepara

    @Test("given share being prepared when back is tapped then no menu or alert appears afterwards")
    func backWhilePreparingCancelsShare() async {
        let image = NoteImage.fixture()
        let images = FakeNoteImageRepository()
        images.failReads(of: image.id, with: .notFound)
        let viewModel = makeViewModel(.note(.fixture(title: "", blocks: [.image(image)])), images: images)
        var effects = viewModel.effects().makeAsyncIterator()
        images.holdImageData()
        viewModel.send(.shareTapped)
        await waitUntil { images.heldImageDataCount == 1 }

        viewModel.send(.backTapped)
        #expect(await effects.next() == .close)
        images.releaseImageData()
        await yieldMany()

        #expect(viewModel.state.share == nil)
        #expect(viewModel.state.shareAlert == nil)
    }

    // MARK: - Tipo de imagen (plan D-9)

    @Test("given PNG bytes when identifying the type then returns public.png")
    func pngTypeIdentifier() throws {
        #expect(NoteShareImageType.identifier(of: try Data.pngImage()) == "public.png")
    }

    @Test("given JPEG bytes when identifying the type then returns public.jpeg")
    func jpegTypeIdentifier() throws {
        #expect(NoteShareImageType.identifier(of: try Data.jpegImage()) == "public.jpeg")
    }

    @Test("given bytes that are not an image when identifying the type then returns nil")
    func garbageTypeIdentifier() {
        #expect(NoteShareImageType.identifier(of: .notAnImage) == nil)
        #expect(NoteShareImageType.identifier(of: Data()) == nil)
    }

    // MARK: - Elementos del menú del sistema (plan D-8, D-9)

    @Test(
        "given a payload with text and images when building the items then the text goes first and then one provider per image"
    )
    func itemsWithTextAndImages() async throws {
        let pngData = try Data.pngImage()
        let jpegData = try Data.jpegImage()
        let payload = NoteSharePayload(
            text: "Viaje\n\nPlaya",
            subject: "Viaje",
            images: [
                NoteShareImage(data: pngData, typeIdentifier: UTType.png.identifier),
                NoteShareImage(data: jpegData, typeIdentifier: UTType.jpeg.identifier),
            ],
            hasMissingImages: false
        )
        let controller = UIActivityViewController(activityItems: [], applicationActivities: nil)

        let items = NoteShareSheet.items(for: payload)

        #expect(items.count == 3)
        let text = try #require(items.first as? NoteShareTextItem)
        #expect(text.activityViewController(controller, itemForActivityType: nil) as? String == "Viaje\n\nPlaya")
        #expect(text.activityViewController(controller, subjectForActivityType: .mail) == "Viaje")
        let png = try #require(items[1] as? NSItemProvider)
        let jpeg = try #require(items[2] as? NSItemProvider)
        #expect(png.registeredTypeIdentifiers == [UTType.png.identifier])
        #expect(jpeg.registeredTypeIdentifiers == [UTType.jpeg.identifier])
        #expect(await loadData(png, type: UTType.png.identifier) == pngData)
        #expect(await loadData(jpeg, type: UTType.jpeg.identifier) == jpegData)
    }

    @Test("given a payload without text when building the items then there is only one provider per image")
    func itemsWithoutText() throws {
        let payload = NoteSharePayload(
            text: nil,
            subject: nil,
            images: [NoteShareImage(data: try Data.pngImage(), typeIdentifier: UTType.png.identifier)],
            hasMissingImages: false
        )

        let items = NoteShareSheet.items(for: payload)

        #expect(items.count == 1)
        let provider = try #require(items.first as? NSItemProvider)
        #expect(provider.registeredTypeIdentifiers == [UTType.png.identifier])
    }

    /// Los bytes que entrega `provider` para `type`, o `nil` si falla.
    private func loadData(_ provider: NSItemProvider, type: String) async -> Data? {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }
}
