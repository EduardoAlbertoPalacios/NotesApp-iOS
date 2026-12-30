import Common
import Foundation

/// Cambios sin guardar que se conservan por si la app se cierra en segundo plano (spec 016, RF-42).
/// Son aparte de las notas: ni la lista, ni la búsqueda ni la exportación los ven (CL-22).
public protocol NoteDraftRepository: Sendable {
    /// Los borradores conservados, del más reciente al más antiguo. Uno que no se puede interpretar se
    /// borra y no aparece (CL-21); uno que no se puede leer ahora tampoco aparece, pero no se borra.
    func drafts() async throws(AppError) -> [NoteDraft]

    /// Las imágenes de todos los borradores. Al contrario que `drafts()`, lanza si alguno no se puede
    /// leer: quien va a borrar imágenes necesita conocerlas todas (CL-20).
    func imageIDs() async throws(AppError) -> Set<NoteImageID>

    /// Conserva el borrador; sustituye al que hubiera de la misma nota.
    func save(_ draft: NoteDraft) async throws(AppError)

    /// Borra el borrador de esa nota. No hace nada si no existe.
    func delete(id: UUID) async throws(AppError)
}
