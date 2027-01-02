import Domain
import SwiftUI

/// Pantalla "Ayuda y comentarios" (spec 017), a la que se llega desde "Ajustes".
public struct HelpRoute: View {
    /// En `@State`: conserva la búsqueda y las preguntas abiertas al girar o cambiar de app, y empieza
    /// de cero al volver a entrar (RF-27 a RF-30, plan D-10).
    @State private var viewModel: HelpViewModel
    private let onClose: @MainActor () -> Void

    /// - Parameter onClose: vuelve a "Ajustes" (RF-3).
    public init(
        getQuestions: GetHelpQuestionsUseCase,
        clock: any Clock<Duration> = ContinuousClock(),
        onClose: @escaping @MainActor () -> Void
    ) {
        _viewModel = State(initialValue: HelpViewModel(getQuestions: getQuestions, clock: clock))
        self.onClose = onClose
    }

    public var body: some View {
        HelpScreen(state: viewModel.state, onIntent: { viewModel.send($0) })
            // Cabecera propia, como "Ajustes"; ocultar la barra desactiva el gesto de volver (RF-4).
            .toolbar(.hidden, for: .navigationBar)
            .swipeBackEnabled()
            .task {
                for await effect in viewModel.effects() {
                    switch effect {
                    case .close:
                        onClose()
                    case .announce(let announcement):
                        AccessibilityNotification.Announcement(HelpStrings.text(announcement)).post()
                    }
                }
            }
    }
}
