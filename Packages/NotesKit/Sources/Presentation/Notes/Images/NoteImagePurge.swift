import Domain

/// Limpieza de las imágenes sin nota, una sola vez por proceso (spec 010, plan D-24). La crea
/// `AppContainer` y la comparten todas las listas: al volver del editor, o al abrir otra ventana
/// en iPad, otro editor puede tener una imagen aún sin guardar o una nota eliminada que todavía
/// se puede recuperar, y sus archivos no se pueden tocar.
@MainActor
public final class NoteImagePurge {
    private let purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase
    private var hasRun = false

    public init(purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase) {
        self.purgeUnusedNoteImages = purgeUnusedNoteImages
    }

    func runOnce() async {
        guard !hasRun else { return }
        hasRun = true
        // `try?` justificado (plan 010, D-24): si falla, los archivos sin nota siguen ahí hasta el
        // siguiente arranque. No afecta a las notas ni se muestra al usuario.
        try? await purgeUnusedNoteImages()
    }
}
