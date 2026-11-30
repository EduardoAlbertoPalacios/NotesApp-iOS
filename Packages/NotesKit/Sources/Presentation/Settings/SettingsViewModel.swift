import Common
import Domain
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    private(set) var state: SettingsState
    @ObservationIgnored private var effectContinuation: AsyncStream<SettingsEffect>.Continuation?

    private let setDefaultNoteColor: SetDefaultNoteColorUseCase

    init(
        getDefaultNoteColor: GetDefaultNoteColorUseCase,
        setDefaultNoteColor: SetDefaultNoteColorUseCase,
        appVersion: String
    ) {
        self.setDefaultNoteColor = setDefaultNoteColor
        state = SettingsState(defaultColor: getDefaultNoteColor(), appVersion: appVersion)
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
            state.isSaveErrorPresented = false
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
            state.isSaveErrorPresented = true
        }
    }

    private func emit(_ effect: SettingsEffect) {
        effectContinuation?.yield(effect)
    }
}
