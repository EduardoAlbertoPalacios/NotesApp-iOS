import Domain

/// Recupera los cambios sin guardar con los que se cerró la app, una sola vez por proceso (spec 016,
/// plan D-13). La crea `AppContainer`: así dos ventanas en iPad no abren el mismo borrador, ni se
/// vuelve a abrir al volver a "Mis notas".
@MainActor
public final class NoteDraftRecovery {
    private let recoverNoteDraft: RecoverNoteDraftUseCase
    private var recovery: Task<RecoveredNoteDraft?, Never>?
    /// Ya se buscó: a partir de aquí se puede abrir cualquier nota sin adelantarse a su borrador.
    public private(set) var isFinished = false

    public init(recoverNoteDraft: RecoverNoteDraftUseCase) {
        self.recoverNoteDraft = recoverNoteDraft
    }

    /// `nil` si no hay nada que recuperar o si ya se terminó antes. Quien llame mientras se busca
    /// espera el mismo resultado.
    public func recoverOnce() async -> RecoveredNoteDraft? {
        guard !isFinished else { return nil }
        let current =
            recovery
            ?? Task { [recoverNoteDraft] in
                // `try?` justificado: si no se pueden leer, la app se abre en "Mis notas" (CL-21) y los
                // borradores siguen guardados para el siguiente arranque.
                try? await recoverNoteDraft()
            }
        recovery = current
        let recovered = await current.value
        isFinished = true
        return recovered
    }
}
