import Foundation

/// Cómo se ven las notas en "Mis notas" (spec 012). El orden de los casos es el del selector y el
/// de la hoja de "Ajustes" (RF-1, RF-9). El `rawValue` es lo que se guarda; los nombres visibles
/// viven en `Presentation`.
public enum NotesViewMode: String, CaseIterable, Sendable {
    case grid
    case list
}
