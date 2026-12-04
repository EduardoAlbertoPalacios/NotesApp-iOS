import Domain
import Testing
import UIKit

@testable import Presentation

/// Traducción entre `NoteText` y el texto con atributos del `UITextView` del editor
/// (spec 006, RF-15, RF-18, RF-23; plan D-6, D-11).
struct NoteTextUIKitTests {
    private let mixed = NoteText.styled(
        ("Lanzamiento: ", .bold),
        ("viernes 12", [.bold, .underline]),
        ("\nRevisar textos", .strikethrough),
        ("\nPreparar 😀 prototipo", []),
        (" todo", [.bold, .underline, .strikethrough])
    )

    @Test("given text with the three formats when converting to UIKit and back then it is unchanged")
    func roundTripKeepsFormats() {
        let attributed = mixed.attributedString(color: .black)

        #expect(NoteText(attributedString: attributed) == mixed)
        #expect(attributed.string == mixed.plainText)
    }

    @Test("given plain and empty texts when converting to UIKit and back then they are unchanged", arguments: [
        NoteText("Un café y una libreta."),
        NoteText(),
    ])
    func roundTripPlainText(text: NoteText) {
        #expect(NoteText(attributedString: text.attributedString(color: .label)) == text)
    }

    @Test("given formatted text when converting to UIKit then underline and strikethrough use the text color")
    func attributesUseTextColor() throws {
        let attributed = NoteText.styled(("ab", [.underline, .strikethrough])).attributedString(color: .red)

        let attributes = attributed.attributes(at: 0, effectiveRange: nil)

        #expect(attributes[.foregroundColor] as? UIColor == .red)
        #expect(attributes[.underlineColor] == nil)
        #expect(attributes[.strikethroughColor] == nil)
        #expect(attributes[.underlineStyle] as? Int == NSUnderlineStyle.single.rawValue)
        #expect(attributes[.strikethroughStyle] as? Int == NSUnderlineStyle.single.rawValue)
    }

    @Test("given text with italic, color, background and size from outside when reading it then those attributes create no format")
    func foreignAttributesIgnored() throws {
        let body = UIFont.preferredFont(forTextStyle: .body)
        let italicDescriptor = try #require(body.fontDescriptor.withSymbolicTraits(.traitItalic))
        let attributed = NSMutableAttributedString()
        attributed.append(NSAttributedString(string: "cursiva ", attributes: [.font: UIFont(descriptor: italicDescriptor, size: 0)]))
        attributed.append(NSAttributedString(string: "roja ", attributes: [.foregroundColor: UIColor.red]))
        attributed.append(NSAttributedString(string: "fondo ", attributes: [.backgroundColor: UIColor.yellow]))
        attributed.append(NSAttributedString(string: "grande", attributes: [.font: UIFont.systemFont(ofSize: 40)]))

        let text = NoteText(attributedString: attributed)

        #expect(text == NoteText("cursiva roja fondo grande"))
        #expect(text.isPlain)
    }

    @Test("given bold underlined text with a foreign color and background when reading it then only bold and underline remain")
    func foreignAttributesDoNotRemoveFormats() {
        var attributes = FormattedTextAttributes.attributes(for: [.bold, .underline], color: .black)
        attributes[.backgroundColor] = UIColor.yellow
        attributes[.foregroundColor] = UIColor.blue
        let attributed = NSAttributedString(string: "viernes", attributes: attributes)

        #expect(NoteText(attributedString: attributed) == .styled(("viernes", [.bold, .underline])))
    }

    @Test("given underline and strikethrough styles other than single when reading them then they still count as formats")
    func nonSingleLineStylesCount() {
        let attributed = NSAttributedString(string: "doble", attributes: [
            .underlineStyle: NSUnderlineStyle.double.rawValue,
            .strikethroughStyle: NSUnderlineStyle.thick.rawValue,
        ])

        #expect(NoteText(attributedString: attributed) == .styled(("doble", [.underline, .strikethrough])))
    }

    @Test("given underline and strikethrough styles set to zero when reading them then they create no format")
    func zeroLineStylesIgnored() {
        let attributed = NSAttributedString(string: "nada", attributes: [.underlineStyle: 0, .strikethroughStyle: 0])

        #expect(NoteText(attributedString: attributed) == NoteText("nada"))
    }

    @Test("given adjacent UIKit runs that differ only in foreign attributes when reading them then they merge into one run")
    func foreignAttributeBoundariesMerge() {
        let attributed = NSMutableAttributedString(
            string: "Hola mundo",
            attributes: FormattedTextAttributes.attributes(for: .bold, color: .black)
        )
        attributed.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 0, length: 4))

        let text = NoteText(attributedString: attributed)

        #expect(text.runs == [NoteTextRun("Hola mundo", styles: .bold)])
    }
}
