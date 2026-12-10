import Testing

@testable import Presentation

/// Tipo del portapapeles que se toma como imagen al pegar (spec 010, RF-13 a RF-15; plan D-18).
struct NotePasteboardImageTests {
    @Test("given every image type when choosing then prefers HEIC")
    func prefersHEIC() {
        let types = ["public.tiff", "com.compuserve.gif", "public.jpeg", "public.png", "public.heic"]

        #expect(NotePasteboardImage.preferredType(among: types) == "public.heic")
    }

    @Test(
        "given some image types when choosing then follows the order HEIC, PNG, JPEG, GIF, TIFF",
        arguments: [
            (["public.jpeg", "public.png"], "public.png"),
            (["com.compuserve.gif", "public.jpeg"], "public.jpeg"),
            (["public.tiff", "com.compuserve.gif"], "com.compuserve.gif"),
            (["public.tiff"], "public.tiff"),
        ]
    )
    func followsPreferenceOrder(types: [String], expected: String) {
        #expect(NotePasteboardImage.preferredType(among: types) == expected)
    }

    @Test("given image and text types when choosing then returns the image type")
    func ignoresTextTypes() {
        let types = ["public.utf8-plain-text", "public.png", "public.html"]

        #expect(NotePasteboardImage.preferredType(among: types) == "public.png")
    }

    @Test(
        "given no supported image type when choosing then returns nil",
        arguments: [[], ["public.utf8-plain-text"], ["public.url", "public.html"], ["org.webmproject.webp"]]
    )
    func noImageTypeReturnsNil(types: [String]) {
        #expect(NotePasteboardImage.preferredType(among: types) == nil)
    }
}
