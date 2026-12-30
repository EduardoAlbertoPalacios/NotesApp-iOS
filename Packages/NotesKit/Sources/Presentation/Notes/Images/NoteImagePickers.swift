import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Fototeca del sistema: una sola foto y sin pedir permiso (plan 010, D-16; RF-4 a RF-7).
struct NotePhotoPicker: UIViewControllerRepresentable {
    /// Tema de la app (spec 011, RF-19): la fototeca se dibuja en otro proceso y no se fía de heredarlo.
    let interfaceStyle: UIUserInterfaceStyle
    /// Recibe la carga en curso: los bytes de una foto de iCloud pueden tardar.
    let onPick: (Task<Data, Never>) -> Void
    /// Se cierra al elegir, sin esperar a los bytes (una foto de iCloud puede tardar), o al cancelar.
    let onClose: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        picker.overrideUserInterfaceStyle = interfaceStyle
        return picker
    }

    func updateUIViewController(_ picker: PHPickerViewController, context: Context) {
        context.coordinator.parent = self
        picker.overrideUserInterfaceStyle = interfaceStyle
    }

    @MainActor
    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        var parent: NotePhotoPicker

        init(parent: NotePhotoPicker) {
            self.parent = parent
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.onClose()
            guard let provider = results.first?.itemProvider else { return }
            // Una Live Photo llega como su foto principal y un GIF con todos sus fotogramas:
            // `ImportNoteImageUseCase` se queda con el primero (RF-29, RF-30).
            // El error no se descarta: sin datos, la importación avisa al usuario (abajo).
            let load = Task { @MainActor in
                await withCheckedContinuation { (continuation: CheckedContinuation<Data, Never>) in
                    _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                        // Sin datos, se envían vacíos: la importación los rechaza como ilegibles y el
                        // usuario ve "No se pudo añadir la imagen" (RF-52, RF-53).
                        continuation.resume(returning: data ?? Data())
                    }
                }
            }
            // Se avisa ya, no al llegar los bytes: así el editor puede esperarlos (RF-62, RF-63).
            parent.onPick(load)
        }
    }
}

/// Cámara del sistema (plan 010, D-17; RF-8 a RF-10). El permiso se comprueba antes de abrirla.
struct NoteCameraPicker: UIViewControllerRepresentable {
    /// Tema de la app (spec 011, RF-19).
    let interfaceStyle: UIUserInterfaceStyle
    let onPick: (Data) -> Void
    let onCancel: () -> Void

    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.overrideUserInterfaceStyle = interfaceStyle
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {
        context.coordinator.parent = self
        picker.overrideUserInterfaceStyle = interfaceStyle
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var parent: NoteCameraPicker

        init(parent: NoteCameraPicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            // La cámara devuelve un `UIImage`, no bytes: se codifica en JPEG (plan 010, D-17).
            guard let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.9)
            else {
                parent.onPick(Data())
                return
            }
            parent.onPick(data)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onCancel()
        }
    }
}
