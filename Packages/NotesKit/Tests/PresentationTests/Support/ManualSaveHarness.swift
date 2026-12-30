import Domain
import Foundation
import Testing

@testable import Presentation

/// `NoteEditorViewModel` con sus casos de uso reales sobre los fakes; por defecto, con el guardado
/// automático desactivado (spec 016).
@MainActor
struct ManualSaveHarness {
    /// Fecha que `SaveNoteUseCase` pone a lo que guarda; distinta de la apertura del editor (`Date.fixture`).
    static let savedAt = Date.fixture.addingTimeInterval(120)
    /// Fecha de entrada en la papelera.
    static let deletedAt = Date.fixture.addingTimeInterval(300)

    let repository: FakeNoteRepository
    let images: FakeNoteImageRepository
    /// Los cambios sin guardar que se conservan por si la app se cierra.
    let drafts: FakeNoteDraftRepository
    let settings: FakeSettingsRepository
    let clock = ManualClock()
    /// La imagen que se añade con `addImage()`.
    let addedImage: NoteImage
    let viewModel: NoteEditorViewModel

    /// Abre `note`, ya guardada, o una nota nueva si es `nil`. `storedDrafts`: borradores que quedaron de
    /// otra vez y no se recuperaron.
    init(
        _ note: Note? = nil, autosave: Bool = false, storedImages: [NoteImageID: Data] = [:],
        storedDrafts: [NoteDraft] = []
    ) {
        self.init(
            destination: note.map { .note($0) } ?? .newNote(category: nil), saved: note,
            drafts: FakeNoteDraftRepository(storedDrafts), autosave: autosave, storedImages: storedImages)
    }

    /// Abre los cambios recuperados, que siguen conservados como al abrir la app.
    init(recovered: RecoveredNoteDraft, autosave: Bool = false) {
        self.init(
            destination: .recovered(recovered), saved: recovered.saved,
            drafts: FakeNoteDraftRepository([recovered.draft]), autosave: autosave, storedImages: [:])
    }

    private init(
        destination: NoteEditorTarget, saved: Note?, drafts: FakeNoteDraftRepository, autosave: Bool,
        storedImages: [NoteImageID: Data]
    ) {
        let addedImage = NoteImage.fixture()
        let repository = FakeNoteRepository(notes: saved.map { [$0] } ?? [])
        let images = FakeNoteImageRepository(images: storedImages, importResult: addedImage)
        let settings = FakeSettingsRepository(isAutosaveEnabled: autosave)
        self.addedImage = addedImage
        self.repository = repository
        self.images = images
        self.drafts = drafts
        self.settings = settings
        viewModel = NoteEditorViewModel(
            destination: destination,
            saveNote: SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider(Self.savedAt)),
            deleteNote: DeleteNoteUseCase(repository: repository, dateProvider: FixedDateProvider(Self.deletedAt)),
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: settings),
            getAutosave: GetAutosaveUseCase(settings: settings),
            keepDraft: KeepNoteDraftUseCase(drafts: drafts),
            discardDraft: DiscardNoteDraftUseCase(drafts: drafts),
            importImage: ImportNoteImageUseCase(repository: images),
            loadImageData: LoadNoteImageDataUseCase(repository: images),
            cameraAccess: FakeCameraAccess(),
            clock: clock,
            dateProvider: FixedDateProvider(.fixture)
        )
    }

    var state: NoteEditorState { viewModel.state }

    func send(_ intent: NoteEditorIntent) {
        viewModel.send(intent)
    }

    // MARK: - Cambios

    func setTitle(_ title: String) {
        send(.titleChanged(title))
    }

    func setText(_ text: String) {
        let end = text.utf16.count
        send(.contentChanged(plainText: text, selection: end..<end))
    }

    func applyColor(_ color: NoteColor) {
        send(.colorButtonTapped)
        send(.colorOptionTapped(color))
        send(.applyColorTapped)
    }

    /// Elige una foto y espera a que esté en el contenido.
    func addImage() async {
        send(.imagePicked(.imageFixture))
        await waitUntil { NoteImages.images(in: state.content).contains(addedImage) }
    }

    func apply(_ change: EditorChange) async {
        switch change {
        case .title:
            setTitle("Otro título")
        case .text:
            setText("Otro texto")
        case .format:
            send(.fieldFocused(.content))
            send(.selectionChanged(0..<3))
            send(.formatOptionTapped(.bold))
        case .task:
            send(.fieldFocused(.content))
            send(.selectionChanged(0..<0))
            send(.checklistButtonTapped)
        case .image:
            await addImage()
        case .color:
            applyColor(.pink)
        case .category:
            send(.categoryTapped(.work))
        case .pin:
            send(.pinTapped)
        }
    }

    // MARK: - Esperas

    /// Elige una foto y deja su importación a medias.
    func beginHeldImport() async {
        let held = images.heldImportCount
        images.holdImports()
        send(.imagePicked(.imageFixture))
        await waitUntil { images.heldImportCount == held + 1 }
    }

    /// Cambia el título y deja pasar la espera del guardado automático.
    func setTitleAndAutosave(_ title: String) async {
        setTitle(title)
        // La espera del guardado y la que cierra el paso de deshacer.
        await waitUntil { clock.sleeperCount == 2 }
        clock.advance(by: NoteEditorViewModel.autosaveDelay)
    }

    /// Toca "Guardar" y espera a que el guardado termine bien.
    func saveAndWait() async {
        let saves = repository.saveCallCount
        send(.saveTapped)
        await waitUntil { repository.saveCallCount == saves + 1 && state.saveStatus == .saved }
    }

    /// Toca "Guardar" y deja el guardado a medias en el repositorio.
    func beginHeldSave() async {
        repository.holdSaves()
        send(.saveTapped)
        await waitUntil { repository.heldSaveCount == 1 }
    }

    /// La app deja de estar activa y termina la escritura del borrador.
    func deactivateAndKeepDraft() async {
        let calls = drafts.calls.count
        send(.appDeactivated)
        await waitUntil { drafts.calls.count == calls + 1 }
    }

    /// Toca volver y espera al diálogo "¿Guardar los cambios?".
    func goBackToDialog() async {
        send(.backTapped)
        await waitUntil { state.isLeaveDialogPresented }
    }

    /// Da ocasión a que un guardado programado por error se registre en el reloj, y avanza mucho
    /// más que la espera del guardado automático.
    func letTimePass() async {
        for _ in 0..<3 {
            await yieldMany()
            clock.advance(by: .seconds(60))
        }
        await yieldMany()
    }

    /// Cierra `stream` pidiendo uno nuevo y devuelve todos los efectos que recibió.
    func received(from stream: AsyncStream<NoteEditorEffect>) async -> [NoteEditorEffect] {
        _ = viewModel.effects()
        var effects: [NoteEditorEffect] = []
        for await effect in stream { effects.append(effect) }
        return effects
    }
}

/// Cada tipo de cambio que el usuario puede hacer en el editor (spec 016, RF-13).
enum EditorChange: CaseIterable, Sendable {
    case title, text, format, task, image, color, category, pin
}
