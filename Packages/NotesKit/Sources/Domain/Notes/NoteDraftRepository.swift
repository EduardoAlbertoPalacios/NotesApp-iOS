import Common
import Foundation

/// Cambios sin guardar que se conservan por si la app se cierra en segundo plano (spec 016, RF-42).
/// Son aparte de las notas: ni la lista, ni la búsqueda ni la exportación los ven (CL-22).
public protocol NoteDraftRepository: Sendable {
    /// Los borradores conservados, del más reciente al más antiguo. Uno que no se puede interpretar se
    /// borra y no aparece (CL-21).
    func drafts() async throws(AppError) -> [NoteDraft]

    /// Conserva el borrador; sustituye al que hubiera de la misma nota.
    func save(_ draft: NoteDraft) async throws(AppError)

    /// Borra el borrador de esa nota. No hace nada si no existe.
    func delete(id: UUID) async throws(AppError)
}
