import Foundation

/// Reglas de las imágenes dentro del contenido (spec 010, plan D-3, D-4). Sin estado: el ViewModel
/// las usa directamente. Offsets en unidades UTF-16 del texto plano del contenido.
///
/// Cada imagen es una línea propia cuyo texto es solo `marker` (U+FFFC). Estas reglas mantienen
/// esa forma tras cualquier edición: el texto escrito junto a una imagen pasa a su propia línea,
/// un `marker` sin imagen se descarta y detrás de la última imagen siempre hay una línea de texto.
public enum NoteImages {
    /// "Object replacement character": el carácter que ocupa una imagen en el texto.
    public static let marker: Character = "\u{FFFC}"
    static let markerUnit: UInt16 = 0xFFFC
    static var markerText: NoteText { NoteText(String(marker)) }

    // MARK: - Insertar

    /// Inserta la imagen y devuelve dónde queda el cursor: al principio de la línea de texto que
    /// sigue a la imagen (RF-22, RF-23).
    /// - En un párrafo, en la posición del cursor: lo parte si el cursor está en medio y cada parte
    ///   conserva su formato; al principio o al final no deja líneas vacías (RF-16 a RF-18).
    /// - Con el cursor en una tarea o en una imagen, o `nil` (foco en el título o en ningún
    ///   campo), al final del contenido (RF-19 a RF-21).
    public static func insert(_ image: NoteImage, at cursor: Int?, in content: NoteContent) -> NoteContentEdit {
        var images = positions(in: content)
        let edit: NoteContentEdit
        if let cursor, case .text = content.lineKinds[content.line(at: min(max(cursor, 0), content.text.length))] {
            let cursor = min(max(cursor, 0), content.text.length)
            images = shifted(images, from: cursor, by: 1)
            images[cursor] = image
            let text = content.text.replacing(cursor..<cursor, with: markerText)
            edit = restructure(text: text, kinds: content.lineKinds, images: images, cursor: cursor + 1)
        } else {
            let ranges = content.lineRanges
            let last = ranges.count - 1
            if content.lineKinds[last] == .text, ranges[last].isEmpty {
                // La línea vacía del final pasa a ser la imagen: no se acumulan líneas vacías.
                let position = ranges[last].lowerBound
                images[position] = image
                let text = content.text.replacing(position..<position, with: markerText)
                edit = restructure(text: text, kinds: content.lineKinds, images: images, cursor: position + 1)
            } else {
                let position = content.text.length + 1
                images[position] = image
                let text = content.text + NoteText("\n") + markerText
                edit = restructure(
                    text: text, kinds: content.lineKinds + [.image(image)], images: images, cursor: position + 1)
            }
        }
        return withTextLine(after: image.id, in: edit.content)
    }

    /// Quita la imagen y su línea (RF-33).
    public static func remove(_ id: NoteImageID, from content: NoteContent) -> NoteContent {
        var lines: [NoteText] = []
        var kinds: [NoteLineKind] = []
        for (line, kind) in zip(content.lines, content.lineKinds) {
            if case .image(let image) = kind, image.id == id { continue }
            lines.append(line)
            kinds.append(kind)
        }
        return finished(lines: lines, kinds: kinds)
    }

    /// Las imágenes del contenido, en orden.
    public static func images(in content: NoteContent) -> [NoteImage] {
        content.lineKinds.compactMap { kind in
            if case .image(let image) = kind { image } else { nil }
        }
    }

    /// Deja el contenido en su forma correcta (D-4) sin cambiar nada más.
    public static func normalize(_ content: NoteContent) -> NoteContent {
        restructure(text: content.text, kinds: content.lineKinds, images: positions(in: content), cursor: 0).content
    }

    // MARK: - Para `NoteChecklist`

    /// Offset del `marker` de cada imagen.
    static func positions(in content: NoteContent) -> [Int: NoteImage] {
        var result: [Int: NoteImage] = [:]
        for (range, kind) in zip(content.lineRanges, content.lineKinds) {
            guard case .image(let image) = kind else { continue }
            let line = Array(content.text.plainText.utf16[...].dropFirst(range.lowerBound).prefix(range.count))
            if let index = line.firstIndex(of: markerUnit) {
                result[range.lowerBound + index] = image
            }
        }
        return result
    }

    /// Las imágenes tras sustituir `range` por un texto de `length` unidades: las de antes no se
    /// mueven, las de después se desplazan y las de dentro se borran (RF-34).
    static func positions(_ images: [Int: NoteImage], afterReplacing range: Range<Int>, length: Int) -> [Int: NoteImage] {
        var result: [Int: NoteImage] = [:]
        for (offset, image) in images {
            if offset < range.lowerBound {
                result[offset] = image
            } else if offset >= range.upperBound {
                result[offset + length - range.count] = image
            }
        }
        return result
    }

    /// El texto sin ningún `marker`: un texto pegado no puede traer imágenes.
    static func strippingMarkers(_ text: NoteText) -> NoteText {
        guard text.plainText.utf16.contains(markerUnit) else { return text }
        return NoteText(runs: text.runs.map { NoteTextRun($0.text.filter { $0 != marker }, styles: $0.styles) })
    }

    /// Reconstruye las líneas para que cada imagen ocupe una línea propia (D-4):
    /// - en cada línea, el texto antes y después de una imagen pasa a líneas propias, con el tipo
    ///   de la línea (texto o tarea); una línea de imagen que perdió su imagen pasa a texto;
    /// - un `marker` que no está en `images` se descarta;
    /// - las líneas de imagen no llevan formato (RF-42);
    /// - si la última línea es una imagen, se añade una línea de texto vacía detrás.
    ///
    /// `cursor` es un offset de `text`; el resultado lo lleva a la misma posición del texto nuevo
    /// o, si cae en algo que se descartó, al principio de lo siguiente que queda.
    static func restructure(
        text: NoteText,
        kinds: [NoteLineKind],
        images: [Int: NoteImage],
        cursor: Int
    ) -> NoteContentEdit {
        let lines = text.lines
        var ranges: [Range<Int>] = []
        var start = 0
        for line in lines {
            ranges.append(start..<(start + line.length))
            start += line.length + 1
        }
        let units = Array(text.plainText.utf16)

        var outLines: [NoteText] = []
        var outKinds: [NoteLineKind] = []
        var length = 0
        var newCursor: Int?

        /// Añade una línea que empieza en `oldStart` del texto anterior; `pieces` dice de dónde
        /// sale cada trozo de la línea (offset anterior, offset dentro de la línea, longitud).
        func emit(_ line: NoteText, _ kind: NoteLineKind, oldStart: Int, pieces: [(old: Int, local: Int, count: Int)]) {
            let lineStart = outLines.isEmpty ? 0 : length + 1
            if newCursor == nil, cursor < oldStart {
                newCursor = lineStart
            }
            for piece in pieces where newCursor == nil && (piece.old...(piece.old + piece.count)).contains(cursor) {
                newCursor = lineStart + piece.local + (cursor - piece.old)
            }
            outLines.append(line)
            outKinds.append(kind)
            length = lineStart + line.length
        }

        for (index, range) in ranges.enumerated() {
            let lineKind = index < kinds.count ? kinds[index] : .text
            let textKind: NoteLineKind = lineKind.isImage ? .text : lineKind
            var pending = NoteText()
            var pendingPieces: [(old: Int, local: Int, count: Int)] = []
            var pendingStart = range.lowerBound
            var emitted = false

            func flush(force: Bool) {
                guard force || pending.length > 0 else { return }
                emit(pending, textKind, oldStart: pendingStart, pieces: pendingPieces)
                emitted = true
            }

            var segmentStart = range.lowerBound
            for offset in range where units[offset] == markerUnit {
                if segmentStart < offset {
                    pendingPieces.append((segmentStart, pending.length, offset - segmentStart))
                    pending = pending + text.subtext(segmentStart..<offset)
                }
                if let image = images[offset] {
                    flush(force: false)
                    emit(markerText, .image(image), oldStart: offset, pieces: [(offset, 0, 0)])
                    emitted = true
                    pending = NoteText()
                    pendingPieces = []
                    pendingStart = offset + 1
                }
                segmentStart = offset + 1
            }
            if segmentStart < range.upperBound {
                pendingPieces.append((segmentStart, pending.length, range.upperBound - segmentStart))
                pending = pending + text.subtext(segmentStart..<range.upperBound)
            } else if pendingPieces.isEmpty {
                pendingPieces.append((segmentStart, 0, 0))
            }
            // Una línea sin imágenes se conserva aunque esté vacía: es una línea que dejó el usuario.
            flush(force: !emitted)
        }

        let content = finished(lines: outLines, kinds: outKinds)
        return NoteContentEdit(content: content, cursor: min(newCursor ?? content.text.length, content.text.length))
    }

    // MARK: - Privado

    private static func shifted(_ images: [Int: NoteImage], from offset: Int, by delta: Int) -> [Int: NoteImage] {
        Dictionary(uniqueKeysWithValues: images.map { ($0.key >= offset ? $0.key + delta : $0.key, $0.value) })
    }

    /// Contenido a partir de líneas: nunca vacío, y con una línea de texto detrás de la última imagen.
    private static func finished(lines: [NoteText], kinds: [NoteLineKind]) -> NoteContent {
        var lines = lines
        var kinds = kinds
        if kinds.last?.isImage ?? true {
            lines.append(NoteText())
            kinds.append(.text)
        }
        return NoteContent(text: .joined(lines: lines), lineKinds: kinds)
    }

    /// Asegura una línea de texto justo detrás de la imagen y deja el cursor al principio de esa
    /// línea (RF-22, RF-23).
    private static func withTextLine(after id: NoteImageID, in content: NoteContent) -> NoteContentEdit {
        var lines = content.lines
        var kinds = content.lineKinds
        guard
            let index = kinds.firstIndex(where: { if case .image(let image) = $0 { image.id == id } else { false } })
        else {
            return NoteContentEdit(content: content, cursor: content.text.length)
        }
        if index + 1 >= kinds.count || kinds[index + 1] != .text {
            lines.insert(NoteText(), at: index + 1)
            kinds.insert(.text, at: index + 1)
        }
        let result = NoteContent(text: .joined(lines: lines), lineKinds: kinds)
        return NoteContentEdit(content: result, cursor: result.lineRanges[index + 1].lowerBound)
    }
}
