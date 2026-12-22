import Foundation

/// Reglas para compartir una nota (spec 013, plan D-1, D-2). Sin estado: el ViewModel las usa
/// directamente. Trabajan sobre lo que se ve en el editor (título y contenido), no sobre la nota
/// guardada (RF-6).
public enum NoteSharing {
    /// Prefijo de una tarea pendiente (RF-14).
    public static let pendingTaskPrefix = "☐ "
    /// Prefijo de una tarea completada (RF-15).
    public static let doneTaskPrefix = "☑ "

    /// `true` si hay algo que compartir: título, contenido o alguna imagen (RF-2, RF-3).
    public static func canShare(title: String, content: NoteContent) -> Bool {
        sharedTitle(title) != nil || !sharedLines(of: content).isEmpty || !images(in: content).isEmpty
    }

    /// Texto plano que se comparte: título, una línea en blanco y contenido (RF-11 a RF-13); las
    /// tareas con su prefijo (RF-14, RF-15), sin formato (RF-16) y sin las imágenes (RF-17).
    /// `nil` si no hay ni título ni contenido.
    public static func text(title: String, content: NoteContent) -> String? {
        let body = sharedLines(of: content).joined(separator: "\n")
        switch (sharedTitle(title), body.isEmpty) {
        case (let title?, false): return title + "\n\n" + body
        case (let title?, true): return title
        case (nil, false): return body
        case (nil, true): return nil
        }
    }

    /// Asunto para las apps que lo admiten (RF-19): el título, si lo hay.
    public static func subject(title: String) -> String? {
        sharedTitle(title)
    }

    /// Imágenes del contenido en el orden en que aparecen (RF-20, RF-21).
    public static func images(in content: NoteContent) -> [NoteImage] {
        content.lineKinds.compactMap { kind in
            if case .image(let image) = kind { image } else { nil }
        }
    }

    // MARK: - Privado

    /// El título sin espacios ni saltos de línea en los extremos; `nil` si queda vacío.
    private static func sharedTitle(_ title: String) -> String? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Las líneas del contenido en texto plano, sin las de imagen y sin las líneas en blanco del
    /// principio y del final (D-2). Una tarea cuenta aunque esté vacía.
    private static func sharedLines(of content: NoteContent) -> [String] {
        var lines: [(text: String, isBlank: Bool)] = []
        for (line, kind) in zip(content.lines, content.lineKinds) {
            switch kind {
            case .text:
                let text = line.plainText
                lines.append((text, text.trimmingCharacters(in: .whitespaces).isEmpty))
            case .task(let isDone):
                lines.append(((isDone ? doneTaskPrefix : pendingTaskPrefix) + line.plainText, false))
            case .image:
                continue
            }
        }
        guard let first = lines.firstIndex(where: { !$0.isBlank }),
            let last = lines.lastIndex(where: { !$0.isBlank })
        else { return [] }
        return lines[first...last].map(\.text)
    }
}
