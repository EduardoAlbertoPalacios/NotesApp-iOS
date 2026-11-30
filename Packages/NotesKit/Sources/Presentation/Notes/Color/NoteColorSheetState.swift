import Domain

/// Hoja de color abierta (spec 005, D-9). Cada pantalla la guarda como `colorSheet: NoteColorSheetState?`
/// en su estado: `nil` es hoja cerrada. `selected` es la opción marcada, que aún no se ha aplicado (RF-37).
struct NoteColorSheetState: Equatable, Sendable {
    var selected: NoteColor
}
