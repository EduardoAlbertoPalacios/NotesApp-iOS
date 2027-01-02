import Testing

@testable import Domain

/// Reglas de las listas de tareas (spec 007, plan D-5, D-6, D-7).
struct NoteChecklistTests {
    // MARK: - toggleTasks (botón "Lista de tareas")

    @Test("given cursor in a text line when toggling tasks then that line becomes a pending task (RF-5)")
    func cursorInTextLineBecomesPendingTask() {
        let content = NoteContent.lines(("uno", .text), ("dos", .text))

        let result = NoteChecklist.toggleTasks(in: 5..<5, of: content)

        #expect(result == .lines(("uno", .text), ("dos", .pending)))
    }

    @Test("given cursor at the end of a line before its newline when toggling tasks then converts that line")
    func cursorAtLineEnd() {
        let content = NoteContent.lines(("uno", .text), ("dos", .text))

        let result = NoteChecklist.toggleTasks(in: 3..<3, of: content)

        #expect(result.lineKinds == [.pending, .text])
    }

    @Test("given cursor in a completed task when toggling tasks then that line becomes text (RF-6, RF-12)")
    func cursorInTaskBecomesText() {
        let content = NoteContent.lines(("uno", .text), ("dos", .done))

        let result = NoteChecklist.toggleTasks(in: 5..<5, of: content)

        #expect(result == .lines(("uno", .text), ("dos", .text)))
    }

    @Test(
        "given selection over text lines and tasks when toggling tasks then text lines become pending and tasks keep their state (RF-7, RF-8)"
    )
    func mixedSelectionKeepsTaskStates() {
        let content = NoteContent.lines(("a", .done), ("b", .text), ("c", .pending), ("d", .text))

        let result = NoteChecklist.toggleTasks(in: 0..<5, of: content)

        #expect(result.lineKinds == [.done, .pending, .pending, .text])
    }

    @Test(
        "given selection over completed and pending tasks when toggling tasks then all become text and lose their state (RF-9, RF-12)"
    )
    func allTasksBecomeText() {
        let content = NoteContent.lines(("a", .done), ("b", .pending), ("c", .done))

        let result = NoteChecklist.toggleTasks(in: 0..<3, of: content)

        #expect(result.lineKinds == [.text, .text, .done])
    }

    @Test(
        "given selection ending exactly at the start of the next line when toggling tasks then that line is not covered"
    )
    func selectionEndingAtNextLineStart() {
        let content = NoteContent.lines(("ab", .text), ("cd", .text))

        let result = NoteChecklist.toggleTasks(in: 0..<3, of: content)

        #expect(result.lineKinds == [.pending, .text])
    }

    @Test("given selection starting and ending in the middle of lines when toggling tasks then both lines are covered")
    func selectionInMiddleOfLines() {
        let content = NoteContent.lines(("ab", .text), ("cd", .text), ("ef", .text))

        let result = NoteChecklist.toggleTasks(in: 1..<4, of: content)

        #expect(result.lineKinds == [.pending, .pending, .text])
    }

    @Test("given formatted lines when toggled to tasks and back then text and format are unchanged (RF-10, RF-11)")
    func toggleKeepsTextAndFormat() {
        let first = NoteText.styled(("Le", .bold), ("che", [.underline, .strikethrough]))
        let second = NoteText.styled(("Pan", .strikethrough))
        let content = NoteContent.lines((first, .text), (second, .text))

        let tasks = NoteChecklist.toggleTasks(in: 0..<content.text.length, of: content)
        let back = NoteChecklist.toggleTasks(in: 0..<content.text.length, of: tasks)

        #expect(tasks.text == content.text)
        #expect(tasks.blocks == [.task(NoteTask(text: first)), .task(NoteTask(text: second))])
        #expect(back == content)
    }

    @Test("given empty content when toggling tasks then the only line becomes an empty pending task")
    func emptyContentBecomesEmptyTask() {
        let result = NoteChecklist.toggleTasks(in: 0..<0, of: NoteContent(blocks: []))

        #expect(result.lineKinds == [.pending])
        #expect(result.blocks == [.task(NoteTask(text: ""))])
    }

    // MARK: - toggleDone (casillas)

    @Test(
        "given pending task when toggling done then it becomes completed and other lines keep their state (RF-23, RF-27)"
    )
    func pendingBecomesDone() {
        let content = NoteContent.lines(("Leche", .pending), ("Pan", .done))

        let result = NoteChecklist.toggleDone(line: 0, of: content)

        #expect(result == .lines(("Leche", .done), ("Pan", .done)))
    }

    @Test("given completed task when toggling done then it becomes pending (RF-24)")
    func doneBecomesPending() {
        let content = NoteContent.lines(("Leche", .pending), ("Pan", .done))

        let result = NoteChecklist.toggleDone(line: 1, of: content)

        #expect(result == .lines(("Leche", .pending), ("Pan", .pending)))
    }

    @Test("given task with bold and user strikethrough when marking and unmarking then its format is unchanged (RF-31)")
    func toggleDoneKeepsFormat() {
        let text = NoteText.styled(("Leche", [.bold, .strikethrough]), (" de avena", .bold))
        let content = NoteContent.lines((text, .pending))

        let done = NoteChecklist.toggleDone(line: 0, of: content)
        let pending = NoteChecklist.toggleDone(line: 0, of: done)

        #expect(done.text == text)
        #expect(pending == content)
    }

    @Test("given a text line when toggling done then the content is unchanged")
    func toggleDoneOnTextLine() {
        let content = NoteContent.lines(("Leche", .pending), ("Nota", .text))

        #expect(NoteChecklist.toggleDone(line: 1, of: content) == content)
    }

    @Test("given a line index out of range when toggling done then the content is unchanged")
    func toggleDoneOutOfRange() {
        let content = NoteContent.lines(("Leche", .pending))

        #expect(NoteChecklist.toggleDone(line: 3, of: content) == content)
    }

    // MARK: - applyEdit: Intro (RF-14 a RF-16)

    @Test(
        "given cursor at the end of a completed task when pressing Enter then adds an empty pending task below and keeps the original done (RF-14)"
    )
    func enterAtEndOfTask() {
        let content = NoteContent.lines(("Leche", .done), ("Pan", .text))

        let edit = NoteChecklist.applyEdit(replacing: 5..<5, with: "\n", in: content)

        #expect(edit.content == .lines(("Leche", .done), ("", .pending), ("Pan", .text)))
        #expect(edit.cursor == 6)
    }

    @Test(
        "given cursor in the middle of a completed formatted task when pressing Enter then the right-hand text moves to a new pending task with its format (RF-14, RF-15)"
    )
    func enterInMiddleOfTask() {
        let content = NoteContent.lines((.styled(("Leche ", []), ("de avena", .bold)), .done))

        let edit = NoteChecklist.applyEdit(replacing: 6..<6, with: "\n", in: content)

        #expect(edit.content == .lines(("Leche ", .done), (.styled(("de avena", .bold)), .pending)))
        #expect(edit.cursor == 7)
    }

    // RF-14, caso límite decidido con el usuario el 2026-12-04: la tarea conserva su estado.
    @Test(
        "given cursor at the start of a completed formatted task when pressing Enter then inserts an empty pending task above and the task stays completed with its text and format (RF-14, RF-15)"
    )
    func enterAtStartOfCompletedTask() {
        let text = NoteText.styled(("Pan", .bold), (" integral", .strikethrough))
        let content = NoteContent.lines(("Leche", .text), (text, .done), ("Fin", .pending))

        let edit = NoteChecklist.applyEdit(replacing: 6..<6, with: "\n", in: content)

        #expect(edit.content == .lines(("Leche", .text), ("", .pending), (text, .done), ("Fin", .pending)))
        #expect(edit.cursor == 7)
    }

    @Test(
        "given cursor at the start of a pending task with text when pressing Enter then inserts an empty pending task above and both are pending (RF-14)"
    )
    func enterAtStartOfPendingTask() {
        let content = NoteContent.lines(("Pan", .pending))

        let edit = NoteChecklist.applyEdit(replacing: 0..<0, with: "\n", in: content)

        #expect(edit.content == .lines(("", .pending), ("Pan", .pending)))
        #expect(edit.cursor == 1)
    }

    @Test(
        "given cursor at the start of an empty completed task when pressing Enter then it becomes text without a new line (RF-16)"
    )
    func enterAtStartOfEmptyCompletedTask() {
        let content = NoteContent.lines(("Leche", .pending), ("", .done), ("Pan", .pending))

        let edit = NoteChecklist.applyEdit(replacing: 6..<6, with: "\n", in: content)

        #expect(edit.content == .lines(("Leche", .pending), ("", .text), ("Pan", .pending)))
        #expect(edit.cursor == 6)
    }

    @Test(
        "given selection at the start of a completed task when replacing it with Enter then follows the general rule and the new line is pending"
    )
    func enterReplacingSelectionAtTaskStart() {
        let content = NoteContent.lines(("Pan", .done))

        let edit = NoteChecklist.applyEdit(replacing: 0..<1, with: "\n", in: content)

        #expect(edit.content == .lines(("", .done), ("an", .pending)))
        #expect(edit.cursor == 1)
    }

    @Test(
        "given cursor in an empty task when pressing Enter then it becomes text without a new line and the cursor stays (RF-16)"
    )
    func enterInEmptyTask() {
        let content = NoteContent.lines(("Leche", .pending), ("", .pending))

        let edit = NoteChecklist.applyEdit(replacing: 6..<6, with: "\n", in: content)

        #expect(edit.content == .lines(("Leche", .pending), ("", .text)))
        #expect(edit.cursor == 6)
    }

    @Test(
        "given an empty task in the middle of a list when pressing Enter in it then the following tasks stay tasks (RF-16)"
    )
    func enterInEmptyTaskInMiddleOfList() {
        let content = NoteContent.lines(("a", .pending), ("", .done), ("b", .pending))

        let edit = NoteChecklist.applyEdit(replacing: 2..<2, with: "\n", in: content)

        #expect(edit.content == .lines(("a", .pending), ("", .text), ("b", .pending)))
        #expect(edit.cursor == 2)
    }

    @Test("given an empty text line when pressing Enter then adds a new text line")
    func enterInEmptyTextLine() {
        let content = NoteContent.lines(("a", .pending), ("", .text))

        let edit = NoteChecklist.applyEdit(replacing: 2..<2, with: "\n", in: content)

        #expect(edit.content == .lines(("a", .pending), ("", .text), ("", .text)))
        #expect(edit.cursor == 3)
    }

    // MARK: - applyEdit: escribir, borrar y pegar (RF-18 a RF-21)

    @Test(
        "given cursor in a completed task when typing a formatted character then the task keeps its state and the character its format (RF-19)"
    )
    func typingInTask() {
        let content = NoteContent.lines(("Le", .done))

        let edit = NoteChecklist.applyEdit(replacing: 2..<2, with: .styled(("c", .bold)), in: content)

        #expect(edit.content == .lines((.styled(("Le", []), ("c", .bold)), .done)))
        #expect(edit.cursor == 3)
    }

    @Test(
        "given text line after a completed task when deleting the newline between them then its text joins the task, which stays done (RF-18)"
    )
    func deletingNewlineMergesIntoTask() {
        let content = NoteContent.lines(("Leche", .done), (" entera", .text), ("Fin", .text))

        let edit = NoteChecklist.applyEdit(replacing: 5..<6, with: NoteText(), in: content)

        #expect(edit.content == .lines(("Leche entera", .done), ("Fin", .text)))
        #expect(edit.cursor == 5)
    }

    @Test(
        "given cursor in a completed task when pasting several lines then the first joins the task and the rest are pending tasks (RF-20)"
    )
    func pasteInTask() {
        let content = NoteContent.lines(("Compra", .done), ("Fin", .text))

        let edit = NoteChecklist.applyEdit(replacing: 6..<6, with: "s\nLeche\nPan", in: content)

        #expect(edit.content == .lines(("Compras", .done), ("Leche", .pending), ("Pan", .pending), ("Fin", .text)))
        #expect(edit.cursor == 17)
    }

    @Test("given cursor in a text line when pasting several lines then all of them are text (RF-21)")
    func pasteInText() {
        let content = NoteContent.lines(("Nota", .text), ("Leche", .done))

        let edit = NoteChecklist.applyEdit(replacing: 4..<4, with: ":\nuno\ndos", in: content)

        #expect(edit.content == .lines(("Nota:", .text), ("uno", .text), ("dos", .text), ("Leche", .done)))
        #expect(edit.cursor == 13)
    }

    @Test("given a selection from a text line to a task when deleting it then the remaining line is text")
    func deletingSelectionStartingInTextKeepsText() {
        let content = NoteContent.lines(("ab", .text), ("cd", .done), ("ef", .pending))

        let edit = NoteChecklist.applyEdit(replacing: 1..<7, with: NoteText(), in: content)

        #expect(edit.content == .lines(("af", .text)))
        #expect(edit.cursor == 1)
    }

    @Test(
        "given a selection from a completed task to a text line when deleting it then the remaining line is that completed task"
    )
    func deletingSelectionStartingInTaskKeepsTask() {
        let content = NoteContent.lines(("ab", .done), ("cd", .text), ("ef", .text))

        let edit = NoteChecklist.applyEdit(replacing: 1..<4, with: NoteText(), in: content)

        #expect(edit.content == .lines(("ad", .done), ("ef", .text)))
        #expect(edit.cursor == 1)
    }

    // MARK: - deleteBackward(atStartOf:) (RF-17, RF-18)

    @Test(
        "given cursor at the start of a completed task when deleting backward then it becomes text with its text (RF-17)"
    )
    func deleteBackwardAtTaskStart() {
        let content = NoteContent.lines(("Leche", .text), (.styled(("Pan", .bold)), .done))

        let edit = NoteChecklist.deleteBackward(atStartOf: 1, of: content)

        #expect(edit.content == .lines(("Leche", .text), (.styled(("Pan", .bold)), .text)))
        #expect(edit.cursor == 6)
    }

    @Test("given cursor at the start of a task in the first line when deleting backward then it becomes text (RF-17)")
    func deleteBackwardAtFirstTaskStart() {
        let content = NoteContent.lines(("Pan", .pending))

        let edit = NoteChecklist.deleteBackward(atStartOf: 0, of: content)

        #expect(edit.content == .lines(("Pan", .text)))
        #expect(edit.cursor == 0)
    }

    @Test(
        "given cursor at the start of a text line after a completed task when deleting backward then its text joins the task (RF-18)"
    )
    func deleteBackwardAtTextLineAfterTask() {
        let content = NoteContent.lines(("Leche", .done), (" entera", .text))

        let edit = NoteChecklist.deleteBackward(atStartOf: 1, of: content)

        #expect(edit.content == .lines(("Leche entera", .done)))
        #expect(edit.cursor == 5)
    }

    @Test(
        "given cursor at the start of a text line after another text line when deleting backward then both lines join")
    func deleteBackwardJoinsTextLines() {
        let content = NoteContent.lines(("uno", .text), ("dos", .text))

        let edit = NoteChecklist.deleteBackward(atStartOf: 1, of: content)

        #expect(edit.content == .lines(("unodos", .text)))
        #expect(edit.cursor == 3)
    }

    @Test("given cursor at the start of the first line being text when deleting backward then nothing changes")
    func deleteBackwardAtContentStart() {
        let content = NoteContent.lines(("Leche", .text), ("Pan", .pending))

        let edit = NoteChecklist.deleteBackward(atStartOf: 0, of: content)

        #expect(edit.content == content)
        #expect(edit.cursor == 0)
    }

    @Test("given a line index out of range when deleting backward then nothing changes")
    func deleteBackwardOutOfRange() {
        let content = NoteContent.lines(("Leche", .pending))

        let edit = NoteChecklist.deleteBackward(atStartOf: 4, of: content)

        #expect(edit.content == content)
    }

    // MARK: - change(from:to:cursor:) (plan D-7)

    @Test("given a character typed at the cursor when computing the change then replaces nothing and inserts it there")
    func changeTyping() throws {
        let change = try #require(NoteChecklist.change(from: "ab", to: "abc", cursor: 3))

        #expect(change == NoteTextChange(replaced: 2..<2, inserted: 2..<3))
    }

    @Test("given Enter typed right after another newline when computing the change then the edit ends at the cursor")
    func changeEnterAfterNewline() throws {
        let change = try #require(NoteChecklist.change(from: "a\n", to: "a\n\n", cursor: 2))

        #expect(change == NoteTextChange(replaced: 1..<1, inserted: 1..<2))
    }

    @Test(
        "given Enter at the end of a task followed by another line when computing the change then it lands in the task line"
    )
    func changeEnterAtEndOfTaskBeforeAnotherLine() throws {
        let old = "Leche\nPan"
        let new = "Leche\n\nPan"

        let change = try #require(NoteChecklist.change(from: old, to: new, cursor: 6))

        #expect(change == NoteTextChange(replaced: 5..<5, inserted: 5..<6))
        #expect(NoteContent(text: NoteText(old), lineKinds: []).line(at: change.replaced.lowerBound) == 0)
    }

    @Test("given a character deleted before the cursor when computing the change then replaces it with nothing")
    func changeDeletion() throws {
        let change = try #require(NoteChecklist.change(from: "abc", to: "ac", cursor: 1))

        #expect(change == NoteTextChange(replaced: 1..<2, inserted: 1..<1))
    }

    @Test("given an autocorrection before the cursor when computing the change then applying it gives the new text")
    func changeAutocorrection() throws {
        let old = "hola teh"
        let new = "hola the"

        let change = try #require(NoteChecklist.change(from: old, to: new, cursor: 8))

        #expect(change == NoteTextChange(replaced: 6..<8, inserted: 6..<8))
        #expect(apply(change, from: old, to: new) == new)
    }

    @Test("given an emoji typed at the cursor when computing the change then uses UTF-16 offsets")
    func changeEmoji() throws {
        let change = try #require(NoteChecklist.change(from: "a", to: "a😀", cursor: 3))

        #expect(change == NoteTextChange(replaced: 1..<1, inserted: 1..<3))
    }

    @Test("given identical texts when computing the change then returns nil")
    func changeIdentical() {
        #expect(NoteChecklist.change(from: "Leche\nPan", to: "Leche\nPan", cursor: 3) == nil)
    }

    // 😀 es D83D DE00; 😁, D83D DE01 (misma primera mitad); U+1FA00, D83E DE00 (misma segunda mitad).

    @Test("given an emoji replaced by one with the same first half when computing the change then covers both whole")
    func changeEmojiSharingLeadSurrogate() throws {
        let change = try #require(NoteChecklist.change(from: "😀", to: "😁", cursor: 2))

        #expect(change == NoteTextChange(replaced: 0..<2, inserted: 0..<2))
    }

    @Test(
        "given an emoji replaced by one with the same second half and the cursor before when computing the change then covers both whole"
    )
    func changeEmojiSharingTrailSurrogate() throws {
        let change = try #require(NoteChecklist.change(from: "😀", to: "\u{1FA00}", cursor: 0))

        #expect(change == NoteTextChange(replaced: 0..<2, inserted: 0..<2))
    }

    @Test(
        "given text around an emoji when it is replaced by a similar one then the change covers only the emoji",
        arguments: [("a😁b", 3), ("a\u{1FA00}b", 1)])
    func changeEmojiWithTextAround(new: String, cursor: Int) throws {
        let change = try #require(NoteChecklist.change(from: "a😀b", to: new, cursor: cursor))

        #expect(change == NoteTextChange(replaced: 1..<3, inserted: 1..<3))
    }

    @Test(
        "given two similar emojis together when one is deleted then the change covers only that emoji",
        arguments: [
            ("😀😁", "😁", 0, 0..<2), ("😀😁", "😀", 2, 2..<4),
            ("😀\u{1FA00}", "\u{1FA00}", 0, 0..<2), ("😀\u{1FA00}", "😀", 2, 2..<4),
        ])
    func changeDeletingOneOfTwoSimilarEmojis(old: String, new: String, cursor: Int, deleted: Range<Int>) throws {
        let change = try #require(NoteChecklist.change(from: old, to: new, cursor: cursor))

        #expect(change.replaced == deleted)
        #expect(change.inserted.isEmpty)
    }

    @Test("given a family emoji when its last member changes then the change covers that member whole")
    func changeComposedEmoji() throws {
        let change = try #require(NoteChecklist.change(from: "👨‍👩‍👧", to: "👨‍👩‍👦", cursor: 8))

        #expect(change == NoteTextChange(replaced: 6..<8, inserted: 6..<8))
    }

    @Test(
        "given similar emojis and any cursor when applying the change to the old text then gives the new one without splitting a surrogate pair",
        arguments: [
            ("😀", "😁"), ("😀", "\u{1FA00}"), ("a😀b", "a😁b"), ("a😀b", "a\u{1FA00}b"),
            ("😀😁", "😁"), ("😀😁", "😀"), ("😀\u{1FA00}", "\u{1FA00}"), ("😀\u{1FA00}", "😀"),
            ("😀", "😀😁"), ("😀", "\u{1FA00}😀"), ("👨‍👩‍👧", "👨‍👩‍👦"), ("😀\nLeche", "😁\nPan"),
        ])
    func changeNeverSplitsSurrogatePairs(old: String, new: String) throws {
        for cursor in 0...new.utf16.count {
            let change = try #require(NoteChecklist.change(from: old, to: new, cursor: cursor))

            #expect(apply(change, from: old, to: new) == new, "cursor \(cursor)")
            #expect(!splitsSurrogatePair(change.replaced, in: old), "cursor \(cursor): \(change)")
            #expect(!splitsSurrogatePair(change.inserted, in: new), "cursor \(cursor): \(change)")
        }
    }

    /// Si algún extremo de `range` cae entre las dos mitades de un par sustituto de `text`.
    private func splitsSurrogatePair(_ range: Range<Int>, in text: String) -> Bool {
        let units = Array(text.utf16)
        return [range.lowerBound, range.upperBound].contains { offset in
            offset > 0 && offset < units.count
                && UTF16.isLeadSurrogate(units[offset - 1]) && UTF16.isTrailSurrogate(units[offset])
        }
    }

    /// Sustituye en `old` el rango cambiado por lo insertado en `new`.
    private func apply(_ change: NoteTextChange, from old: String, to new: String) -> String {
        let old = Array(old.utf16)
        let new = Array(new.utf16)
        let units =
            old[..<change.replaced.lowerBound] + new[change.inserted] + old[change.replaced.upperBound...]
        return String(decoding: Array(units), as: UTF16.self)
    }
}
