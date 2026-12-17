import Domain
import Foundation
import Observation

@MainActor
@Observable
final class NoteListViewModel {
    /// Tiempo que se muestra el aviso tras eliminar, con VoiceOver desactivado (spec 003, RF-12).
    static let bannerDuration: Duration = .seconds(5)
    /// Tiempo sin cambios en el buscador antes de anunciar el resultado a VoiceOver (spec 004, RF-42).
    static let announcementDelay: Duration = .seconds(1)

    private(set) var state: NoteListState
    /// Cambia con cada reintento; la Route lo usa como `id` de su `.task` para reiniciar la carga.
    private(set) var reloadToken = 0
    @ObservationIgnored private var effectContinuation: AsyncStream<NoteListEffect>.Continuation?
    /// Última eliminación recibida: la misma no vuelve a mostrar el aviso.
    @ObservationIgnored private var lastDeletionID: UUID?
    @ObservationIgnored private var isVoiceOverRunning = false
    @ObservationIgnored private var bannerTimeout: Task<Void, Never>?
    @ObservationIgnored private var pendingAnnouncement: Task<Void, Never>?

    private let observeNotes: ObserveNotesUseCase
    private let seedSampleNotes: SeedSampleNotesUseCase
    private let restoreNote: RestoreNoteUseCase
    private let deleteNoteImages: DeleteNoteImagesUseCase
    private let imagePurge: NoteImagePurge
    private let setNotesViewMode: SetNotesViewModeUseCase
    private let observeNotesViewMode: ObserveNotesViewModeUseCase
    private let clock: any Clock<Duration>

    init(
        observeNotes: ObserveNotesUseCase,
        seedSampleNotes: SeedSampleNotesUseCase,
        restoreNote: RestoreNoteUseCase,
        deleteNoteImages: DeleteNoteImagesUseCase,
        imagePurge: NoteImagePurge,
        getNotesViewMode: GetNotesViewModeUseCase,
        setNotesViewMode: SetNotesViewModeUseCase,
        observeNotesViewMode: ObserveNotesViewModeUseCase,
        clock: any Clock<Duration>
    ) {
        self.observeNotes = observeNotes
        self.seedSampleNotes = seedSampleNotes
        self.restoreNote = restoreNote
        self.deleteNoteImages = deleteNoteImages
        self.imagePurge = imagePurge
        self.setNotesViewMode = setNotesViewMode
        self.observeNotesViewMode = observeNotesViewMode
        self.clock = clock
        // Aquí y no al observar: la primera pantalla ya sale en la vista guardada (spec 012, RF-40).
        state = NoteListState(viewMode: getNotesViewMode())
    }

    /// Crea un stream nuevo por suscripción (ver `CLAUDE.md`).
    func effects() -> AsyncStream<NoteListEffect> {
        effectContinuation?.finish()
        let (stream, continuation) = AsyncStream.makeStream(of: NoteListEffect.self)
        effectContinuation = continuation
        return stream
    }

    func send(_ intent: NoteListIntent) {
        switch intent {
        case .retryTapped:
            reloadToken &+= 1
        case .newNoteTapped:
            // Abrir otra pantalla deja la eliminación como definitiva (spec 003, RF-20, RF-21).
            hideBanner()
            // La nota nueva toma la categoría del filtro seleccionado (spec 009, RF-26 a RF-28).
            emit(.open(.newNote(category: state.selectedCategory)))
        case .noteTapped(let note):
            hideBanner()
            emit(.open(.note(note)))
        case .noteDeleted(let deletion):
            guard deletion.id != lastDeletionID else { return }
            lastDeletionID = deletion.id
            showBanner(.deleted(deletion.note))
        case .undoTapped:
            guard case .deleted(let note) = state.banner else { return }
            // Recuperar la nota conserva sus imágenes: no es una eliminación definitiva (RF-48).
            hideBanner(isFinal: false)
            Task { await restore(note) }
        case .voiceOverChanged(let isRunning):
            guard isRunning != isVoiceOverRunning else { return }
            isVoiceOverRunning = isRunning
            // Al desactivar VoiceOver, el aviso visible empieza una espera nueva de 5 s.
            if state.banner != nil { scheduleBannerTimeout() }
        case .movedToBackground:
            hideBanner()
        case .searchTextChanged(let text):
            // Se acepta también cargando o con error: se aplica al llegar las notas (spec 004, RF-37, RF-38).
            guard text != state.searchText else { return }
            setSearchText(text)
        case .clearSearchTapped:
            guard !state.searchText.isEmpty else { return }
            setSearchText("")
        case .filterTapped(let category):
            // El filtro ya seleccionado o deshabilitado no cambia nada (spec 009, RF-5, RF-42).
            guard category != state.selectedCategory, state.areFiltersEnabled else { return }
            selectFilter(category)
        case .settingsTapped:
            // Como "Nueva nota": abrir otra pantalla deja la eliminación como definitiva (spec 003, RF-20).
            hideBanner()
            emit(.open(.settings))
        case .viewModeTapped(let mode):
            apply(mode)
        case .viewSaveErrorDismissed:
            state.isViewSaveErrorPresented = false
        }
    }

    // MARK: - Vista de las notas (spec 012)

    /// Sigue los cambios hechos en "Ajustes" o en otra ventana (RF-14). Se llama desde `.task`:
    /// termina al cancelarse, y cada arranque pide un stream nuevo que empieza por la vista vigente.
    func observeViewMode() async {
        for await mode in observeNotesViewMode() where mode != state.viewMode {
            state.viewMode = mode
        }
    }

    /// Con la misma vista no hace nada (RF-4). Con otra, queda vigente aunque no se pueda guardar
    /// (RF-43, RF-44): el repositorio la publica antes de persistirla y la pantalla avisa.
    private func apply(_ mode: NotesViewMode) {
        guard mode != state.viewMode else { return }
        state.viewMode = mode
        do {
            try setNotesViewMode(mode)
        } catch {
            // `error` es `AppError` (typed throws): cualquier caso se muestra igual, sin detalles técnicos.
            state.isViewSaveErrorPresented = true
        }
    }

    // MARK: - Búsqueda (spec 004)

    private func setSearchText(_ text: String) {
        state.searchText = text
        updateResults()
        scheduleAnnouncement()
    }

    /// Vuelve a filtrar con la categoría, el texto y las notas actuales (spec 004, RF-1, RF-3, RF-26 a RF-29;
    /// spec 009, RF-8 a RF-12, RF-20, RF-23, RF-33 a RF-35).
    private func updateResults() {
        if let category = state.selectedCategory {
            state.categoryNotes = state.notes.filter { $0.category == category }
        } else {
            state.categoryNotes = []
        }
        state.results = state.isSearching ? NoteSearch.filter(state.notesInFilter, query: state.searchText) : []
    }

    /// Cada cambio reinicia la espera: solo se anuncia tras 1 s sin cambios (RF-42 a RF-44).
    private func scheduleAnnouncement() {
        pendingAnnouncement?.cancel()
        pendingAnnouncement = nil
        guard state.isSearching else { return }
        let clock = clock
        pendingAnnouncement = Task { [weak self] in
            // `try?` justificado: `Clock.sleep` no usa typed throws y solo falla al cancelarse
            // (el texto volvió a cambiar), lo que se comprueba justo después.
            try? await clock.sleep(for: Self.announcementDelay)
            guard !Task.isCancelled else { return }
            self?.announceResults()
        }
    }

    private func announceResults() {
        // Sin notas cargadas no hay resultado que anunciar (buscador deshabilitado, RF-32 a RF-36).
        guard state.isSearching, state.isSearchEnabled else { return }
        if state.hasNoResults {
            emit(.announce(.noMatches(state.searchText.trimmingCharacters(in: .whitespacesAndNewlines))))
        } else {
            emit(.announce(.results(state.results.count)))
        }
    }

    // MARK: - Filtro por categoría (spec 009)

    private func selectFilter(_ category: NoteCategory?) {
        state.selectedCategory = category
        updateResults()
        // El anuncio del filtro sustituye al de la búsqueda pendiente: no se oyen dos seguidos (D-9).
        pendingAnnouncement?.cancel()
        pendingAnnouncement = nil
        emit(.announce(filterAnnouncement()))
    }

    /// Lo que queda visible tras cambiar de filtro (RF-48 a RF-50).
    private func filterAnnouncement() -> NoteListAnnouncement {
        if state.hasNoResults {
            return .noMatches(state.searchText.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if state.isSearching {
            return .results(state.results.count)
        }
        if let category = state.selectedCategory, state.isCategoryEmpty {
            return .emptyCategory(category)
        }
        return .notes(state.notesInFilter.count)
    }

    // MARK: - Aviso tras eliminar (spec 003)

    private func restore(_ note: Note) async {
        do {
            try await restoreNote(note)
        } catch {
            // `error` es `AppError` (typed throws): mensaje sin detalles técnicos y la nota se da por perdida (RF-30, RF-31).
            showBanner(.restoreFailed)
        }
    }

    private func showBanner(_ banner: NoteListBanner) {
        // Otro aviso sustituye al de una eliminación: esa queda definitiva.
        if case .deleted(let previous) = state.banner, banner != state.banner {
            deleteImages(of: previous)
        }
        state.banner = banner
        scheduleBannerTimeout()
    }

    /// Ocultar el aviso descarta la copia: la eliminación queda definitiva (RF-14, RF-23) y se
    /// borran los archivos de sus imágenes (spec 010, RF-48), salvo al recuperarla con "Deshacer".
    private func hideBanner(isFinal: Bool = true) {
        bannerTimeout?.cancel()
        bannerTimeout = nil
        if isFinal, case .deleted(let note) = state.banner {
            deleteImages(of: note)
        }
        state.banner = nil
    }

    private func deleteImages(of note: Note) {
        guard !note.imageIDs.isEmpty else { return }
        let deleteNoteImages = deleteNoteImages
        Task {
            // `try?` justificado (plan 010, D-24): si falla, solo queda un archivo sin nota, que la
            // limpieza del siguiente arranque elimina. No se muestra al usuario.
            try? await deleteNoteImages(for: note)
        }
    }

    /// Con VoiceOver activo el aviso no caduca (RF-13); si no, se oculta a los 5 s (RF-12).
    private func scheduleBannerTimeout() {
        bannerTimeout?.cancel()
        bannerTimeout = nil
        guard !isVoiceOverRunning else { return }
        let clock = clock
        bannerTimeout = Task { [weak self] in
            // `try?` justificado: `Clock.sleep` no usa typed throws y solo falla al cancelarse
            // (el aviso cambió o se ocultó antes), lo que se comprueba justo después.
            try? await clock.sleep(for: Self.bannerDuration)
            guard !Task.isCancelled else { return }
            self?.hideBanner()
        }
    }

    private func emit(_ effect: NoteListEffect) {
        effectContinuation?.yield(effect)
    }

    /// Siembra las notas de ejemplo si hace falta y observa las notas hasta que se cancele la tarea.
    func start() async {
        state.isLoading = true
        state.loadError = nil
        do {
            try await seedSampleNotes()
        } catch {
            // `error` es `AppError` (typed throws). Una cancelación no se muestra como error.
            guard !Task.isCancelled else { return }
            showLoadError()
            return
        }
        // Una vez por proceso, después de sembrar y antes de observar (plan 010, D-24).
        await imagePurge.runOnce()
        for await result in observeNotes() {
            switch result {
            case .success(let notes):
                state.notes = notes
                state.isLoading = false
                state.loadError = nil
                // Sin notas, el buscador se deshabilita: un texto que no se puede borrar no se conserva (RF-33).
                if notes.isEmpty, !state.searchText.isEmpty {
                    state.searchText = ""
                    pendingAnnouncement?.cancel()
                    pendingAnnouncement = nil
                }
                // Sin notas, los filtros se deshabilitan y vuelven a "Todas" (spec 009, RF-52).
                if notes.isEmpty {
                    state.selectedCategory = nil
                }
                updateResults()
            case .failure:
                guard !Task.isCancelled else { return }
                showLoadError()
            }
        }
    }

    private func showLoadError() {
        state.isLoading = false
        state.loadError = .loadFailed
    }
}
