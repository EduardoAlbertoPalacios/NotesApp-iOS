import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Prepara una imagen para el PDF: reducida y en JPEG (spec 015, plan D-13). Un PDF guarda un JPEG tal
/// cual; cualquier otra imagen la guarda sin comprimir y ocuparía varios MB.
enum NotePDFImage {
    /// Resolución máxima, suficiente para imprimir.
    static let pixelsPerInch: CGFloat = 200
    private static let quality = 0.8

    /// `true` si los bytes son una imagen que se puede dibujar.
    static func isReadable(_ data: Data) -> Bool {
        thumbnail(of: data, maxPixelSize: 16) != nil
    }

    static func printable(_ data: Data, size: CGSize) -> CGImage? {
        let maxPixelSize = max(1, Int((max(size.width, size.height) / 72 * pixelsPerInch).rounded(.up)))
        guard let image = thumbnail(of: data, maxPixelSize: maxPixelSize).flatMap(opaque) else { return nil }
        let output = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                output as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(
            destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination), let provider = CGDataProvider(data: output as CFData) else {
            return nil
        }
        return CGImage(
            jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    /// Reducida y con su orientación aplicada. No amplía una imagen más pequeña.
    private static func thumbnail(of data: Data, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// JPEG no admite transparencia: se dibuja sobre blanco, como la página (RF-57).
    private static func opaque(_ image: CGImage) -> CGImage? {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return image
        default: break
        }
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(bounds)
        context.draw(image, in: bounds)
        return context.makeImage()
    }
}
