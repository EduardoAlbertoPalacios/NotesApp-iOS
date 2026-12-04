import Domain
import SwiftUI
import UIKit

/// Colores del editor según el color de la nota (spec 005, RF-27, RF-66, RF-67).
///
/// - Con "Sin color", los de siempre del modo claro u oscuro.
/// - Con color, el pastel de la nota de fondo en ambos modos. Como el pastel es claro, el contenido
///   se dibuja con el esquema claro (`usesLightScheme`): así el texto, los textos de ayuda y el cursor
///   salen oscuros, igual que en la tarjeta de "Mis notas". El aguamarina de acento se confundiría con
///   el fondo, así que lo elegido (categoría, tareas completadas) usa el texto de la tarjeta.
struct NoteEditorColors: Equatable {
    let background: Color
    /// Fondo de la barra inferior y de las categorías sin elegir.
    let surface: Color
    /// Fondo de lo elegido: etiqueta de categoría, categoría seleccionada y casilla completada.
    let accent: Color
    /// Texto sobre `accent`.
    let onAccent: Color
    let border: Color
    /// Borde de la casilla de una tarea pendiente (spec 007, RNF de aspecto: contraste ≥ 3:1).
    let checkboxPending: Color
    /// Relleno de la casilla de una tarea completada (spec 007, RNF de aspecto: contraste ≥ 3:1).
    let checkboxDone: Color
    /// `true` si el contenido debe dibujarse con el esquema claro aunque el dispositivo esté en oscuro.
    let usesLightScheme: Bool

    init(for color: NoteColor) {
        if color == .plain {
            background = Palette.background
            surface = Palette.surface
            accent = Palette.accent
            onAccent = Palette.onCard
            border = Palette.textSecondary.opacity(0.2)
            checkboxPending = Palette.textSecondary
            // El aguamarina sobre el fondo claro no llega a 3:1 (1,40): en claro se usa el texto
            // principal; en oscuro, el aguamarina de siempre (decidido el 2026-12-04).
            checkboxDone = Color(
                uiColor: UIColor { traits in
                    let name = traits.userInterfaceStyle == .dark ? "NoteAqua" : "TextPrimary"
                    return UIColor(named: name, in: .module, compatibleWith: traits) ?? .label
                }
            )
            usesLightScheme = false
        } else {
            background = color.fill
            surface = Color.white.opacity(0.45)
            accent = Palette.onCard
            onAccent = color.fill
            border = Palette.onCard.opacity(0.15)
            // El gris secundario no llega a 3:1 sobre Rosa (2,76) ni Lavanda (2,95): el texto de
            // la tarjeta sí, sobre los siete colores (decidido el 2026-12-04).
            checkboxPending = Palette.onCard
            checkboxDone = Palette.onCard
            usesLightScheme = true
        }
    }
}
