import Domain
import SwiftUI

/// Hoja "Tema" (spec 011, plan D-10, D-13). Su aspecto está en `SettingsOptionSheet`.
struct ThemeSheet: View {
    let selected: ThemeMode
    let onSelect: (ThemeMode) -> Void

    var body: some View {
        SettingsOptionSheet(
            title: SettingsStrings.themeTitle,
            options: ThemeMode.allCases,
            selected: selected,
            name: { $0.localizedName },
            identifier: SettingsAccessibilityID.themeSheet,
            optionIdentifier: { SettingsAccessibilityID.themeOption($0) },
            onSelect: onSelect
        )
    }
}

#Preview("Claro elegido") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ThemeSheet(selected: .light, onSelect: { _ in })
    }
}

#Preview("Oscuro elegido · oscuro") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ThemeSheet(selected: .dark, onSelect: { _ in })
    }
    .preferredColorScheme(.dark)
}

#Preview("Texto grande") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ThemeSheet(selected: .light, onSelect: { _ in })
    }
    .dynamicTypeSize(.accessibility2)
}
