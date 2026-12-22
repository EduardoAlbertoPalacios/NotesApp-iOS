import Domain
import Foundation
import Testing
import UIKit

extension NoteImage {
    static func fixture(id: NoteImageID = NoteImageID(), pixelWidth: Int = 1_200, pixelHeight: Int = 800) -> NoteImage {
        NoteImage(id: id, pixelWidth: pixelWidth, pixelHeight: pixelHeight)
    }
}

extension NoteText {
    /// El texto de una línea de imagen: solo U+FFFC.
    static let imageMarker = NoteText("\u{FFFC}")
}

extension Data {
    /// Bytes que el `FakeNoteImageRepository` acepta como imagen: no se decodifican.
    static let imageFixture = Data([0x89, 0x50, 0x4E, 0x47])
}

extension Data {
    /// Una imagen de 2 × 2 píxeles codificada de verdad como PNG.
    @MainActor
    static func pngImage() throws -> Data {
        try #require(renderedImage().pngData())
    }

    /// Una imagen de 2 × 2 píxeles codificada de verdad como JPEG.
    @MainActor
    static func jpegImage() throws -> Data {
        try #require(renderedImage().jpegData(compressionQuality: 0.9))
    }

    /// Bytes que no son ninguna imagen.
    static let notAnImage = Data("esto no es una imagen".utf8)

    @MainActor
    private static func renderedImage() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2), format: format).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
    }
}
