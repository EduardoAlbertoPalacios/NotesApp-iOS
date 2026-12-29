import Domain

/// Recupera los cambios sin guardar con los que se cerró la app, una sola vez por proceso (spec 016,
/// plan D-13). La crea `AppContainer`: así dos ventanas en iPad no abren el mismo borrador, ni se
/// vuelve a abrir al volver a "Mis notas".
@MainActor
public final class NoteDraftRecovery {
    private let recoverNoteDraft: RecoverNoteDraftUseCase
    private var hasRun = false

    public init(recoverNoteDraft: RecoverNoteDraftUseCase) {
        self.recoverNoteDraft = recoverNoteDraft
    }

    /// `nil` si no hay nada que recuperar o si ya se llamó antes.
    public func recoverOnce() async -> RecoveredNoteDraft? {
        guard !hasRun else { return nil }
        hasRun = true
        // `try?` justificado: si no se pueden leer, la app se abre en "Mis notas" (CL-21) y los
        // borradores siguen guardados para el siguiente arranque.
        return try? await recoverNoteDraft()
    }
}
