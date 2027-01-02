import SwiftUI
import UIKit

extension View {
    /// Mantiene el gesto de volver desde el borde en una pantalla con cabecera propia: ocultar la barra
    /// de navegación lo desactiva (spec 017, RF-4).
    func swipeBackEnabled() -> some View {
        background(SwipeBackGesture().accessibilityHidden(true))
    }
}

private struct SwipeBackGesture: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> SwipeBackController { SwipeBackController() }
    func updateUIViewController(_ controller: SwipeBackController, context: Context) {}
}

/// Solo actúa mientras su pantalla está visible: al salir devuelve el gesto como estaba, porque el
/// editor lo necesita desactivado (spec 016).
private final class SwipeBackController: UIViewController, UIGestureRecognizerDelegate {
    private weak var gesture: UIGestureRecognizer?
    private weak var previousDelegate: (any UIGestureRecognizerDelegate)?
    private var wasEnabled = true

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let gesture = navigationController?.interactivePopGestureRecognizer else { return }
        // También se llama tras un deslizamiento cancelado: entonces solo hay que volver a activarlo.
        if self.gesture == nil {
            self.gesture = gesture
            previousDelegate = gesture.delegate
            wasEnabled = gesture.isEnabled
        }
        gesture.delegate = self
        gesture.isEnabled = true
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard let gesture else { return }
        // Si otra pantalla ya tomó el gesto, no se toca.
        if gesture.delegate === self {
            gesture.delegate = previousDelegate
            gesture.isEnabled = wasEnabled
        }
        self.gesture = nil
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let navigationController else { return false }
        return navigationController.viewControllers.count > 1 && navigationController.transitionCoordinator == nil
    }
}
