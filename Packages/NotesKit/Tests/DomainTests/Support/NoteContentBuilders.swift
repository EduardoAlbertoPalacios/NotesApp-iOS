import Domain

extension NoteContent {
    /// Contenido a partir de sus líneas, en orden: `.lines(("Leche", .task(isDone: true)), ("Fin", .text))`.
    static func lines(_ lines: (NoteText, NoteLineKind)...) -> NoteContent {
        NoteContent(text: .joined(lines: lines.map(\.0)), lineKinds: lines.map(\.1))
    }
}

extension NoteLineKind {
    static let pending = NoteLineKind.task(isDone: false)
    static let done = NoteLineKind.task(isDone: true)
}
