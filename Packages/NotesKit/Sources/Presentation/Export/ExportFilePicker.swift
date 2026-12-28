import Domain
import SwiftUI
import UIKit

/// Presenta el selector de archivos del sistema mientras haya `export` (spec 015, RF-26; plan D-23). Copia
/// el archivo preparado al destino que elija el usuario y no deja otras copias en la app (RF-37).
struct ExportFilePicker: UIViewControllerRepresentable {
    let export: NoteExport?
    let onSaved: () -> Void
    let onCancelled: () -> Void
    let onFailed: () -> Void

    /// Tema de la app: se aplica al selector, como al menú de compartir (spec 011, RF-19).
    @Environment(\.colorScheme) private var colorScheme

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ host: UIViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard let export else {
            coordinator.presentedURL = nil
            // Se canceló con el selector abierto: su archivo ya no existe. Si lo cerró el usuario, no hace nada.
            coordinator.picker?.presentingViewController?.dismiss(animated: true)
            coordinator.picker = nil
            return
        }
        guard coordinator.presentedURL != export.url else { return }
        coordinator.presentedURL = export.url
        let picker = UIDocumentPickerViewController(forExporting: [export.url], asCopy: true)
        picker.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light
        picker.delegate = coordinator
        // No se puede presentar mientras SwiftUI actualiza la jerarquía: se espera a la siguiente vuelta.
        Task { @MainActor in
            // Se pudo cancelar mientras tanto.
            guard coordinator.presentedURL == export.url else { return }
            // UIKit no avisa si no puede presentar (la pantalla ya no está, o hay otra encima): sin esto se
            // quedaría esperando un selector que no existe. Se mira antes, porque justo después de
            // presentarlo el selector aún no consta como presentado.
            guard host.viewIfLoaded?.window != nil, host.presentedViewController == nil else {
                coordinator.parent.onFailed()
                return
            }
            coordinator.picker = picker
            host.present(picker, animated: true)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    @MainActor
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        var parent: ExportFilePicker
        /// El archivo del selector ya presentado: una actualización de la vista no lo presenta otra vez.
        var presentedURL: URL?
        weak var picker: UIDocumentPickerViewController?

        init(parent: ExportFilePicker) {
            self.parent = parent
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if urls.isEmpty {
                parent.onFailed()
            } else {
                parent.onSaved()
            }
        }

        /// También al deslizar para cerrarlo (RF-30).
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.onCancelled()
        }
    }
}
