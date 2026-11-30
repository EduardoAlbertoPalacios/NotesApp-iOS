import Domain

/// Estado de "Ajustes" (spec 005, D-11 a D-14).
struct SettingsState: Equatable, Sendable {
    /// Color predeterminado vigente, el que muestra la fila "Color predeterminado" (RF-16).
    var defaultColor: NoteColor
    /// Hoja "Color predeterminado" abierta, con la opción marcada sin aplicar; `nil` es hoja cerrada (D-9).
    var colorSheet: NoteColorSheetState?
    /// Alerta "No se pudo guardar el color predeterminado" (RF-58, D-12). Va en el estado y no como
    /// efecto para que no se pierda si la pantalla deja de estar visible.
    var isSaveErrorPresented = false
    /// Versión instalada de la app, para el pie "Notas · Versión …" (RF-8, D-14).
    var appVersion: String
}
