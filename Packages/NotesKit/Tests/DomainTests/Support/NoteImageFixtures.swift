import Domain
import Foundation

extension NoteImage {
    static func fixture(id: NoteImageID = NoteImageID(), pixelWidth: Int = 1_200, pixelHeight: Int = 800) -> NoteImage {
        NoteImage(id: id, pixelWidth: pixelWidth, pixelHeight: pixelHeight)
    }
}

extension NoteText {
    /// El texto de una línea de imagen: solo U+FFFC.
    static let imageMarker = NoteText("\u{FFFC}")
}
