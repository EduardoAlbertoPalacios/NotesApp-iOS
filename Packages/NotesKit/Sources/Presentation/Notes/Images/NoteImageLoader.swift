import Domain
import ImageIO
import SwiftUI
import UIKit

/// Carga las imágenes de las notas reducidas al tamaño en que se muestran (plan 010, D-13).
/// La comparten el editor y las tarjetas de "Mis notas"; la crea `AppContainer`.
///
/// Decodificar una foto de 12 MP a tamaño completo en el hilo principal bloquearía la interfaz:
/// se reduce fuera de él con ImageIO y el resultado queda en caché por imagen y ancho.
@MainActor
public final class NoteImageLoader {
    private let loadData: LoadNoteImageDataUseCase
    private let cache = NSCache<NSString, UIImage>()

    public init(loadData: LoadNoteImageDataUseCase) {
        self.loadData = loadData
    }

    /// La imagen con su lado mayor reducido a lo que ocupa `pointWidth` en pantalla, o `nil` si
    /// no se puede cargar (RF-56): la vista muestra entonces "Imagen no disponible".
    func image(for image: NoteImage, pointWidth: CGFloat, scale: CGFloat) async -> UIImage? {
        let pixelWidth = max(1, Int((pointWidth * scale).rounded(.up)))
        let key = "\(image.id.rawValue.uuidString)-\(pixelWidth)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let data: Data
        do {
            data = try await loadData(image.id)
        } catch {
            // `error` es `NoteImageError` (typed throws): cualquier caso se muestra igual (RF-56).
            return nil
        }
        let aspect = Double(image.pixelHeight) / Double(max(image.pixelWidth, 1))
        let maxPixelSize = max(pixelWidth, Int((Double(pixelWidth) * aspect).rounded(.up)))
        guard let cgImage = await Self.thumbnail(of: data, maxPixelSize: maxPixelSize) else { return nil }
        let result = UIImage(cgImage: cgImage, scale: scale, orientation: .up)
        cache.setObject(result, forKey: key)
        return result
    }

    /// Reduce la imagen fuera del hilo principal. Aplica la orientación EXIF.
    @concurrent
    nonisolated static func thumbnail(of data: Data, maxPixelSize: Int) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

extension EnvironmentValues {
    /// `nil` en previews y pruebas: las imágenes se ven como "Imagen no disponible".
    @Entry public var noteImageLoader: NoteImageLoader?
}

/// Acceso a la cámara (spec 010, RF-11). Inyectable para probar el ViewModel sin cámara.
protocol CameraAccess: Sendable {
    /// `true` si la app puede usar la cámara; pide permiso la primera vez.
    func requestAccess() async -> Bool
}
