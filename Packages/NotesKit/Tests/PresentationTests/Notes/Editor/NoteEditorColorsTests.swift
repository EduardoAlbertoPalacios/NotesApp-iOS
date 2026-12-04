import Domain
import SwiftUI
import Testing

@testable import Presentation

struct NoteEditorColorsTests {
    @Test("given plain color when building editor colors then uses the usual palette without forced scheme")
    func plainUsesUsualColors() {
        let colors = NoteEditorColors(for: .plain)

        #expect(colors.background == Palette.background)
        #expect(colors.surface == Palette.surface)
        #expect(colors.accent == Palette.accent)
        #expect(colors.usesLightScheme == false)
    }

    @Test(
        "given a note color when building editor colors then background is its fill with light scheme",
        arguments: [NoteColor.aqua, .pink, .yellow, .lavender, .mint, .peach, .sand]
    )
    func colorUsesFillAndLightScheme(color: NoteColor) {
        let colors = NoteEditorColors(for: color)

        #expect(colors.background == color.fill)
        #expect(colors.accent == Palette.onCard)
        #expect(colors.onAccent == color.fill)
        #expect(colors.usesLightScheme == true)
    }

    // MARK: - Casillas de tareas (spec 007)

    @Test("given plain color when building editor colors then the pending checkbox uses the secondary text color")
    func plainPendingCheckbox() {
        #expect(NoteEditorColors(for: .plain).checkboxPending == Palette.textSecondary)
    }

    @Test(
        "given a note color when building editor colors then both checkboxes use the card text color",
        arguments: [NoteColor.aqua, .pink, .yellow, .lavender, .mint, .peach, .sand]
    )
    func coloredCheckboxes(color: NoteColor) {
        let colors = NoteEditorColors(for: color)

        #expect(colors.checkboxPending == Palette.onCard)
        #expect(colors.checkboxDone == Palette.onCard)
    }
}
