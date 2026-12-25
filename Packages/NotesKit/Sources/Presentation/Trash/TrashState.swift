import Domain

/// Estado de la pantalla "Papelera" (spec 014).
struct TrashState: Equatable, Sendable {
    var isLoading = true
    /// "No se pudo cargar la papelera" en lugar de la lista (RF-28).
    var hasLoadError = false
    /// Notas que se muestran, la última eliminada primero y sin las vencidas (RF-23, RF-65).
    var items: [TrashItem] = []
    /// Plazo vigente (RF-50).
    var retention: TrashRetention
    /// Hoja abierta: la de acciones de una nota o la del plazo (RF-30, RF-49).
    var sheet: TrashSheet?
    /// Confirmación pendiente (RF-36, RF-43, RF-54).
    var confirmation: TrashConfirmation?
    /// Aviso inferior. Los fallos salen aquí y no en una alerta: SwiftUI descarta la que se presenta
    /// mientras se cierra la de confirmación (plan D-23).
    var banner: TrashBanner?

    /// Papelera leída y sin notas (RF-27).
    var isEmpty: Bool { !isLoading && !hasLoadError && items.isEmpty }
}

/// Una nota de la papelera tal como se muestra.
struct TrashItem: Identifiable, Equatable, Sendable {
    let trashed: TrashedNote
    /// Días que faltan para que se elimine, o `nil` con "Nunca" (RF-25).
    let daysLeft: Int?

    var id: TrashedNote.ID { trashed.id }

    /// La nota sin fijar: en la papelera no se ve ni se lee como fijada (RF-24).
    var displayNote: Note {
        var note = trashed.note
        note.isPinned = false
        return note
    }
}

enum TrashSheet: Identifiable, Equatable, Sendable {
    /// "Restaurar" y "Eliminar definitivamente" (RF-30).
    case actions(TrashedNote)
    /// "Vaciar automáticamente" (RF-49).
    case retention

    var id: String {
        switch self {
        case .actions(let note): note.id.uuidString
        case .retention: "retention"
        }
    }
}

enum TrashConfirmation: Equatable, Sendable {
    case delete(TrashedNote)
    /// Lleva las notas que se veían al pedir la confirmación: son las que se eliminan (RF-43).
    case empty([TrashedNote])
    /// Plazo nuevo y número de notas que quedarían vencidas (RF-54).
    case retention(TrashRetention, expiring: Int)
}

enum TrashBanner: Equatable, Sendable {
    /// "Nota restaurada" (RF-33).
    case restored
    case failure(TrashFailure)
}

enum TrashFailure: Equatable, Sendable {
    /// "No se pudo restaurar la nota" (RF-35).
    case restore
    /// "No se pudo eliminar la nota" (RF-40).
    case delete
    /// "No se pudo vaciar la papelera" (RF-47).
    case empty
    /// "No se pudo guardar el plazo" (RF-63).
    case saveRetention
}
