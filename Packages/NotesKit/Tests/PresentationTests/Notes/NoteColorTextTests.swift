import Domain
import Testing

@testable import Presentation

/// Nombres visibles de la paleta (spec 005, RF-17, RF-18).
struct NoteColorTextTests {
    @Test(
        "given each note color when reading its name then shows the palette name",
        arguments: [
            (NoteColor.plain, "Sin color"),
            (.aqua, "Cielo"),
            (.pink, "Rosa"),
            (.yellow, "Vainilla"),
            (.lavender, "Lavanda"),
            (.mint, "Menta"),
            (.peach, "Melocotón"),
            (.sand, "Arena"),
        ])
    func localizedName(color: NoteColor, expected: String) {
        #expect(color.localizedName == expected)
    }

    @Test("given the palette when reading every name then the eight names are different")
    func namesAreUnique() {
        let names = NoteColor.allCases.map(\.localizedName)

        #expect(names.count == 8)
        #expect(Set(names).count == names.count)
    }
}
