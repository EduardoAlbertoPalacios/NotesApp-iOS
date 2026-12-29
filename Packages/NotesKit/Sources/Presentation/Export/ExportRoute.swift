import Common
import Domain
import SwiftUI

/// Pantalla "Exportar notas" (spec 015), a la que se llega desde "Ajustes".
public struct ExportRoute: View {
    @State private var viewModel: ExportViewModel
    private let onClose: @MainActor () -> Void
    private let onFinished: @MainActor (NoteExportSummary) -> Void

    /// - Parameters:
    ///   - onClose: vuelve a "Ajustes" (RF-3, RF-22).
    ///   - onFinished: vuelve a "Ajustes", que muestra el aviso (RF-31, RF-32).
    public init(
        observeNotes: ObserveNotesUseCase,
        prepareExport: PrepareNoteExportUseCase,
        discardExport: DiscardNoteExportUseCase,
        dateProvider: any DateProvider = SystemDateProvider(),
        clock: any Clock<Duration> = ContinuousClock(),
        onClose: @escaping @MainActor () -> Void,
        onFinished: @escaping @MainActor (NoteExportSummary) -> Void
    ) {
        _viewModel = State(
            initialValue: ExportViewModel(
                observeNotes: observeNotes,
                prepareExport: prepareExport,
                discardExport: discardExport,
                dateProvider: dateProvider,
                clock: clock
            )
        )
        self.onClose = onClose
        self.onFinished = onFinished
    }

    public var body: some View {
        ExportScreen(state: viewModel.state, onIntent: { viewModel.send($0) })
            // Cabecera propia, como "Ajustes"; el gesto de volver del sistema sigue activo.
            .toolbar(.hidden, for: .navigationBar)
            .onDisappear { viewModel.send(.disappeared) }
            .task {
                for await effect in viewModel.effects() {
                    switch effect {
                    case .close:
                        onClose()
                    case .finished(let summary):
                        onFinished(summary)
                    case .announce(let announcement):
                        AccessibilityNotification.Announcement(ExportStrings.text(announcement)).post()
                    }
                }
            }
            .task { await viewModel.start() }
    }
}
