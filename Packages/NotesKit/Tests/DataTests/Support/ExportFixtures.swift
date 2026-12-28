import Domain

extension NoteExportDocument {
    static func fixture(
        fileName: String = "Nota.pdf",
        title: String? = nil,
        details: String = "12 nov 2026, 10:30",
        blocks: [NoteBlock] = []
    ) -> NoteExportDocument {
        NoteExportDocument(fileName: fileName, title: title, details: details, blocks: blocks)
    }
}

/// Retiene a quien llega hasta que han llegado `count`; después deja pasar a todos. Así dos tareas
/// están a la vez en el mismo punto sin esperas por tiempo.
actor Rendezvous {
    private let count: Int
    private var arrived = 0
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(count: Int) {
        self.count = count
    }

    func arrive() async {
        arrived += 1
        guard arrived < count else {
            for continuation in waiting { continuation.resume() }
            waiting = []
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }
}
