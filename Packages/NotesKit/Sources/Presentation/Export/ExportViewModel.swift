import Common
import Domain
import Foundation
import Observation

@MainActor
@Observable
final class ExportViewModel {
    /// Tiempo que se muestra el aviso de fallo (plan D-24).
    static let bannerDuration: Duration = .seconds(5)

    private(set) var state = ExportState()
    @ObservationIgnored private var effectContinuation: AsyncStream<ExportEffect>.Continuation?
    /// Las notas de la lista, en su orden.
    @ObservationIgnored private var notes: [Note] = []
    @ObservationIgnored private var preparation: Task<Void, Never>?
    @ObservationIgnored private var bannerTimeout: Task<Void, Never>?

    private let observeNotes: ObserveNotesUseCase
    private let prepareExport: PrepareNoteExportUseCase
    private let discardExport: DiscardNoteExportUseCase
    private let dateProvider: any DateProvider
    private let dateFormatter: NoteDateFormatter
    private let clock: any Clock<Duration>

    init(
        observeNotes: ObserveNotesUseCase,
        prepareExport: PrepareNoteExportUseCase,
        discardExport: DiscardNoteExportUseCase,
        dateProvider: any DateProvider,
        dateFormatter: NoteDateFormatter = NoteDateFormatter(),
        clock: any Clock<Duration>
    ) {
        self.observeNotes = observeNotes
        self.prepareExport = prepareExport
        self.discardExport = discardExport
        self.dateProvider = dateProvider
        self.dateFormatter = dateFormatter
        self.clock = clock
    }

    /// Crea un stream nuevo por suscripción (ver `CLAUDE.md`).
    func effects() -> AsyncStream<ExportEffect> {
        effectContinuation?.finish()
        let (stream, continuation) = AsyncStream.makeStream(of: ExportEffect.self)
        effectContinuation = continuation
        return stream
    }

    func send(_ intent: ExportIntent) {
        switch intent {
        case .backTapped:
            cancelExport()
            emit(.close)
        case .disappeared:
            cancelExport()
        case .noteTapped(let id):
            guard !state.isExporting, state.items.contains(where: { $0.id == id }) else { return }
            state.selectedIDs.formSymmetricDifference([id])
        case .toggleAllTapped:
            guard !state.isExporting else { return }
            state.selectedIDs = state.isAllSelected ? [] : Set(state.items.map(\.id))
        case .exportTapped:
            guard state.canExport else { return }
            startExport()
        case .exportSaved:
            guard let export = endSaving() else { return }
            emit(
                .finished(
                    NoteExportSummary(noteCount: export.noteCount, hasMissingImages: export.hasMissingImages)))
        case .exportCancelled:
            _ = endSaving()
        case .exportFailed:
            guard endSaving() != nil else { return }
            showFailure()
        }
    }

    /// Observa las notas hasta que se cancele la tarea.
    func start() async {
        for await result in observeNotes() {
            state.isLoading = false
            switch result {
            case .success(let notes):
                state.hasLoadError = false
                self.notes = notes
                // Una nota eliminada en otra ventana sale también de la selección (CL-20). Si la lectura
                // falla no se toca: la siguiente puede salir bien.
                state.selectedIDs.formIntersection(notes.map(\.id))
            case .failure:
                state.hasLoadError = true
                notes = []
            }
            state.items = notes.map { ExportItem(id: $0.id, title: NoteExportNaming.visibleTitle($0.title)) }
        }
    }

    // MARK: - Exportar

    private func startExport() {
        let documents = documents(for: notes.filter { state.selectedIDs.contains($0.id) })
        let archiveName = NoteExportNaming.archiveName(
            prefix: ExportStrings.archivePrefix, date: dateProvider.now(), timeZone: dateFormatter.calendar.timeZone)
        hideBanner()
        state.phase = .preparing
        emit(.announce(.started))
        preparation = Task { await prepare(documents, archiveName: archiveName) }
    }

    /// Los textos quedan fijados aquí: lo que se edite después no entra en la exportación (CL-21).
    private func documents(for notes: [Note]) -> [NoteExportDocument] {
        let fileNames = NoteExportNaming.fileNames(for: notes.map(\.title), untitled: ExportStrings.untitled)
        return zip(notes, fileNames).map { note, fileName in
            NoteExportDocument(
                fileName: fileName,
                title: NoteExportNaming.visibleTitle(note.title),
                details: ExportStrings.details(
                    category: note.category, date: dateFormatter.fullString(for: note.updatedAt)),
                blocks: note.blocks
            )
        }
    }

    private func prepare(_ documents: [NoteExportDocument], archiveName: String) async {
        let export: NoteExport?
        do {
            export = try await prepareExport(documents, archiveName: archiveName)
        } catch {
            // `error` es `NoteExportError` (typed throws): cualquier caso se muestra igual (RF-33). Si se
            // canceló mientras fallaba, el usuario ya no espera nada (RF-22).
            guard !Task.isCancelled else { return }
            state.phase = .selecting
            showFailure()
            return
        }
        guard let export else { return }
        guard !Task.isCancelled else {
            // Se canceló justo al terminar: nadie va a guardar el archivo (RF-37).
            await discardExport(export)
            return
        }
        state.phase = .saving(export)
    }

    /// Cancela lo que haya en curso, sin aviso (RF-21, RF-22).
    private func cancelExport() {
        preparation?.cancel()
        preparation = nil
        if endSaving() == nil { state.phase = .selecting }
    }

    /// Termina la espera del selector y borra el archivo preparado (RF-37). `nil` si no se estaba guardando.
    private func endSaving() -> NoteExport? {
        guard case .saving(let export) = state.phase else { return nil }
        state.phase = .selecting
        let discardExport = discardExport
        Task { await discardExport(export) }
        return export
    }

    // MARK: - Aviso

    private func showFailure() {
        state.isFailureBannerVisible = true
        emit(.announce(.failed))
        bannerTimeout?.cancel()
        let clock = clock
        bannerTimeout = Task { [weak self] in
            // `try?` justificado: `Clock.sleep` no usa typed throws y solo falla al cancelarse
            // (salió otro aviso o se ocultó), lo que se comprueba justo después.
            try? await clock.sleep(for: Self.bannerDuration)
            guard !Task.isCancelled else { return }
            self?.state.isFailureBannerVisible = false
        }
    }

    private func hideBanner() {
        bannerTimeout?.cancel()
        bannerTimeout = nil
        state.isFailureBannerVisible = false
    }

    private func emit(_ effect: ExportEffect) {
        effectContinuation?.yield(effect)
    }
}
