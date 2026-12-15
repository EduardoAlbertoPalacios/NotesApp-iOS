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

extension Data {
    /// Bytes que el `FakeNoteImageRepository` acepta como imagen: no se decodifican.
    static let imageFixture = Data([0x89, 0x50, 0x4E, 0x47])
}
