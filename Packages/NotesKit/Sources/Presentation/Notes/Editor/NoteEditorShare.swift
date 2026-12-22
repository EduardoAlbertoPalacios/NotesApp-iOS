import Foundation
import ImageIO
import SwiftUI
import UIKit

/// Lo que se entrega al menú de compartir (spec 013, plan D-6): sale de lo que se ve en el editor
/// en el momento del toque, no de la nota guardada (RF-6).
struct NoteSharePayload: Equatable, Sendable {
    /// Título y contenido en texto plano (RF-11 a RF-17); `nil` si la nota solo tiene imágenes.
    var text: String?
    /// Asunto para las apps que lo admiten (RF-19).
    var subject: String?
    /// Imágenes que se pudieron leer, en el orden de la nota (RF-20, RF-21).
    var images: [NoteShareImage]
    /// Alguna imagen no se pudo leer: al cerrar el menú se avisa (RF-24, RF-25, plan D-10).
    var hasMissingImages: Bool
}

/// Bytes originales de una imagen y su tipo (plan D-9).
struct NoteShareImage: Equatable, Sendable {
    var data: Data
    /// Identificador del tipo (`public.jpeg`, `public.png`, …).
    var typeIdentifier: String
}

/// Avisos de compartir (spec 013, RF-25, RF-27). La vista los traduce: el usuario nunca ve un
/// mensaje técnico.
enum NoteShareMessage: Equatable, Sendable {
    /// Alguna imagen no se pudo compartir (RF-25).
    case someImagesFailed
    /// No quedó nada que compartir: ninguna imagen se pudo leer y no hay texto (RF-27).
    case nothingToShare

    var title: String {
        switch self {
        case .someImagesFailed: String(localized: "Algunas imágenes no se pudieron compartir", bundle: .module)
        case .nothingToShare: String(localized: "No se pudo compartir la nota", bundle: .module)
        }
    }
}

/// Tipo de una imagen a partir de sus bytes (plan D-9).
enum NoteShareImageType {
    /// El identificador del tipo, o `nil` si los bytes no son una imagen que se pueda leer.
    nonisolated static func identifier(of data: Data) -> String? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let type = CGImageSourceGetType(source)
        else { return nil }
        return type as String
    }
}

/// Presenta el menú de compartir del sistema cuando hay `payload` (spec 013, plan D-8). Va detrás
/// del botón Compartir: en iPad el menú lo señala (RF-5). Al cerrarse, se elija una app o no,
/// avisa con `onDismiss` (RF-10).
struct NoteShareSheet: UIViewControllerRepresentable {
    let payload: NoteSharePayload?
    let onDismiss: () -> Void

    /// Tema de la app: se aplica al menú, como a la fototeca y la cámara (spec 011, RF-19).
    @Environment(\.colorScheme) private var colorScheme

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ host: UIViewController, context: Context) {
        context.coordinator.onDismiss = onDismiss
        guard let payload, host.presentedViewController == nil, !context.coordinator.isPresenting else { return }
        context.coordinator.isPresenting = true
        let controller = UIActivityViewController(activityItems: Self.items(for: payload), applicationActivities: nil)
        controller.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light
        controller.popoverPresentationController?.sourceView = host.view
        controller.popoverPresentationController?.sourceRect = host.view.bounds
        let coordinator = context.coordinator
        controller.completionWithItemsHandler = { _, _, _, _ in
            coordinator.isPresenting = false
            coordinator.onDismiss()
        }
        // No se puede presentar mientras SwiftUI actualiza la jerarquía: se espera a la siguiente vuelta.
        Task { @MainActor in
            host.present(controller, animated: true)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onDismiss: onDismiss)
    }

    /// El texto (con su asunto) y una entrada por imagen, con sus bytes y su tipo (plan D-9).
    static func items(for payload: NoteSharePayload) -> [Any] {
        var items: [Any] = []
        if let text = payload.text {
            items.append(NoteShareTextItem(text: text, subject: payload.subject ?? ""))
        }
        for image in payload.images {
            items.append(NSItemProvider(item: image.data as NSData, typeIdentifier: image.typeIdentifier))
        }
        return items
    }

    @MainActor
    final class Coordinator {
        var onDismiss: () -> Void
        /// Evita presentar dos veces mientras el menú aparece.
        var isPresenting = false

        init(onDismiss: @escaping () -> Void) {
            self.onDismiss = onDismiss
        }
    }
}

/// Texto compartido con su asunto (RF-19): Mail lo usa como asunto del correo.
final class NoteShareTextItem: NSObject, UIActivityItemSource {
    private let text: String
    private let subject: String

    init(text: String, subject: String) {
        self.text = text
        self.subject = subject
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        text
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        itemForActivityType activityType: UIActivity.ActivityType?
    ) -> Any? {
        text
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        subjectForActivityType activityType: UIActivity.ActivityType?
    ) -> String {
        subject
    }
}
