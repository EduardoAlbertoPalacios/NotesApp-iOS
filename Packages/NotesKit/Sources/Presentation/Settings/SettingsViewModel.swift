import Common
import Domain
import Foundation
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    /// Tiempo que se muestra el aviso tras exportar (spec 015, plan D-25).
    static let bannerDuration: Duration = .seconds(5)

    private(set) var state: SettingsState
    @ObservationIgnored private var effectContinuation: AsyncStream<SettingsEffect>.Continuation?

    /// Última exportación recibida: la misma no vuelve a mostrar el aviso.
    @ObservationIgnored private var lastExportID: UUID?
    @ObservationIgnored private var bannerTimeout: Task<Void, Never>?

    private let setDefaultNoteColor: SetDefaultNoteColorUseCase
    private let setThemeMode: SetThemeModeUseCase
    private let observeThemeMode: ObserveThemeModeUseCase
    private let setNotesViewMode: SetNotesViewModeUseCase
    private let observeNotesViewMode: ObserveNotesViewModeUseCase
    private let getAutosave: GetAutosaveUseCase
    private let setAutosave: SetAutosaveUseCase
    private let observeAutosave: ObserveAutosaveUseCase
    private let observeTrash: ObserveTrashUseCase
    private let getTrashRetention: GetTrashRetentionUseCase
    private let dateProvider: any DateProvider
    private let clock: any Clock<Duration>

    init(
        getDefaultNoteColor: GetDefaultNoteColorUseCase,
        setDefaultNoteColor: SetDefaultNoteColorUseCase,
        getThemeMode: GetThemeModeUseCase,
        setThemeMode: SetThemeModeUseCase,
        observeThemeMode: ObserveThemeModeUseCase,
        getNotesViewMode: GetNotesViewModeUseCase,
        setNotesViewMode: SetNotesViewModeUseCase,
        observeNotesViewMode: ObserveNotesViewModeUseCase,
        getAutosave: GetAutosaveUseCase,
        setAutosave: SetAutosaveUseCase,
        observeAutosave: ObserveAutosaveUseCase,
        observeTrash: ObserveTrashUseCase,
        getTrashRetention: GetTrashRetentionUseCase,
        dateProvider: any DateProvider,
        clock: any Clock<Duration> = ContinuousClock(),
        appVersion: String
    ) {
        self.setDefaultNoteColor = setDefaultNoteColor
        self.setThemeMode = setThemeMode
        self.observeThemeMode = observeThemeMode
        self.setNotesViewMode = setNotesViewMode
        self.observeNotesViewMode = observeNotesViewMode
        self.getAutosave = getAutosave
        self.setAutosave = setAutosave
        self.observeAutosave = observeAutosave
        self.observeTrash = observeTrash
        self.getTrashRetention = getTrashRetention
        self.dateProvider = dateProvider
        self.clock = clock
        state = SettingsState(
            defaultColor: getDefaultNoteColor(),
            theme: getThemeMode(),
            notesViewMode: getNotesViewMode(),
            isAutosaveEnabled: getAutosave(),
            appVersion: appVersion
        )
    }

    /// Sigue los cambios del tema para que la fila muestre el vigente aunque cambie en otra ventana
    /// (spec 011, RF-2). Se llama desde `.task`: termina al cancelarse, y cada arranque pide un
    /// stream nuevo.
    func observeTheme() async {
        for await mode in observeThemeMode() where mode != state.theme {
            state.theme = mode
        }
    }

    /// Como `observeTheme()`, para la fila "Vista de notas" (spec 012, RF-7).
    func observeNotesView() async {
        for await mode in observeNotesViewMode() where mode != state.notesViewMode {
            state.notesViewMode = mode
        }
    }

    /// Como `observeTheme()`, para la fila "Guardado automático" (spec 016, RF-2). Lee el valor vigente
    /// en vez del que llega: con dos toques seguidos, el del primero llegaría tarde y desharía el segundo.
    func observeAutosaveSetting() async {
        for await _ in observeAutosave() {
            let isEnabled = getAutosave()
            if state.isAutosaveEnabled != isEnabled { state.isAutosaveEnabled = isEnabled }
        }
    }

    /// Cuenta las notas de la papelera para su fila, sin las vencidas (spec 014, RF-17 a RF-19, RF-65).
    /// Al volver de la papelera el `.task` se relanza y cuenta con el plazo que se haya elegido allí.
    func observeTrashCount() async {
        for await result in observeTrash() {
            switch result {
            case .success(let notes):
                state.trashCount =
                    NoteTrash.visible(in: notes, retention: getTrashRetention(), now: dateProvider.now()).count
            case .failure:
                state.trashCount = nil
            }
        }
    }

    /// Crea un stream nuevo por suscripción (ver `CLAUDE.md`).
    func effects() -> AsyncStream<SettingsEffect> {
        effectContinuation?.finish()
        let (stream, continuation) = AsyncStream.makeStream(of: SettingsEffect.self)
        effectContinuation = continuation
        return stream
    }

    func send(_ intent: SettingsIntent) {
        switch intent {
        case .backTapped:
            emit(.close)
        case .defaultColorRowTapped:
            // Siempre marca el vigente, no lo último que se tocó sin aplicar (RF-23, RF-40).
            state.colorSheet = NoteColorSheetState(selected: state.defaultColor)
        case .colorOptionTapped(let color):
            guard state.colorSheet != nil else { return }
            state.colorSheet?.selected = color
        case .applyColorTapped:
            guard let sheet = state.colorSheet else { return }
            state.colorSheet = nil
            apply(sheet.selected)
        case .colorSheetDismissed:
            state.colorSheet = nil
        case .saveErrorDismissed:
            state.saveError = nil
        case .themeRowTapped:
            state.isThemeSheetPresented = true
        case .themeOptionTapped(let mode):
            guard state.isThemeSheetPresented else { return }
            // Cualquier opción cierra la hoja, también la ya elegida (spec 011, RF-10, RF-11).
            state.isThemeSheetPresented = false
            apply(mode)
        case .themeSheetDismissed:
            state.isThemeSheetPresented = false
        case .notesViewRowTapped:
            state.isNotesViewSheetPresented = true
        case .notesViewOptionTapped(let mode):
            guard state.isNotesViewSheetPresented else { return }
            // Cualquier opción cierra la hoja, también la ya elegida (spec 012, RF-11, RF-12).
            state.isNotesViewSheetPresented = false
            apply(mode)
        case .notesViewSheetDismissed:
            state.isNotesViewSheetPresented = false
        case .autosaveRowTapped:
            setAutosaveEnabled(!state.isAutosaveEnabled)
        case .trashRowTapped:
            emit(.openTrash)
        case .exportRowTapped:
            emit(.openExport)
        case .helpRowTapped:
            emit(.openHelp)
        case .exportFinished(let summary):
            guard summary.id != lastExportID else { return }
            lastExportID = summary.id
            showBanner(summary)
        }
    }

    private func showBanner(_ summary: NoteExportSummary) {
        state.exportBanner = summary
        bannerTimeout?.cancel()
        let clock = clock
        bannerTimeout = Task { [weak self] in
            // `try?` justificado: `Clock.sleep` no usa typed throws y solo falla al cancelarse
            // (salió otro aviso), lo que se comprueba justo después.
            try? await clock.sleep(for: Self.bannerDuration)
            guard !Task.isCancelled else { return }
            self?.state.exportBanner = nil
        }
    }

    /// Con el mismo color solo se cierra la hoja. Con otro, queda vigente aunque no se pueda
    /// guardar (RF-57, D-12): el repositorio lo conserva en memoria y la pantalla avisa del fallo.
    private func apply(_ color: NoteColor) {
        guard color != state.defaultColor else { return }
        state.defaultColor = color
        do {
            try setDefaultNoteColor(color)
        } catch {
            // `error` es `AppError` (typed throws): cualquier caso se muestra igual, sin detalles técnicos (RF-58).
            state.saveError = .defaultColor
        }
    }

    /// Con el mismo tema no hace nada. Con otro, queda vigente aunque no se pueda guardar
    /// (spec 011, RF-29, RF-30): el repositorio lo publica antes de persistirlo y la pantalla avisa.
    private func apply(_ mode: ThemeMode) {
        guard mode != state.theme else { return }
        state.theme = mode
        do {
            try setThemeMode(mode)
        } catch {
            // `error` es `AppError` (typed throws): cualquier caso se muestra igual, sin detalles técnicos.
            state.saveError = .theme
        }
    }

    /// Con la misma vista no hace nada. Con otra, queda vigente aunque no se pueda guardar
    /// (spec 012, RF-43, RF-44): el repositorio la publica antes de persistirla y la pantalla avisa.
    private func apply(_ mode: NotesViewMode) {
        guard mode != state.notesViewMode else { return }
        state.notesViewMode = mode
        do {
            try setNotesViewMode(mode)
        } catch {
            // `error` es `AppError` (typed throws): cualquier caso se muestra igual, sin detalles técnicos.
            state.saveError = .notesView
        }
    }

    /// Queda vigente aunque no se pueda guardar (spec 016, RF-7, RF-8): el repositorio lo conserva en
    /// memoria y la pantalla avisa.
    private func setAutosaveEnabled(_ isEnabled: Bool) {
        state.isAutosaveEnabled = isEnabled
        do {
            try setAutosave(isEnabled)
        } catch {
            // `error` es `AppError` (typed throws): cualquier caso se muestra igual, sin detalles técnicos.
            state.saveError = .autosave
        }
    }

    private func emit(_ effect: SettingsEffect) {
        effectContinuation?.yield(effect)
    }
}
