import Foundation

/// Campo del editor en el que ocurre un cambio deshacible (spec 008).
public enum NoteEditField: Hashable, Sendable {
    case title
    case content
}

/// Dónde estaba el cursor: campo y selección en offsets UTF-16 (vacía si solo hay cursor).
public enum NoteEditCursor: Hashable, Sendable {
    case title(Range<Int>)
    case content(Range<Int>)
}

/// De dónde viene un cambio de texto.
public enum NoteEditOrigin: Hashable, Sendable {
    /// Escribir, borrar, dictar o autocorregir.
    case keyboard
    /// Pegar o cortar: siempre es un paso propio (spec 008, RF-20).
    case pasteboard
}

/// Lo que se restaura al deshacer o rehacer: título, contenido (con formato y tareas) y cursor
/// (plan 008, D-2). El color, la categoría y la fijada no forman parte (RF-25, RF-45).
public struct NoteEditSnapshot: Hashable, Sendable {
    public var title: String
    public var content: NoteContent
    /// `nil` si ningún campo tenía el cursor.
    public var cursor: NoteEditCursor?

    public init(title: String, content: NoteContent, cursor: NoteEditCursor?) {
        self.title = title
        self.content = content
        self.cursor = cursor
    }
}

/// Historial de deshacer y rehacer de una sesión de edición (spec 008). Valor puro: las reglas
/// viven en `NoteUndo` y el editor lo guarda mientras la nota está abierta (RF-47 a RF-49).
public struct NoteUndoHistory: Hashable, Sendable {
    /// Pasos que se conservan como máximo (RF-46).
    public static let limit = 100

    struct Step: Hashable, Sendable {
        var before: NoteEditSnapshot
        var after: NoteEditSnapshot
    }

    /// Tipo de cambio que aún se puede unir al último paso.
    enum OpenStep: Hashable, Sendable {
        case typing(NoteEditField)
        case deleting(NoteEditField)
    }

    var undoSteps: [Step] = []
    var redoSteps: [Step] = []
    /// `nil` si el último paso está cerrado.
    var openStep: OpenStep?

    public init() {}

    public var canUndo: Bool { !undoSteps.isEmpty }
    public var canRedo: Bool { !redoSteps.isEmpty }
}

/// Resultado de deshacer o rehacer: el historial nuevo y el estado al que vuelve el editor.
public struct NoteUndoResult: Hashable, Sendable {
    public var history: NoteUndoHistory
    public var snapshot: NoteEditSnapshot
}

/// Reglas del historial de deshacer (spec 008, plan D-1 a D-4, D-6). Sin estado: el ViewModel
/// las usa directamente, como `NoteFormatting` y `NoteChecklist`.
public enum NoteUndo {
    // MARK: - Registrar

    /// Registra un cambio de texto en `field`. `change` es el cambio del texto plano (como lo da
    /// `NoteChecklist.change`) e `inserted`, el texto insertado.
    ///
    /// - Pegar o cortar es un paso propio (RF-20).
    /// - Escribir se une al paso de escritura abierto del mismo campo (RF-26); borrar, al de
    ///   borrado (RF-27). Si no, se cierra el abierto y empieza otro (RF-31).
    /// - Escribir sobre una selección cierra el paso abierto y empieza uno de escritura (D-3).
    /// - Un espacio o un salto de línea cierran el paso, incluidos (RF-28, RF-29).
    public static func recordTextChange(
        in field: NoteEditField,
        change: NoteTextChange,
        inserted: String,
        origin: NoteEditOrigin,
        before: NoteEditSnapshot,
        after: NoteEditSnapshot,
        in history: NoteUndoHistory
    ) -> NoteUndoHistory {
        guard origin == .keyboard else {
            return recordStandalone(before: before, after: after, in: history)
        }
        let insertsText = !change.inserted.isEmpty
        let replacesText = !change.replaced.isEmpty
        var history = history
        switch (insertsText, replacesText) {
        case (true, false):
            history = append(.typing(field), before: before, after: after, to: history)
        case (false, _):
            history = append(.deleting(field), before: before, after: after, to: history)
        case (true, true):
            history.openStep = nil
            history = append(.typing(field), before: before, after: after, to: history)
        }
        if insertsText, inserted.contains(where: { $0 == " " || $0.isNewline }) {
            history.openStep = nil
        }
        return history
    }

    /// Registra un cambio que siempre es un paso propio: formato con selección, botón
    /// "Lista de tareas" o casilla (RF-21 a RF-23). Cierra antes el paso abierto (RF-33).
    public static func recordStandalone(
        before: NoteEditSnapshot,
        after: NoteEditSnapshot,
        in history: NoteUndoHistory
    ) -> NoteUndoHistory {
        var history = history
        history.openStep = nil
        history = push(NoteUndoHistory.Step(before: before, after: after), to: history)
        return history
    }

    /// Cierra el paso abierto: al mover el cursor, cambiar de campo o tras la pausa (RF-30, RF-32).
    public static func close(_ history: NoteUndoHistory) -> NoteUndoHistory {
        var history = history
        history.openStep = nil
        return history
    }

    // MARK: - Deshacer y rehacer

    /// Deshace el último paso, cerrando antes el abierto (RF-34). Devuelve el estado anterior a
    /// ese paso (RF-35) y lo pasa a la pila de rehacer (RF-12). `nil` si no hay pasos (RF-8).
    public static func undo(_ history: NoteUndoHistory) -> NoteUndoResult? {
        var history = history
        history.openStep = nil
        guard let step = history.undoSteps.popLast() else { return nil }
        history.redoSteps.append(step)
        return NoteUndoResult(history: history, snapshot: step.before)
    }

    /// Rehace el último paso deshecho (RF-11, RF-13, RF-14). Devuelve el estado posterior a ese
    /// paso (RF-36). `nil` si no hay pasos que rehacer (RF-16).
    public static func redo(_ history: NoteUndoHistory) -> NoteUndoResult? {
        var history = history
        guard let step = history.redoSteps.popLast() else { return nil }
        history.openStep = nil
        history.undoSteps.append(step)
        return NoteUndoResult(history: history, snapshot: step.after)
    }

    // MARK: - Privado

    /// Une el cambio al paso abierto si es del mismo tipo y campo; si no, empieza uno nuevo.
    private static func append(
        _ kind: NoteUndoHistory.OpenStep,
        before: NoteEditSnapshot,
        after: NoteEditSnapshot,
        to history: NoteUndoHistory
    ) -> NoteUndoHistory {
        var history = history
        if history.openStep == kind, let last = history.undoSteps.indices.last {
            history.undoSteps[last].after = after
            history.redoSteps = []
            return history
        }
        history = push(NoteUndoHistory.Step(before: before, after: after), to: history)
        history.openStep = kind
        return history
    }

    /// Añade un paso nuevo: vacía la pila de rehacer (RF-15) y descarta el más antiguo si se
    /// pasa del límite (RF-46).
    private static func push(_ step: NoteUndoHistory.Step, to history: NoteUndoHistory) -> NoteUndoHistory {
        var history = history
        history.undoSteps.append(step)
        history.redoSteps = []
        if history.undoSteps.count > NoteUndoHistory.limit {
            history.undoSteps.removeFirst(history.undoSteps.count - NoteUndoHistory.limit)
        }
        return history
    }
}
