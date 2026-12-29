import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Imágenes generadas en la prueba con CoreGraphics e ImageIO (spec 010, T-11): no hay archivos
/// de imagen en el repo. Devuelven `nil` si el sistema no sabe codificar ese formato.
enum TestImages {
    /// Un fotograma de un solo color.
    static func frame(width: Int, height: Int, red: CGFloat = 1, green: CGFloat = 0) -> CGImage? {
        guard
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else {
            return nil
        }
        context.setFillColor(red: red, green: green, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    static func png(width: Int, height: Int) -> Data? {
        frame(width: width, height: height).flatMap { encode([$0], as: .png) }
    }

    /// Mitad superior roja y mitad inferior azul, para saber si se dibuja del derecho (spec 015).
    static func twoTonePNG(width: Int, height: Int) -> Data? {
        twoTone(width: width, height: height, bottom: CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
            .flatMap { encode([$0], as: .png) }
    }

    /// Como `twoTonePNG`, en JPEG y con la orientación EXIF indicada.
    static func twoToneJPEG(width: Int, height: Int, orientation: Int) -> Data? {
        twoTone(width: width, height: height, bottom: CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)).flatMap {
            encode([$0], as: .jpeg, properties: [kCGImagePropertyOrientation: orientation])
        }
    }

    /// Mitad superior roja y mitad inferior transparente.
    static func halfTransparentPNG(width: Int, height: Int) -> Data? {
        twoTone(width: width, height: height, bottom: nil).flatMap { encode([$0], as: .png) }
    }

    private static func twoTone(width: Int, height: Int, bottom: CGColor?) -> CGImage? {
        guard
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // CoreGraphics mide desde abajo.
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: height / 2, width: width, height: height - height / 2))
        if let bottom {
            context.setFillColor(bottom)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
        }
        return context.makeImage()
    }

    /// JPEG con la orientación EXIF indicada (1 = sin girar; 6 = girada 90°).
    static func jpeg(width: Int, height: Int, orientation: Int = 1) -> Data? {
        frame(width: width, height: height).flatMap {
            encode([$0], as: .jpeg, properties: [kCGImagePropertyOrientation: orientation])
        }
    }

    static func heic(width: Int, height: Int) -> Data? {
        frame(width: width, height: height).flatMap { encode([$0], as: .heic) }
    }

    /// GIF con `frames` fotogramas de colores distintos.
    static func gif(width: Int, height: Int, frames: Int) -> Data? {
        let images = (0..<frames).compactMap { index in
            frame(
                width: width, height: height, red: index.isMultiple(of: 2) ? 1 : 0,
                green: index.isMultiple(of: 2) ? 0 : 1)
        }
        guard images.count == frames else { return nil }
        let delay: [CFString: Any] = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.1]]
        return encode(images, as: .gif, properties: delay)
    }

    /// El simulador puede no tener codificador HEIC.
    static let canEncodeHEIC = heic(width: 64, height: 48) != nil

    /// Número de fotogramas y tipo de unos bytes de imagen.
    static func inspect(_ data: Data) -> (frameCount: Int, type: UTType?)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let type = CGImageSourceGetType(source).flatMap { UTType($0 as String) }
        return (CGImageSourceGetCount(source), type)
    }

    private static func encode(_ images: [CGImage], as type: UTType, properties: [CFString: Any]? = nil) -> Data? {
        let output = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                output as CFMutableData, type.identifier as CFString, images.count, nil)
        else {
            return nil
        }
        for image in images {
            CGImageDestinationAddImage(destination, image, properties as CFDictionary?)
        }
        guard CGImageDestinationFinalize(destination), output.length > 0 else { return nil }
        return output as Data
    }
}
