import SwiftUI

/// Esquema de la barra de estado que pide la pantalla visible; `nil` si le vale el del tema.
///
/// `.toolbarColorScheme(_:for: .statusBar)` no tiene efecto dentro de un destino de
/// `NavigationStack`, solo en la raíz: la pantalla lo pide aquí y lo aplica `AppThemeRoot`.
struct StatusBarColorSchemeKey: PreferenceKey {
    static let defaultValue: ColorScheme? = nil

    static func reduce(value: inout ColorScheme?, nextValue: () -> ColorScheme?) {
        value = nextValue() ?? value
    }
}

extension View {
    /// Pide el esquema de la barra de estado mientras esta pantalla esté visible.
    func statusBarColorScheme(_ colorScheme: ColorScheme?) -> some View {
        preference(key: StatusBarColorSchemeKey.self, value: colorScheme)
    }
}
