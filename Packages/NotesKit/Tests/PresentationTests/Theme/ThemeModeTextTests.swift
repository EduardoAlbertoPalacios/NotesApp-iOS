import Domain
import SwiftUI
import Testing

@testable import Presentation

/// Nombre visible y esquema de color de cada tema (spec 011, RF-2, RF-4, RF-14, RF-15).
struct ThemeModeTextTests {
    @Test(
        "given each theme when reading its name then shows the visible name",
        arguments: [
            (ThemeMode.light, "Claro"),
            (.dark, "Oscuro"),
        ])
    func localizedName(mode: ThemeMode, expected: String) {
        #expect(mode.localizedName == expected)
    }

    @Test(
        "given each theme when reading its color scheme then matches the theme",
        arguments: [
            (ThemeMode.light, ColorScheme.light),
            (.dark, .dark),
        ])
    func colorScheme(mode: ThemeMode, expected: ColorScheme) {
        #expect(mode.colorScheme == expected)
    }
}
