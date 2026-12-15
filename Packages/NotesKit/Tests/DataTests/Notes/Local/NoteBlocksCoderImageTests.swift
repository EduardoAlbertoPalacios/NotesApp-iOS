import Common
import Domain
import Foundation
import Testing

@testable import Data

/// Bloque de imagen dentro de `blocksData` (spec 010, plan D-10, RF-45).
struct NoteBlocksCoderImageTests {
    private let image = NoteImage(
        id: NoteImageID(UUID(uuidString: "6B1E3C2A-0F4D-4C8B-9A7E-2D5F1B3C4A6E") ?? UUID()),
        pixelWidth: 4_032,
        pixelHeight: 3_024
    )

    private func roundTrip(_ blocks: [NoteBlock]) throws -> [NoteBlock] {
        try NoteBlocksCoder.decode(NoteBlocksCoder.encode(blocks))
    }

    private func decode(_ json: String) throws(AppError) -> [NoteBlock] {
        try NoteBlocksCoder.decode(Data(json.utf8))
    }

    // MARK: - Ida y vuelta

    @Test("given image blocks between text and tasks when encoded and decoded then keeps each image in its place")
    func roundTripWithImages() throws {
        let blocks: [NoteBlock] = [
            .text(NoteText(runs: [NoteTextRun("Recibo", styles: .bold), NoteTextRun(" del súper")])),
            .image(image),
            .task(NoteTask(text: "Pagar", isDone: true)),
            .image(NoteImage(pixelWidth: 32, pixelHeight: 32)),
            .image(NoteImage(pixelWidth: 1, pixelHeight: 9_000)),
            .text("Fin"),
        ]

        #expect(try roundTrip(blocks) == blocks)
    }

    @Test("given an image block when encoded then writes kind image with imageID, width and height")
    func encodesImageKeys() throws {
        let data = try NoteBlocksCoder.encode([.image(image)])
        let objects = try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        let object = try #require(objects.first)

        #expect(object["kind"] as? String == "image")
        #expect(object["imageID"] as? String == "6B1E3C2A-0F4D-4C8B-9A7E-2D5F1B3C4A6E")
        #expect(object["width"] as? Int == 4_032)
        #expect(object["height"] as? Int == 3_024)
        #expect(object["styles"] == nil)
    }

    @Test("given a stored image block when decoding then reads its id and size")
    func decodesStoredImageBlock() throws {
        let json = #"""
            [{"kind":"text","text":"Antes"},{"kind":"image","text":"","imageID":"6B1E3C2A-0F4D-4C8B-9A7E-2D5F1B3C4A6E","width":4032,"height":3024}]
            """#

        #expect(try decode(json) == [.text("Antes"), .image(image)])
    }

    @Test("given a lowercase image id when decoding then reads the same image")
    func decodesLowercaseID() throws {
        let json = #"""
            [{"kind":"image","text":"","imageID":"6b1e3c2a-0f4d-4c8b-9a7e-2d5f1b3c4a6e","width":4032,"height":3024}]
            """#

        #expect(try decode(json) == [.image(image)])
    }

    // MARK: - JSON antiguo

    @Test("given JSON saved before images when decoding then reads text and tasks exactly as before")
    func legacyJSONWithoutImages() throws {
        let json = #"""
            [{"kind":"text","text":"Idea","styles":[{"start":0,"length":4,"styles":["bold"]}]},{"kind":"task","text":"Leche","isDone":true},{"kind":"task","text":"Pan"}]
            """#

        let blocks = try decode(json)

        #expect(
            blocks == [
                .text(NoteText(runs: [NoteTextRun("Idea", styles: .bold)])),
                .task(NoteTask(text: "Leche", isDone: true)),
                .task(NoteTask(text: "Pan", isDone: false)),
            ])
    }

    // MARK: - Bloque incompleto o inválido ⇒ datos dañados

    @Test(
        "given an incomplete or invalid image block when decoding then throws corrupted data",
        arguments: [
            #"[{"kind":"image","text":""}]"#,
            #"[{"kind":"image","text":"","width":10,"height":10}]"#,
            #"[{"kind":"image","text":"","imageID":"6B1E3C2A-0F4D-4C8B-9A7E-2D5F1B3C4A6E","height":10}]"#,
            #"[{"kind":"image","text":"","imageID":"6B1E3C2A-0F4D-4C8B-9A7E-2D5F1B3C4A6E","width":10}]"#,
            #"[{"kind":"image","text":"","imageID":"no-es-un-uuid","width":10,"height":10}]"#,
            #"[{"kind":"image","text":"","imageID":"6B1E3C2A-0F4D-4C8B-9A7E-2D5F1B3C4A6E","width":0,"height":10}]"#,
            #"[{"kind":"image","text":"","imageID":"6B1E3C2A-0F4D-4C8B-9A7E-2D5F1B3C4A6E","width":10,"height":-1}]"#,
            #"[{"kind":"image","text":"","imageID":"6B1E3C2A-0F4D-4C8B-9A7E-2D5F1B3C4A6E","width":"10","height":10}]"#,
        ]
    )
    func invalidImageBlockThrows(json: String) {
        #expect(throws: AppError.corruptedData) {
            try decode(json)
        }
    }

    @Test("given an unknown block kind when decoding then throws corrupted data")
    func unknownKindThrows() {
        #expect(throws: AppError.corruptedData) {
            try decode(#"[{"kind":"video","text":""}]"#)
        }
    }
}
