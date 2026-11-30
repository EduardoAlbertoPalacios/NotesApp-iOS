import Domain
import SwiftUI

/// Colores del diseño (Figma "Inicio · Mis notas", claro y oscuro), definidos en `Colors.xcassets`.
enum Palette {
    static let background = Color("Background", bundle: .module)
    static let surface = Color("Surface", bundle: .module)
    static let textPrimary = Color("TextPrimary", bundle: .module)
    static let textSecondary = Color("TextSecondary", bundle: .module)
    /// Texto sobre una tarjeta de color; igual en claro y oscuro.
    static let onCard = Color("OnCard", bundle: .module)
    static let onCardSecondary = Color("OnCardSecondary", bundle: .module)
    static let accent = Color("NoteAqua", bundle: .module)

    // Hoja de color (spec 005, `figma-colors.md`).
    static let sheetBackground = Color("SheetBackground", bundle: .module)
    static let sheetTitle = Color("SheetTitle", bundle: .module)
    /// Borde de una muestra sin elegir (y de "Sin color").
    static let swatchBorder = Color("SwatchBorder", bundle: .module)
    static let swatchSelectedBorder = Color("SwatchSelectedBorder", bundle: .module)
    static let swatchSelectedLabel = Color("SwatchSelectedLabel", bundle: .module)
}

extension NoteColor {
    var fill: Color {
        switch self {
        case .plain: Color("NotePlain", bundle: .module)
        case .aqua: Color("NoteAqua", bundle: .module)
        case .pink: Color("NotePink", bundle: .module)
        case .yellow: Color("NoteYellow", bundle: .module)
        case .lavender: Color("NoteLavender", bundle: .module)
        case .mint: Color("NoteMint", bundle: .module)
        case .peach: Color("NotePeach", bundle: .module)
        case .sand: Color("NoteSand", bundle: .module)
        }
    }

    /// Texto principal sobre `fill` (D-16): `plain` cambia con el modo, el resto es claro en ambos.
    var onFill: Color {
        self == .plain ? Palette.textPrimary : Palette.onCard
    }

    /// Texto secundario sobre `fill` (D-16).
    var onFillSecondary: Color {
        self == .plain ? Palette.textSecondary : Palette.onCardSecondary
    }
}
