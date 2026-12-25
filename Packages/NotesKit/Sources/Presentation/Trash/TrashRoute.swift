import Common
import Domain
import SwiftUI

/// Pantalla "Papelera" (spec 014), a la que se llega desde "Ajustes".
public struct TrashRoute: View {
    @State private var viewModel: TrashViewModel
    @Environment(\.scenePhase) private var scenePhase
    private let onClose: @MainActor () -> Void

    /// - Parameter onClose: vuelve a "Ajustes" (RF-21).
    public init(
        observeTrash: ObserveTrashUseCase,
        restoreNote: RestoreNoteUseCase,
        deleteTrashedNotes: DeleteTrashedNotesUseCase,
        getRetention: GetTrashRetentionUseCase,
        setRetention: SetTrashRetentionUseCase,
        dateProvider: any DateProvider = SystemDateProvider(),
        clock: any Clock<Duration> = ContinuousClock(),
        onClose: @escaping @MainActor () -> Void
    ) {
        _viewModel = State(
            initialValue: TrashViewModel(
                observeTrash: observeTrash,
                restoreNote: restoreNote,
                deleteTrashedNotes: deleteTrashedNotes,
                getRetention: getRetention,
                setRetention: setRetention,
                dateProvider: dateProvider,
                clock: clock
            )
        )
        self.onClose = onClose
    }

    public var body: some View {
        TrashScreen(state: viewModel.state, onIntent: { viewModel.send($0) })
            // Cabecera propia, como "Ajustes"; el gesto de volver del sistema sigue activo.
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { viewModel.send(.becameActive) }
            }
            .task {
                for await effect in viewModel.effects() {
                    switch effect {
                    case .close:
                        onClose()
                    case .announce(let banner):
                        AccessibilityNotification.Announcement(TrashStrings.text(banner)).post()
                    }
                }
            }
            .task { await viewModel.start() }
            .task { await viewModel.refreshPeriodically() }
    }
}
