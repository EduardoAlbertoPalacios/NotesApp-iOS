import Domain
import Testing
import UIKit

@testable import Presentation

/// Nombre visible e icono de cada vista (spec 012, RF-1, RF-7, RF-9).
struct NotesViewModeTextTests {
    @Test(
        "given each notes view when reading its name then shows the visible name",
        arguments: [(NotesViewMode.grid, "Cuadrícula"), (.list, "Lista")])
    func localizedName(mode: NotesViewMode, expected: String) {
        #expect(mode.localizedName == expected)
    }

    @Test("given each notes view when reading its icon then it is an existing and distinct symbol")
    func iconsExistAndAreDistinct() {
        let names = NotesViewMode.allCases.map(\.iconName)

        #expect(names.allSatisfy { UIImage(systemName: $0) != nil })
        #expect(Set(names).count == names.count)
    }
}
