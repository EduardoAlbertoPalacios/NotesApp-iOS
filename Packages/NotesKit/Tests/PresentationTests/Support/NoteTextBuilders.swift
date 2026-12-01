import Domain

extension NoteText {
    /// Texto con formato a partir de sus tramos, en orden: `.styled(("Reu", .bold), ("nión", []))`.
    static func styled(_ runs: (String, NoteTextStyles)...) -> NoteText {
        NoteText(runs: runs.map { NoteTextRun($0.0, styles: $0.1) })
    }
}
