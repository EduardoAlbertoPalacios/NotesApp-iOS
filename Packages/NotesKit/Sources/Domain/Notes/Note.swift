import Foundation

/// Una nota del usuario.
public struct Note: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var blocks: [NoteBlock]
    public var color: NoteColor
    /// `nil` si la nota no tiene categoría.
    public var category: NoteCategory?
    public var isPinned: Bool
    public var updatedAt: Date
    /// Orden de creación; desempata notas con la misma `updatedAt` (la creada antes va primero).
    public var sequence: Int

    public init(
        id: UUID = UUID(),
        title: String,
        blocks: [NoteBlock],
        color: NoteColor,
        category: NoteCategory? = nil,
        isPinned: Bool = false,
        updatedAt: Date,
        sequence: Int
    ) {
        self.id = id
        self.title = title
        self.blocks = blocks
        self.color = color
        self.category = category
        self.isPinned = isPinned
        self.updatedAt = updatedAt
        self.sequence = sequence
    }
}

/// Un fragmento del contenido de una nota.
public enum NoteBlock: Hashable, Sendable {
    /// Texto con formato (spec 006).
    case text(NoteText)
    case task(NoteTask)
    /// Imagen en su posición dentro del contenido (spec 010).
    case image(NoteImage)
}

/// Una tarea de una lista de tareas.
public struct NoteTask: Hashable, Sendable {
    /// Texto de la tarea, con formato (spec 007, RF-35).
    public var text: NoteText
    public var isDone: Bool

    public init(text: NoteText, isDone: Bool = false) {
        self.text = text
        self.isDone = isDone
    }
}

/// Colores de nota del diseño, en el orden del selector (spec 005, RF-17).
/// El valor visual y el nombre de cada uno viven en `Presentation`. El `rawValue` es lo que se
/// guarda: no se renombra (por eso `aqua` se muestra como "Cielo" y `yellow` como "Vainilla").
public enum NoteColor: String, CaseIterable, Sendable {
    /// "Sin color" (spec 005).
    case plain
    case aqua
    case pink
    case yellow
    case lavender
    case mint
    case peach
    /// "Arena" (spec 005).
    case sand
}
