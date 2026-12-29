import Domain
import SwiftUI
import Testing
import UIKit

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

    @Test(
        "given each note color and theme when drawing the category tag then its contrast is at least 4.5 to 1 (spec 012)",
        arguments: NoteColor.allCases, [UIUserInterfaceStyle.light, .dark])
    func categoryTagContrast(color: NoteColor, style: UIUserInterfaceStyle) throws {
        let text = try luminance(of: color.onFill, style: style)
        let fill = try luminance(of: color.fill, style: style)

        let ratio = (max(text, fill) + 0.05) / (min(text, fill) + 0.05)

        #expect(ratio >= 4.5)
    }

    /// "Guardar" habilitado y "Cambios sin guardar". Con color, el editor usa el esquema claro en ambos temas.
    @Test(
        "given each note color and theme when drawing the manual save texts then their contrast is at least 4.5 to 1 (spec 016)",
        arguments: NoteColor.allCases, [UIUserInterfaceStyle.light, .dark])
    func manualSaveTextContrast(color: NoteColor, theme: UIUserInterfaceStyle) throws {
        let colors = NoteEditorColors(for: color)
        let style = colors.usesLightScheme ? .light : theme
        let text = try luminance(of: Palette.textPrimary, style: style)
        let background = try luminance(of: colors.background, style: style)

        let ratio = (max(text, background) + 0.05) / (min(text, background) + 0.05)

        #expect(ratio >= 4.5, "\(color): \(ratio)")
    }

    @Test("given no color when resolving its fill in each theme then light and dark differ")
    func plainFillDependsOnTheme() throws {
        let light = try luminance(of: NoteColor.plain.fill, style: .light)
        let dark = try luminance(of: NoteColor.plain.fill, style: .dark)

        #expect(light > dark)
    }

    /// Luminancia relativa (WCAG 2) del color en el tema indicado. Exige un color opaco.
    private func luminance(of color: Color, style: UIUserInterfaceStyle) throws -> Double {
        let resolved = UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        try #require(resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        try #require(alpha == 1)
        func linear(_ component: CGFloat) -> Double {
            let value = Double(component)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}
