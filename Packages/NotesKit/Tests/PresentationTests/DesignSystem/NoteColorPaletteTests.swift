import Domain
import SwiftUI
import Testing

@testable import Presentation

/// Contraste del texto sobre cada color (spec 005, RF-21, D-16).
struct NoteColorPaletteTests {
    @Test("given no color when reading text colors then uses the mode dependent text colors")
    func plainUsesModeDependentText() {
        #expect(NoteColor.plain.onFill == Palette.textPrimary)
        #expect(NoteColor.plain.onFillSecondary == Palette.textSecondary)
    }

    @Test(
        "given a colored note when reading text colors then uses the card text colors",
        arguments: NoteColor.allCases.filter { $0 != .plain })
    func coloredUsesCardText(color: NoteColor) {
        #expect(color.onFill == Palette.onCard)
        #expect(color.onFillSecondary == Palette.onCardSecondary)
    }

    @Test("given the palette when reading fills then every color has its own fill")
    func fillsAreDistinct() {
        let fills = NoteColor.allCases.map(\.fill)

        #expect(fills.count == 8)
        for (index, fill) in fills.enumerated() {
            #expect(fills[(index + 1)...].contains(fill) == false)
        }
    }
}
