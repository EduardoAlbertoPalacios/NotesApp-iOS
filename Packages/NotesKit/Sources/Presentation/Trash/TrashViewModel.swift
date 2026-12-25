import Common
import Domain
import Foundation
import Observation

@MainActor
@Observable
final class TrashViewModel {
    /// Tiempo que se muestra el aviso inferior (RF-33).
    static let bannerDuration: Duration = .seconds(5)
    /// Cada cuánto se recalculan los días que faltan con la pantalla abierta (plan D-19).
    static let refreshInterval: Duration = .seconds(60)

    private(set) var state: TrashState
    @ObservationIgnored private var effectContinuation: AsyncStream<TrashEffect>.Continuation?
    /// Todas las notas de la papelera, también las vencidas que aún no se han borrado.
    @ObservationIgnored private var trashed: [TrashedNote] = []
    /// `true` desde que se quita la hoja hasta que termina de cerrarse.
    @ObservationIgnored private var isSheetClosing = false
    /// Confirmación que espera a que se cierre la hoja: SwiftUI puede descartar la que se presenta antes
    /// (plan D-22).
    @ObservationIgnored private var pendingConfirmation: TrashConfirmation?
    @ObservationIgnored private var bannerTimeout: Task<Void, Never>?

    private let observeTrash: ObserveTrashUseCase
    private let restoreNote: RestoreNoteUseCase
    private let deleteTrashedNotes: DeleteTrashedNotesUseCase
    private let getRetention: GetTrashRetentionUseCase
    private let setRetention: SetTrashRetentionUseCase
    private let dateProvider: any DateProvider
    private let clock: any Clock<Duration>

    init(
        observeTrash: ObserveTrashUseCase,
        restoreNote: RestoreNoteUseCase,
        deleteTrashedNotes: DeleteTrashedNotesUseCase,
        getRetention: GetTrashRetentionUseCase,
        setRetention: SetTrashRetentionUseCase,
        dateProvider: any DateProvider,
        clock: any Clock<Duration>
    ) {
        self.observeTrash = observeTrash
        self.restoreNote = restoreNote
        self.deleteTrashedNotes = deleteTrashedNotes
        self.getRetention = getRetention
        self.setRetention = setRetention
        self.dateProvider = dateProvider
        self.clock = clock
        state = TrashState(retention: getRetention())
    }

    /// Crea un stream nuevo por suscripción (ver `CLAUDE.md`).
    func effects() -> AsyncStream<TrashEffect> {
        effectContinuation?.finish()
        let (stream, continuation) = AsyncStream.makeStream(of: TrashEffect.self)
        effectContinuation = continuation
        return stream
    }

    func send(_ intent: TrashIntent) {
        switch intent {
        case .backTapped:
            emit(.close)
        case .noteTapped(let note):
            guard state.sheet == nil, !isSheetClosing else { return }
            state.sheet = .actions(note)
        case .restoreTapped:
            guard case .actions(let note) = state.sheet else { return }
            closeSheet()
            Task { await restore(note) }
        case .deleteTapped:
            guard case .actions(let note) = state.sheet else { return }
            closeSheet()
            ask(.delete(note))
        case .emptyTapped:
            guard !state.items.isEmpty else { return }
            ask(.empty(state.items.map(\.trashed)))
        case .retentionButtonTapped:
            guard state.sheet == nil, !isSheetClosing else { return }
            state.sheet = .retention
        case .retentionOptionTapped(let retention):
            guard state.sheet == .retention else { return }
            closeSheet()
            choose(retention)
        case .sheetDismissed:
            guard state.sheet != nil else { return }
            closeSheet()
        case .sheetClosed:
            isSheetClosing = false
            if let confirmation = pendingConfirmation {
                pendingConfirmation = nil
                state.confirmation = confirmation
            }
        case .confirmed(let confirmation):
            state.confirmation = nil
            confirm(confirmation)
        case .confirmationDismissed:
            state.confirmation = nil
        case .becameActive:
            refresh()
        }
    }

    /// Observa la papelera hasta que se cancele la tarea.
    func start() async {
        for await result in observeTrash() {
            state.isLoading = false
            switch result {
            case .success(let notes):
                state.hasLoadError = false
                trashed = notes
            case .failure:
                state.hasLoadError = true
                trashed = []
            }
            refresh()
        }
    }

    /// Las notas vencen con el paso del tiempo, aunque no cambien los datos (RF-25, RF-65).
    func refreshPeriodically() async {
        while !Task.isCancelled {
            // `try?` justificado: `Clock.sleep` no usa typed throws y solo falla al cancelarse,
            // lo que se comprueba justo después.
            try? await clock.sleep(for: Self.refreshInterval)
            guard !Task.isCancelled else { return }
            refresh()
        }
    }

    private func refresh() {
        let now = dateProvider.now()
        let retention = getRetention()
        state.retention = retention
        state.items = NoteTrash.visible(in: trashed, retention: retention, now: now).map { note in
            TrashItem(trashed: note, daysLeft: NoteTrash.daysLeft(for: note, retention: retention, now: now))
        }
        // La nota de la hoja venció o se fue de la papelera en otra ventana (CL-14).
        if case .actions(let note) = state.sheet, !state.items.contains(where: { $0.id == note.id }) {
            closeSheet()
        }
    }

    // MARK: - Restaurar y eliminar

    private func restore(_ note: TrashedNote) async {
        do {
            try await restoreNote(id: note.id)
        } catch {
            // `error` es `AppError` (typed throws): cualquier caso se muestra igual, sin detalles técnicos.
            showBanner(.failure(.restore))
            return
        }
        showBanner(.restored)
    }

    private func confirm(_ confirmation: TrashConfirmation) {
        switch confirmation {
        case .delete(let note):
            Task { await delete([note], failure: .delete) }
        case .empty(let notes):
            Task { await delete(notes, failure: .empty) }
        case .retention(let retention, _):
            apply(retention)
        }
    }

    private func delete(_ notes: [TrashedNote], failure: TrashFailure) async {
        do {
            try await deleteTrashedNotes(notes)
        } catch {
            // `error` es `AppError` (typed throws): cualquier caso se muestra igual, sin detalles técnicos.
            showBanner(.failure(failure))
        }
    }

    // MARK: - Plazo

    private func choose(_ retention: TrashRetention) {
        guard retention != state.retention else { return }
        guard !state.isLoading, !state.hasLoadError else {
            // Sin leer la papelera no se sabe a qué notas afecta: un plazo más corto podría
            // eliminarlas sin avisar (RF-54).
            if isShorter(retention, than: state.retention) {
                showBanner(.failure(.saveRetention))
            } else {
                apply(retention)
            }
            return
        }
        let expiring = NoteTrash.expired(
            in: state.items.map(\.trashed), retention: retention, now: dateProvider.now())
        if expiring.isEmpty {
            apply(retention)
        } else {
            ask(.retention(retention, expiring: expiring.count))
        }
    }

    /// Primero se guarda el plazo y después se eliminan las vencidas: nada se elimina con un plazo
    /// que no se pudo guardar (RF-62, plan D-24).
    private func apply(_ retention: TrashRetention) {
        do {
            try setRetention(retention)
        } catch {
            // `error` es `AppError` (typed throws): cualquier caso se muestra igual, sin detalles técnicos.
            showBanner(.failure(.saveRetention))
            return
        }
        refresh()
        let expired = NoteTrash.expired(in: trashed, retention: retention, now: dateProvider.now())
        guard !expired.isEmpty else { return }
        let deleteTrashedNotes = deleteTrashedNotes
        Task {
            // `try?` justificado (RF-65, RF-66): si falla, las vencidas ya no se muestran y se
            // vuelven a intentar borrar al abrir la app o volver a primer plano, sin avisar.
            try? await deleteTrashedNotes(expired)
        }
    }

    private func isShorter(_ lhs: TrashRetention, than rhs: TrashRetention) -> Bool {
        (lhs.days ?? .max) < (rhs.days ?? .max)
    }

    // MARK: - Hoja, confirmación y aviso

    private func closeSheet() {
        state.sheet = nil
        isSheetClosing = true
    }

    private func ask(_ confirmation: TrashConfirmation) {
        if isSheetClosing {
            pendingConfirmation = confirmation
        } else {
            state.confirmation = confirmation
        }
    }

    private func showBanner(_ banner: TrashBanner) {
        state.banner = banner
        emit(.announce(banner))
        bannerTimeout?.cancel()
        let clock = clock
        bannerTimeout = Task { [weak self] in
            // `try?` justificado: `Clock.sleep` no usa typed throws y solo falla al cancelarse
            // (salió otro aviso), lo que se comprueba justo después.
            try? await clock.sleep(for: Self.bannerDuration)
            guard !Task.isCancelled else { return }
            self?.state.banner = nil
        }
    }

    private func emit(_ effect: TrashEffect) {
        effectContinuation?.yield(effect)
    }
}
