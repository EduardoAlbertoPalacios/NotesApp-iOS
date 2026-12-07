import Foundation
import Testing

@testable import Domain

/// Reglas del historial de deshacer y rehacer (spec 008, plan D-1 a D-4, D-6).
struct NoteUndoTests {
    // MARK: - Agrupar la escritura

    @Test(
        "given Hola mundo typed char by char when undoing then there are two steps and the first leaves Hola (CL-1, RF-28)"
    )
    func holaMundoIsTwoSteps() throws {
        var editor = UndoEditor()
        try editor.type("Hola mundo")

        editor.undo()
        #expect(editor.text == "Hola ")
        editor.undo()
        #expect(editor.text == "")
        #expect(editor.history.canUndo == false)
    }

    @Test("given a long word typed without spaces when undoing then the whole word is one step (RF-26, CL-13)")
    func typingInSameFieldMerges() throws {
        var editor = UndoEditor()
        try editor.type("supercalifragilístico")

        editor.undo()

        #expect(editor.text == "")
        #expect(editor.history.canUndo == false)
    }

    @Test("given text typed with a newline when undoing then the newline closes the step including it (RF-29)")
    func newlineClosesStepIncludingIt() throws {
        var editor = UndoEditor()
        try editor.type("uno\ndos")

        editor.undo()
        #expect(editor.text == "uno\n")
        editor.undo()
        #expect(editor.text == "")
    }

    @Test("given several characters deleted in a row when undoing then they come back in one step (RF-27)")
    func deletingMerges() throws {
        var editor = UndoEditor()
        try editor.type("Hola mundo")
        try editor.deleteBackward(3)

        editor.undo()
        #expect(editor.text == "Hola mundo")
        editor.undo()
        #expect(editor.text == "Hola ")
    }

    @Test("given typing then deleting then typing when undoing then each switch started a new step (RF-31)")
    func switchingTypingAndDeletingStartsNewSteps() throws {
        var editor = UndoEditor()
        try editor.type("abc")
        try editor.deleteBackward()
        try editor.type("d")

        editor.undo()
        #expect(editor.text == "ab")
        editor.undo()
        #expect(editor.text == "abc")
        editor.undo()
        #expect(editor.text == "")
        #expect(editor.history.canUndo == false)
    }

    @Test("given typing in the title and then in the content when undoing then each field is its own step")
    func differentFieldStartsNewStep() throws {
        var editor = UndoEditor()
        try editor.type("Comp", in: .title)
        try editor.type("Leche", in: .content)

        editor.undo()
        #expect(editor.title == "Comp")
        #expect(editor.text == "")
        editor.undo()
        #expect(editor.title == "")
        #expect(editor.history.canUndo == false)
    }

    @Test("given deleting in the title and then in the content when undoing then each field is its own step")
    func deletingInDifferentFieldStartsNewStep() throws {
        var editor = UndoEditor()
        try editor.type("Compras", in: .title)
        try editor.type("Leche", in: .content)
        editor.history = NoteUndo.close(editor.history)
        try editor.deleteBackward(2, in: .title)
        try editor.deleteBackward(2, in: .content)

        editor.undo()
        #expect(editor.title == "Compr")
        #expect(editor.text == "Leche")
        editor.undo()
        #expect(editor.title == "Compras")
    }

    // MARK: - Cerrar desde fuera

    @Test(
        "given a word typed with a close in the middle when undoing then each part is its own step (RF-30, RF-32, CL-2)"
    )
    func closeStartsNewStep() throws {
        var editor = UndoEditor()
        try editor.type("pala")
        editor.history = NoteUndo.close(editor.history)
        try editor.type("bra")

        editor.undo()
        #expect(editor.text == "pala")
        editor.undo()
        #expect(editor.text == "")
    }

    @Test("given a closed history when closing again then nothing else changes")
    func closeKeepsSteps() throws {
        var editor = UndoEditor()
        try editor.type("Hola")

        let closed = NoteUndo.close(NoteUndo.close(editor.history))

        #expect(closed.canUndo)
        #expect(closed.canRedo == false)
        #expect(NoteUndo.undo(closed)?.snapshot.content == NoteContent(text: "", lineKinds: []))
    }

    // MARK: - Pegar, cortar y sustituir una selección

    @Test("given text pasted between typing when undoing then the paste is its own step (RF-20)")
    func pasteIsItsOwnStep() throws {
        var editor = UndoEditor()
        try editor.type("ab")
        try editor.paste("XYZ")
        try editor.type("cd")

        editor.undo()
        #expect(editor.text == "abXYZ")
        editor.undo()
        #expect(editor.text == "ab")
        editor.undo()
        #expect(editor.text == "")
    }

    @Test("given text cut and then a backspace when undoing then the cut is its own step (RF-20)")
    func cutIsItsOwnStep() throws {
        var editor = UndoEditor()
        try editor.type("Hola mundo")
        editor.select(5..<10)
        try editor.cut()
        try editor.deleteBackward()

        editor.undo()
        #expect(editor.text == "Hola ")
        editor.undo()
        #expect(editor.text == "Hola mundo")
        editor.undo()
        #expect(editor.text == "Hola ")
    }

    @Test("given text pasted in the title when undoing then the title goes back in one step (RF-20)")
    func pasteInTitle() throws {
        var editor = UndoEditor()
        try editor.type("Ideas", in: .title)
        try editor.paste(" nuevas", in: .title)

        editor.undo()

        #expect(editor.title == "Ideas")
    }

    @Test(
        "given a selection replaced by typing when undoing then the replacement is one step apart from the open one (D-3)"
    )
    func typingOverSelectionStartsTypingStep() throws {
        var editor = UndoEditor()
        try editor.type("Hola mundo")
        editor.select(5..<10)
        try editor.type("gente")

        #expect(editor.text == "Hola gente")
        editor.undo()
        #expect(editor.text == "Hola mundo")
        editor.undo()
        #expect(editor.text == "Hola ")
        editor.undo()
        #expect(editor.text == "")
    }

    // MARK: - Pasos propios

    @Test("given typing then a task toggle then typing when undoing then the toggle is its own step (RF-22, RF-33)")
    func standaloneClosesOpenStep() throws {
        var editor = UndoEditor()
        try editor.type("Leche")
        editor.toggleTask(line: 0)
        try editor.type("s")

        editor.undo()
        #expect(editor.text == "Leche")
        #expect(editor.lineKinds == [.pending])
        editor.undo()
        #expect(editor.text == "Leche")
        #expect(editor.lineKinds == [.text])
        editor.undo()
        #expect(editor.text == "")
    }

    @Test("given two standalone changes in a row when undoing then each is its own step (RF-21, RF-23)")
    func consecutiveStandaloneStepsDoNotMerge() throws {
        var editor = UndoEditor()
        try editor.type("Leche")
        editor.toggleTask(line: 0)
        editor.toggleTask(line: 0)

        editor.undo()
        #expect(editor.lineKinds == [.pending])
        editor.undo()
        #expect(editor.lineKinds == [.text])
    }

    // MARK: - Deshacer y rehacer

    @Test(
        "given a standalone step when undoing and redoing then returns its before and after snapshots (RF-35 to RF-38, RF-40, RF-41)"
    )
    func undoAndRedoReturnSnapshots() throws {
        let before = NoteEditSnapshot(
            title: "Compras",
            content: .lines((.styled(("Leche", .bold), (" entera", [])), .pending), ("Pan", .text)),
            cursor: .content(0..<5))
        let after = NoteEditSnapshot(
            title: "Compras hoy",
            content: .lines((.styled(("Leche", .underline)), .done), ("Pan", .pending)),
            cursor: .title(11..<11))
        let history = NoteUndo.recordStandalone(before: before, after: after, in: NoteUndoHistory())

        let undone = try #require(NoteUndo.undo(history))
        let redone = try #require(NoteUndo.redo(undone.history))

        #expect(undone.snapshot == before)
        #expect(redone.snapshot == after)
    }

    @Test(
        "given typed text when undoing and redoing then the cursor goes to where it was before and after the step (RF-40, RF-41)"
    )
    func undoRestoresCursor() throws {
        var editor = UndoEditor()
        editor.select(0..<0, in: .title)
        try editor.type("Hola", in: .title)

        editor.undo()
        #expect(editor.cursor == .title(0..<0))
        editor.redo()
        #expect(editor.cursor == .title(4..<4))
    }

    @Test(
        "given three steps when undoing three times and redoing three times then goes back in reverse order and forward in order (RF-14, RF-39)"
    )
    func multipleUndosAndRedosInOrder() throws {
        let snapshots = (0...3).map { snapshot("paso \($0)") }
        var history = NoteUndoHistory()
        for index in 1...3 {
            history = NoteUndo.recordStandalone(before: snapshots[index - 1], after: snapshots[index], in: history)
        }

        var undone: [NoteEditSnapshot] = []
        for _ in 1...3 {
            let result = try #require(NoteUndo.undo(history))
            undone.append(result.snapshot)
            history = result.history
        }
        var redone: [NoteEditSnapshot] = []
        for _ in 1...3 {
            let result = try #require(NoteUndo.redo(history))
            redone.append(result.snapshot)
            history = result.history
        }

        #expect(undone == [snapshots[2], snapshots[1], snapshots[0]])
        #expect(redone == [snapshots[1], snapshots[2], snapshots[3]])
        #expect(NoteUndo.redo(history) == nil)
    }

    @Test("given an open typing step when undoing then it is closed and undone whole (RF-34, CL-22)")
    func undoWithOpenStepUndoesItWhole() throws {
        var editor = UndoEditor()
        try editor.type("Hola mundo")
        try editor.type("!!")

        editor.undo()
        #expect(editor.text == "Hola ")
        try editor.type("x")
        editor.undo()
        #expect(editor.text == "Hola ")
    }

    @Test("given undone steps when a new step is recorded then redo is emptied (RF-15, CL-19)")
    func newStepAfterUndoEmptiesRedo() throws {
        var editor = UndoEditor()
        try editor.type("uno dos ")
        editor.undo()
        editor.undo()
        editor.redo()
        #expect(editor.history.canRedo)

        try editor.type("x")

        #expect(editor.history.canRedo == false)
        #expect(NoteUndo.redo(editor.history) == nil)
    }

    @Test("given undone steps when a standalone step is recorded then redo is emptied (RF-15)")
    func standaloneAfterUndoEmptiesRedo() throws {
        var editor = UndoEditor()
        try editor.type("Leche")
        editor.undo()

        editor.toggleTask(line: 0)

        #expect(editor.history.canRedo == false)
    }

    @Test("given an empty history when undoing or redoing then returns nil (RF-8, RF-16)")
    func emptyHistoryReturnsNil() {
        let history = NoteUndoHistory()

        #expect(history.canUndo == false)
        #expect(history.canRedo == false)
        #expect(NoteUndo.undo(history) == nil)
        #expect(NoteUndo.redo(history) == nil)
    }

    @Test("given one step when undoing and redoing then canUndo and canRedo follow the stacks")
    func canUndoAndCanRedo() throws {
        var editor = UndoEditor()
        try editor.type("Hola")
        #expect(editor.history.canUndo)
        #expect(editor.history.canRedo == false)

        editor.undo()
        #expect(editor.history.canUndo == false)
        #expect(editor.history.canRedo)

        editor.redo()
        #expect(editor.history.canUndo)
        #expect(editor.history.canRedo == false)
    }

    // MARK: - Límite

    @Test("given 101 steps when undoing 101 times then only the 100 most recent are undone (RF-46, CL-16)")
    func historyKeepsTheLast100Steps() throws {
        let snapshots = (0...101).map { snapshot("paso \($0)") }
        var history = NoteUndoHistory()
        for index in 1...101 {
            history = NoteUndo.recordStandalone(before: snapshots[index - 1], after: snapshots[index], in: history)
        }

        var last: NoteEditSnapshot?
        for _ in 1...NoteUndoHistory.limit {
            let result = try #require(NoteUndo.undo(history))
            last = result.snapshot
            history = result.history
        }

        #expect(NoteUndoHistory.limit == 100)
        #expect(last == snapshots[1])
        #expect(history.canUndo == false)
        #expect(NoteUndo.undo(history) == nil)
    }

    // MARK: - Ayudas

    private func snapshot(_ title: String) -> NoteEditSnapshot {
        NoteEditSnapshot(title: title, content: .lines((NoteText(title), .text)), cursor: .title(0..<0))
    }
}

/// Simula el editor: aplica cada pulsación como lo haría el campo de texto, deduce el cambio con
/// `NoteChecklist.change` y lo registra en el historial con `NoteUndo`.
private struct UndoEditor {
    var title = ""
    var text = ""
    var lineKinds: [NoteLineKind] = []
    var cursor: NoteEditCursor?
    var history = NoteUndoHistory()

    var snapshot: NoteEditSnapshot {
        NoteEditSnapshot(
            title: title, content: NoteContent(text: NoteText(text), lineKinds: lineKinds), cursor: cursor)
    }

    /// Pone el cursor o la selección sin cerrar el paso: cerrar es cosa del ViewModel.
    mutating func select(_ range: Range<Int>, in field: NoteEditField = .content) {
        cursor = field == .title ? .title(range) : .content(range)
    }

    /// Escribe carácter a carácter; el primero sustituye la selección, si la hay.
    mutating func type(_ string: String, in field: NoteEditField = .content) throws {
        for character in string {
            try replace(selection(in: field), in: field, with: String(character), origin: .keyboard)
        }
    }

    mutating func deleteBackward(_ count: Int = 1, in field: NoteEditField = .content) throws {
        for _ in 0..<count {
            let selection = selection(in: field)
            let range = selection.isEmpty ? (selection.lowerBound - 1)..<selection.lowerBound : selection
            try replace(range, in: field, with: "", origin: .keyboard)
        }
    }

    mutating func paste(_ string: String, in field: NoteEditField = .content) throws {
        try replace(selection(in: field), in: field, with: string, origin: .pasteboard)
    }

    mutating func cut(in field: NoteEditField = .content) throws {
        try replace(selection(in: field), in: field, with: "", origin: .pasteboard)
    }

    /// Como la casilla o el botón "Lista de tareas": un paso propio.
    mutating func toggleTask(line: Int) {
        let before = snapshot
        var kinds = before.content.lineKinds
        kinds[line] = kinds[line].isTask ? .text : .pending
        lineKinds = kinds
        history = NoteUndo.recordStandalone(before: before, after: snapshot, in: history)
    }

    mutating func undo() {
        guard let result = NoteUndo.undo(history) else {
            Issue.record("No había pasos que deshacer")
            return
        }
        apply(result)
    }

    mutating func redo() {
        guard let result = NoteUndo.redo(history) else {
            Issue.record("No había pasos que rehacer")
            return
        }
        apply(result)
    }

    private mutating func apply(_ result: NoteUndoResult) {
        history = result.history
        title = result.snapshot.title
        text = result.snapshot.content.text.plainText
        lineKinds = result.snapshot.content.lineKinds
        cursor = result.snapshot.cursor
    }

    /// La selección del campo, o el final del campo si el cursor está en otro.
    private func selection(in field: NoteEditField) -> Range<Int> {
        switch (field, cursor) {
        case (.title, .title(let range)?), (.content, .content(let range)?):
            return range
        case (.title, _):
            return title.utf16.count..<title.utf16.count
        case (.content, _):
            return text.utf16.count..<text.utf16.count
        }
    }

    private mutating func replace(
        _ range: Range<Int>, in field: NoteEditField, with string: String, origin: NoteEditOrigin
    ) throws {
        let before = snapshot
        let old = field == .title ? title : text
        let new = (old as NSString).replacingCharacters(
            in: NSRange(location: range.lowerBound, length: range.count), with: string)
        if field == .title { title = new } else { text = new }
        let caret = range.lowerBound + string.utf16.count
        select(caret..<caret, in: field)
        let change = try #require(NoteChecklist.change(from: old, to: new, cursor: caret))
        history = NoteUndo.recordTextChange(
            in: field, change: change, inserted: string, origin: origin, before: before, after: snapshot,
            in: history)
    }
}
