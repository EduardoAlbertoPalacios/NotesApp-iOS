import Domain

/// Borrado automático de las notas vencidas (spec 014, RF-64, plan D-26). La crea `AppContainer` y
/// `NotesApp` la llama cada vez que la app pasa a activa: nunca antes, porque con el dispositivo
/// bloqueado los ajustes pueden no estar disponibles y el plazo parecería no elegido.
@MainActor
public final class NoteTrashPurge {
    private let purgeExpiredNotes: PurgeExpiredNotesUseCase
    private var isRunning = false

    public init(purgeExpiredNotes: PurgeExpiredNotesUseCase) {
        self.purgeExpiredNotes = purgeExpiredNotes
    }

    /// Si ya hay un borrado en curso, no lanza otro.
    public func run() async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        // `try?` justificado (RF-65, RF-66): si falla, las vencidas no se muestran y se vuelve a
        // intentar la próxima vez que la app pase a activa. No se muestra al usuario.
        try? await purgeExpiredNotes()
    }
}
