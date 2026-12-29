import CoreGraphics
import Foundation
import Testing

@testable import Data

/// Imágenes preparadas para el PDF (spec 015, plan D-13).
struct NotePDFImageTests {
    @Test("given image bytes when checking then they are readable")
    func readable() throws {
        #expect(NotePDFImage.isReadable(try #require(TestImages.png(width: 30, height: 20))))
        #expect(NotePDFImage.isReadable(try #require(TestImages.jpeg(width: 30, height: 20))))
    }

    @Test(
        "given bytes that are not an image when preparing then there is no image",
        arguments: [Data(), Data("no soy una imagen".utf8), Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])]
    )
    func unreadable(data: Data) {
        #expect(!NotePDFImage.isReadable(data))
        #expect(NotePDFImage.printable(data, size: CGSize(width: 10, height: 10)) == nil)
    }

    @Test("given an image with more pixels than needed when preparing then is reduced to 200 per inch")
    func reduces() throws {
        let data = try #require(TestImages.png(width: 800, height: 400))

        let image = try #require(NotePDFImage.printable(data, size: CGSize(width: 72, height: 36)))

        #expect(image.width == 200)
        #expect(image.height == 100)
    }

    @Test("given an image with fewer pixels than needed when preparing then is not enlarged")
    func doesNotEnlarge() throws {
        let data = try #require(TestImages.png(width: 20, height: 10))

        let image = try #require(NotePDFImage.printable(data, size: CGSize(width: 72, height: 36)))

        #expect(image.width == 20)
        #expect(image.height == 10)
    }
}
