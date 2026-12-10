import Foundation

/// Mensajes de error de las imágenes del editor (spec 010, RF-11, RF-53, RF-55). La vista los
/// traduce: el usuario nunca ve un mensaje técnico.
enum NoteImageMessage: Equatable, Sendable {
    /// La imagen no se pudo leer (RF-53).
    case unreadable
    /// No hay espacio para guardarla (RF-55).
    case notEnoughSpace
    /// La app no tiene acceso a la cámara (RF-11, RF-12).
    case cameraDenied

    var title: String {
        switch self {
        case .unreadable: String(localized: "No se pudo añadir la imagen.", bundle: .module)
        case .notEnoughSpace: String(localized: "No hay espacio suficiente para guardar la imagen.", bundle: .module)
        case .cameraDenied:
            String(localized: "Notas no tiene acceso a la cámara. Puedes permitirlo en Ajustes.", bundle: .module)
        }
    }
}

/// De dónde sale la imagen (spec 010, RF-1).
enum NoteImageSource: Equatable, Sendable {
    case library
    case camera
}

/// Qué tipos del portapapeles se toman como imagen, en orden de preferencia (plan 010, D-18):
/// los bytes originales, sin pasar por `UIImage`.
enum NotePasteboardImage {
    static let preferredTypes = ["public.heic", "public.png", "public.jpeg", "com.compuserve.gif", "public.tiff"]

    /// El primer tipo de imagen disponible, o `nil` si no hay ninguno.
    static func preferredType(among types: [String]) -> String? {
        preferredTypes.first { types.contains($0) }
    }
}
