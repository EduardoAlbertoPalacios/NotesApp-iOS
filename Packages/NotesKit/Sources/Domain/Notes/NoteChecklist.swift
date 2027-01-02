import Foundation

/// Resultado de una edición del contenido: el contenido nuevo y dónde queda el cursor.
public struct NoteContentEdit: Hashable, Sendable {
    public var content: NoteContent
    /// Offset UTF-16 del cursor tras la edición.
    public var cursor: Int

    public init(content: NoteContent, cursor: Int) {
        self.content = content
        self.cursor = cursor
    }
}

/// Un cambio de texto: el rango sustituido del texto anterior y el insertado del nuevo.
public struct NoteTextChange: Hashable, Sendable {
    public var replaced: Range<Int>
    public var inserted: Range<Int>

    public init(replaced: Range<Int>, inserted: Range<Int>) {
        self.replaced = replaced
        self.inserted = inserted
    }
}

/// Reglas de las listas de tareas (spec 007, plan D-5, D-6). Sin estado: el ViewModel las usa
/// directamente. Rangos y offsets en unidades UTF-16 del texto plano del contenido.
public enum NoteChecklist {
    // MARK: - Botón "Lista de tareas"

    /// Convierte en tareas pendientes las líneas abarcadas que no lo son, y mantiene el estado
    /// de las que ya lo eran (RF-5, RF-7, RF-8). Si todas son tareas, las pasa a texto y
    /// pierden su estado (RF-6, RF-9, RF-12). El texto y su formato no cambian (RF-10, RF-11).
    public static func toggleTasks(in selection: Range<Int>, of content: NoteContent) -> NoteContent {
        // Las imágenes no se convierten en tareas (spec 010, RF-43).
        let lines = coveredLines(selection, of: content).filter { !content.lineKinds[$0].isImage }
        var kinds = content.lineKinds
        guard !lines.isEmpty else { return content }
        let allTasks = lines.allSatisfy { kinds[$0].isTask }
        for line in lines {
            if allTasks {
                kinds[line] = .text
            } else if !kinds[line].isTask {
                kinds[line] = .task(isDone: false)
            }
        }
        return NoteContent(text: content.text, lineKinds: kinds)
    }

    /// Líneas abarcadas por una selección. Una selección que acaba justo al inicio de una línea
    /// no la abarca: no incluye ninguno de sus caracteres.
    static func coveredLines(_ selection: Range<Int>, of content: NoteContent) -> ClosedRange<Int> {
        let selection = selection.clamped(to: 0..<content.text.length)
        let first = content.line(at: selection.lowerBound)
        var last = content.line(at: selection.upperBound)
        if !selection.isEmpty, last > first, content.lineRanges[last].lowerBound == selection.upperBound {
            last -= 1
        }
        return first...last
    }

    // MARK: - Casillas

    /// Marca o desmarca la tarea de la línea (RF-23, RF-24). Una línea de texto no cambia.
    /// El texto y su formato no cambian (RF-27, RF-31).
    public static func toggleDone(line: Int, of content: NoteContent) -> NoteContent {
        guard content.lineKinds.indices.contains(line), case .task(let isDone) = content.lineKinds[line] else {
            return content
        }
        var kinds = content.lineKinds
        kinds[line] = .task(isDone: !isDone)
        return NoteContent(text: content.text, lineKinds: kinds)
    }

    // MARK: - Escribir

    /// Aplica una edición del texto (plan D-6):
    /// - las líneas que no toca no cambian;
    /// - la línea donde empieza conserva su tipo, así que lo que se une a una tarea pasa a la
    ///   tarea (RF-18);
    /// - cada línea nueva es una tarea pendiente si la edición empezó en una tarea (RF-14,
    ///   RF-20) o texto si empezó en texto (RF-21).
    ///
    /// Excepción: Intro en una tarea vacía la pasa a texto sin añadir línea (RF-16).
    ///
    /// Las imágenes que quedan dentro de `range` se borran (spec 010, RF-34) y el resultado pasa
    /// por las reglas de `NoteImages`: cada imagen sigue en su propia línea (plan 010, D-4).
    public static func applyEdit(
        replacing range: Range<Int>,
        with replacement: NoteText,
        in content: NoteContent
    ) -> NoteContentEdit {
        let range = range.clamped(to: 0..<content.text.length)
        // Un texto pegado no puede traer imágenes: solo el botón "Imagen" y pegar una imagen las añaden.
        let replacement = NoteImages.strippingMarkers(replacement)
        let images = NoteImages.positions(
            NoteImages.positions(in: content), afterReplacing: range, length: replacement.length)
        let first = content.line(at: range.lowerBound)
        let last = content.line(at: range.upperBound)
        let firstKind = content.lineKinds[first]

        if range.isEmpty, replacement.plainText == "\n", firstKind.isTask, content.lineRanges[first].isEmpty {
            var kinds = content.lineKinds
            kinds[first] = .text
            return NoteContentEdit(content: NoteContent(text: content.text, lineKinds: kinds), cursor: range.lowerBound)
        }

        let added = replacement.plainText.utf16.filter { $0 == NoteText.newline }.count
        let newKind: NoteLineKind = firstKind.isTask ? .task(isDone: false) : .text
        var kinds = content.lineKinds
        if range.isEmpty, replacement.plainText == "\n", firstKind.isTask,
            range.lowerBound == content.lineRanges[first].lowerBound
        {
            // Intro al inicio de una tarea con texto: se inserta encima una tarea pendiente vacía
            // y la tarea conserva su estado (decidido con el usuario el 2026-12-04).
            kinds.insert(.task(isDone: false), at: first)
        } else {
            kinds.replaceSubrange(first...last, with: [firstKind] + Array(repeating: newKind, count: added))
        }
        let text = content.text.replacing(range, with: replacement)
        return NoteImages.restructure(
            text: text,
            kinds: kinds,
            images: images,
            cursor: range.lowerBound + replacement.length
        )
    }

    /// Borrar con el cursor al inicio de una línea (D-6): una tarea pasa a texto con su texto
    /// (RF-17); una línea de texto se une a la anterior, como siempre (RF-18). Al inicio del
    /// contenido, una línea de texto no cambia. Detrás de una imagen, borra la imagen (spec 010).
    public static func deleteBackward(atStartOf line: Int, of content: NoteContent) -> NoteContentEdit {
        guard content.lineKinds.indices.contains(line) else {
            return NoteContentEdit(content: content, cursor: 0)
        }
        let start = content.lineRanges[line].lowerBound
        if content.lineKinds[line].isTask {
            var kinds = content.lineKinds
            kinds[line] = .text
            return NoteContentEdit(content: NoteContent(text: content.text, lineKinds: kinds), cursor: start)
        }
        guard line > 0 else { return NoteContentEdit(content: content, cursor: start) }
        if case .image(let image) = content.lineKinds[line - 1] {
            // Justo después de una imagen, borrar quita la imagen (spec 010, RF-31).
            let result = NoteImages.remove(image.id, from: content)
            return NoteContentEdit(content: result, cursor: content.lineRanges[line - 1].lowerBound)
        }
        if content.lineKinds[line].isImage {
            // Antes de una imagen: una línea vacía encima se borra; si tiene texto, nada cambia,
            // porque la imagen no puede unirse a un párrafo (plan 010, D-4).
            let previous = content.lineRanges[line - 1]
            guard previous.isEmpty, content.lineKinds[line - 1] == .text else {
                return NoteContentEdit(content: content, cursor: previous.upperBound)
            }
            var lines = content.lines
            var kinds = content.lineKinds
            lines.remove(at: line - 1)
            kinds.remove(at: line - 1)
            return NoteContentEdit(
                content: NoteContent(text: .joined(lines: lines), lineKinds: kinds), cursor: previous.lowerBound)
        }
        return applyEdit(replacing: (start - 1)..<start, with: NoteText(), in: content)
    }

    // MARK: - Qué cambió

    /// Deduce qué cambió entre dos textos (plan D-7). Lo que hay detrás del cursor se da por
    /// intacto: primero se busca el sufijo común (sin pasar del cursor) y después el prefijo.
    /// Así un `\n` escrito junto a otro queda en el cursor. `nil` si los textos son iguales.
    /// Los rangos nunca cortan un par sustituto: dos emojis distintos pueden compartir la mitad.
    public static func change(from old: String, to new: String, cursor: Int) -> NoteTextChange? {
        let old = Array(old.utf16)
        let new = Array(new.utf16)
        guard old != new else { return nil }
        let cursor = min(max(cursor, 0), new.count)
        var suffix = 0
        while suffix < old.count, suffix < new.count - cursor,
            old[old.count - 1 - suffix] == new[new.count - 1 - suffix]
        {
            suffix += 1
        }
        if suffix > 0, UTF16.isTrailSurrogate(new[new.count - suffix]) { suffix -= 1 }
        var prefix = 0
        while prefix < old.count - suffix, prefix < new.count - suffix, old[prefix] == new[prefix] {
            prefix += 1
        }
        if prefix > 0, UTF16.isLeadSurrogate(new[prefix - 1]) { prefix -= 1 }
        return NoteTextChange(replaced: prefix..<(old.count - suffix), inserted: prefix..<(new.count - suffix))
    }
}
