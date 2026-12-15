import Domain
import SwiftUI

extension ThemeMode {
    /// Nombre visible en la fila y en la hoja "Tema" (spec 011, RF-2, RF-4).
    var localizedName: String {
        switch self {
        case .light: String(localized: "Claro", bundle: .module)
        case .dark: String(localized: "Oscuro", bundle: .module)
        }
    }

    /// Esquema que se aplica a la ventana (spec 011, RF-14, RF-15).
    var colorScheme: ColorScheme {
        switch self {
        case .light: .light
        case .dark: .dark
        }
    }
}
