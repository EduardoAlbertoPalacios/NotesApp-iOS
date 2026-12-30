import Foundation

extension NoteDraft {
    /// Título sin espacios ni saltos de línea exteriores.
    var cleanedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Bloques que se guardan. Si ningún bloque tiene texto, tareas incluidas, no hay contenido
    /// (spec 007, RF-42, RF-43). Si lo hay, se quitan solo los bloques de texto en blanco del
    /// final, como la línea vacía que el editor añade para poder escribir: los de en medio
    /// son líneas vacías entre tareas que el usuario dejó (RF-38, plan 007 D-12).
    var cleanedBlocks: [NoteBlock] {
        guard blocks.contains(where: \.hasText) else { return [] }
        var result = blocks
        while let last = result.last, last.isBlankText {
            result.removeLast()
        }
        return result
    }

    /// Sin título ni contenido una vez limpio: lo que las specs 002 y 003 tratan como nota vacía.
    /// El editor la usa para no mostrar "Guardado" en una nota que no se guarda (spec 007, RF-42).
    public var isEmptyWhenCleaned: Bool {
        cleanedTitle.isEmpty && cleanedBlocks.isEmpty
    }

    /// Si hay algo que el usuario podría querer guardar (spec 016, "Cambios sin guardar"): en una nota
    /// ya guardada, cualquier diferencia con esa versión, también haberla vaciado; en una que nunca se
    /// guardó, que no esté vacía.
    public func hasChanges(from saved: Note?) -> Bool {
        guard let saved else { return !isEmptyWhenCleaned }
        return !matches(saved)
    }

    /// Igual que `note` en todo lo que el usuario puede cambiar en el editor.
    func matches(_ note: Note) -> Bool {
        let other = NoteDraft(editing: note)
        return color == other.color
            && category == other.category
            && isPinned == other.isPinned
            && cleanedTitle == other.cleanedTitle
            && comparableBlocks == other.comparableBlocks
    }

    /// Los bloques limpios, agrupados como los deja el editor: una nota guardada con dos bloques de
    /// texto seguidos tiene el mismo contenido que con uno solo, y no debe parecer modificada al abrirla.
    private var comparableBlocks: [NoteBlock] {
        // Primero limpiar: agrupados, un bloque vacío final quedaría como un salto de línea del anterior.
        NoteContent(blocks: cleanedBlocks).blocks
    }
}

extension NoteBlock {
    fileprivate var isBlankText: Bool {
        guard case .text(let text) = self else { return false }
        return text.plainText.isBlank
    }

    /// Texto escrito, en un bloque de texto o en una tarea, o una imagen.
    fileprivate var hasText: Bool {
        switch self {
        case .text(let text): !text.plainText.isBlank
        case .task(let task): !task.text.plainText.isBlank
        // Una imagen es contenido aunque la nota no tenga texto (spec 010, RF-46).
        case .image: true
        }
    }
}

extension String {
    fileprivate var isBlank: Bool {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
