import Domain

enum TrashIntent: Equatable, Sendable {
    /// Botón ← (RF-21).
    case backTapped
    /// Tarjeta: abre la hoja de acciones (RF-30).
    case noteTapped(TrashedNote)
    /// "Restaurar" en la hoja de acciones (RF-32).
    case restoreTapped
    /// "Eliminar definitivamente" en la hoja de acciones: pide confirmación (RF-36).
    case deleteTapped
    /// "Vaciar papelera": pide confirmación (RF-43).
    case emptyTapped
    /// Botón del plazo (RF-49).
    case retentionButtonTapped
    /// Opción de la hoja del plazo; siempre cierra la hoja (RF-51, RF-53, RF-54).
    case retentionOptionTapped(TrashRetention)
    /// Cierre de una hoja sin elegir: deslizar o tocar fuera (RF-31, RF-52).
    case sheetDismissed
    /// La hoja terminó de cerrarse, por cualquier vía: ya se puede mostrar una alerta (plan D-22).
    case sheetClosed
    /// Botón destructivo de una confirmación (RF-37, RF-44, RF-55).
    case confirmed(TrashConfirmation)
    /// "Cancelar" (RF-38, RF-45, RF-57).
    case confirmationDismissed
    /// La app volvió a primer plano: puede haber cambiado el día (plan D-19).
    case becameActive
}
