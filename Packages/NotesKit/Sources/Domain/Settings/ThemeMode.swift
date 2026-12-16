import Foundation

/// Tema de la app que elige el usuario en "Ajustes" (spec 011). Sin opción "Automático": la app
/// deja de seguir al dispositivo (RF-14 a RF-16). El orden de los casos es el de la hoja (RF-4).
/// El `rawValue` es lo que se guarda; los nombres visibles viven en `Presentation`.
public enum ThemeMode: String, CaseIterable, Sendable {
    case light
    case dark
}
