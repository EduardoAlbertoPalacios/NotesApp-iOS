import Domain
import SwiftUI

/// Hoja "Vista de notas" (spec 012, RF-8 a RF-13). Su aspecto está en `SettingsOptionSheet`.
struct NotesViewSheet: View {
    let selected: NotesViewMode
    let onSelect: (NotesViewMode) -> Void

    var body: some View {
        SettingsOptionSheet(
            title: SettingsStrings.notesViewTitle,
            options: NotesViewMode.allCases,
            selected: selected,
            name: { $0.localizedName },
            identifier: SettingsAccessibilityID.notesViewSheet,
            optionIdentifier: { SettingsAccessibilityID.notesViewOption($0) },
            onSelect: onSelect
        )
    }
}

#Preview("Cuadrícula elegida") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NotesViewSheet(selected: .grid, onSelect: { _ in })
    }
}

#Preview("Lista elegida · oscuro") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NotesViewSheet(selected: .list, onSelect: { _ in })
    }
    .preferredColorScheme(.dark)
}

#Preview("Texto grande") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NotesViewSheet(selected: .grid, onSelect: { _ in })
    }
    .dynamicTypeSize(.accessibility2)
}
