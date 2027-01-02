/// Suministra las preguntas frecuentes (spec 017, plan D-2).
public protocol HelpRepository: Sendable {
    /// En el orden en que se muestran. Van dentro de la app: no hay carga ni errores.
    func questions() -> [HelpQuestion]
}
