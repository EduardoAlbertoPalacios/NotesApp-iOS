import Common
import Domain
import Foundation
import Observation

/// Editor de una nota nueva o existente (spec 002). Guarda solo tras `autosaveDelay` sin cambios
/// y al volver; las reglas de qué se guarda viven en `SaveNoteUseCase`.
@MainActor
@Observable
final class NoteEditorViewModel {
    /// Espera sin cambios antes del guardado automático (RF-21).
    static let autosaveDelay: Duration = .seconds(1)

    private(set) var state: NoteEditorState

    @ObservationIgnored private var effectContinuation: AsyncStream<NoteEditorEffect>.Continuation?
    @ObservationIgnored private let noteID: UUID
    @ObservationIgnored private let isNew: Bool
    /// Última versión guardada; `nil` si la nota nunca se guardó (o se eliminó por quedar vacía).
    @ObservationIgnored private var lastSaved: Note?
    @ObservationIgnored private var hasUnsavedChanges = false
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private var isLeaving = false
    @ObservationIgnored private var isDeleting = false

    private let saveNote: SaveNoteUseCase
    private let deleteNote: DeleteNoteUseCase
    private let clock: any Clock<Duration>

    init(
        destination: NoteEditorTarget,
        saveNote: SaveNoteUseCase,
        deleteNote: DeleteNoteUseCase,
        getDefaultNoteColor: GetDefaultNoteColorUseCase,
        clock: any Clock<Duration>,
        dateProvider: any DateProvider
    ) {
        self.saveNote = saveNote
        self.deleteNote = deleteNote
        self.clock = clock
        // El predeterminado solo se usa en una nota nueva (spec 005, RF-50, D-7).
        state = .initial(for: destination, now: dateProvider.now(), defaultColor: getDefaultNoteColor())
        switch destination {
        case .newNote:
            noteID = UUID()
            isNew = true
            lastSaved = nil
        case .note(let note):
            noteID = note.id
            isNew = false
            lastSaved = note
        }
    }

    /// Crea un stream nuevo por suscripción (ver `CLAUDE.md`).
    func effects() -> AsyncStream<NoteEditorEffect> {
        effectContinuation?.finish()
        let (stream, continuation) = AsyncStream.makeStream(of: NoteEditorEffect.self)
        effectContinuation = continuation
        return stream
    }

    func send(_ intent: NoteEditorIntent) {
        switch intent {
        case .titleChanged(let title):
            guard title != state.title else { return }
            state.title = title
            contentChanged()
        case .contentChanged(let plainText, let selection):
            applyTextChange(plainText: plainText, selection: selection)
        case .selectionChanged(let range):
            guard state.focusedField == .content, state.selection != range else { return }
            state.selection = range
            // Mover el cursor toma los formatos del carácter anterior (RF-16, RF-17); seleccionar,
            // los del primer carácter seleccionado, para lo que se escriba encima (RF-38).
            state.typingStyles = NoteFormatting.typingStyles(replacing: range, of: state.content.text)
        case .checklistButtonTapped:
            guard state.isChecklistButtonEnabled else { return }
            let selection = state.selection ?? 0..<0
            setContent(NoteChecklist.toggleTasks(in: selection, of: state.content))
        case .taskCheckboxTapped(let line):
            // No toca la selección ni el foco (spec 007, RF-25, RF-26).
            setContent(NoteChecklist.toggleDone(line: line, of: state.content))
        case .deleteBackwardAtLineStart(let line):
            let edit = NoteChecklist.deleteBackward(atStartOf: line, of: state.content)
            if state.focusedField == .content {
                let cursor = edit.cursor..<edit.cursor
                state.selection = cursor
                state.typingStyles = NoteFormatting.typingStyles(replacing: cursor, of: edit.content.text)
            }
            setContent(edit.content)
        case .fieldFocused(let field):
            guard state.focusedField != field else { return }
            setFocus(field)
        case .fieldUnfocused(let field):
            guard state.focusedField == field else { return }
            setFocus(nil)
        case .formatButtonTapped:
            guard state.isFormatButtonEnabled else { return }
            state.isFormatMenuPresented = true
        case .formatMenuDismissed:
            state.isFormatMenuPresented = false
        case .formatOptionTapped(let style):
            state.isFormatMenuPresented = false
            applyFormat(style)
        case .categoryTapped(let category):
            // Tocar la categoría ya elegida no la quita (propuesta aprobada en el plan 002).
            guard state.category != category else { return }
            state.category = category
            contentChanged()
        case .pinTapped:
            state.isPinned.toggle()
            contentChanged()
        case .backTapped:
            guard !isLeaving, !isDeleting else { return }
            isLeaving = true
            Task { await leave() }
        case .deleteTapped:
            guard !isLeaving, !isDeleting else { return }
            isDeleting = true
            Task { await delete() }
        case .deleteErrorDismissed:
            state.isDeleteErrorPresented = false
        case .discardConfirmed:
            state.isDiscardDialogPresented = false
            pendingSave?.cancel()
            emit(.close)
        case .keepEditingTapped:
            state.isDiscardDialogPresented = false
        case .colorButtonTapped:
            // Se abre marcando el color vigente, también al reabrir tras cerrar sin aplicar (RF-29, RF-41).
            state.colorSheet = NoteColorSheetState(selected: state.color)
        case .colorOptionTapped(let color):
            state.colorSheet?.selected = color
        case .colorSheetDismissed:
            state.colorSheet = nil
        case .applyColorTapped:
            guard let sheet = state.colorSheet else { return }
            state.colorSheet = nil
            // El mismo color no es un cambio: no se programa guardado (D-10).
            guard sheet.selected != state.color else { return }
            state.color = sheet.selected
            contentChanged()
        }
    }

    // MARK: - Formato

    /// La selección y los formatos activos son del campo que tenía el cursor: se reinician.
    private func setFocus(_ field: NoteEditorField?) {
        state.focusedField = field
        state.selection = nil
        state.typingStyles = []
        // Sin cursor en el contenido, "Aa" se deshabilita y su menú no puede seguir abierto (RF-2, RF-3).
        if !state.isFormatButtonEnabled { state.isFormatMenuPresented = false }
    }

    /// Con selección, aplica o quita el formato y la mantiene (RF-9 a RF-12); sin selección,
    /// lo activa o desactiva para lo que se escriba, sin cambiar la nota (RF-13, RF-14, RF-27).
    /// Vale igual para el texto de las tareas (spec 007, RF-34).
    private func applyFormat(_ style: NoteTextStyles) {
        guard state.isFormatButtonEnabled else { return }
        guard let selection = state.selection, !selection.isEmpty else {
            state.typingStyles.formSymmetricDifference(style)
            return
        }
        let text = state.content.text
        let formatted = NoteFormatting.toggle(style, in: selection, of: text)
        guard formatted != text else { return }
        // Lo que se escriba encima toma el formato nuevo de la selección (RF-38).
        state.typingStyles = NoteFormatting.typingStyles(replacing: selection, of: formatted)
        setContent(NoteContent(text: formatted, lineKinds: state.content.lineKinds))
    }

    // MARK: - Contenido

    /// Aplica lo que cambió el campo de texto (plan 007, D-6, D-7): lo insertado lleva los
    /// formatos activos (spec 006, RF-15, RF-24) y `NoteChecklist` decide el tipo de cada línea.
    private func applyTextChange(plainText: String, selection: Range<Int>) {
        let old = state.content.text.plainText
        guard let change = NoteChecklist.change(from: old, to: plainText, cursor: selection.lowerBound) else {
            if state.focusedField == .content { state.selection = selection }
            return
        }
        let inserted = NoteText(plainText).subtext(change.inserted).plainText
        let replacement = NoteText(runs: [NoteTextRun(inserted, styles: state.typingStyles)])
        let edit = NoteChecklist.applyEdit(replacing: change.replaced, with: replacement, in: state.content)
        if state.focusedField == .content {
            // Si la regla no siguió al campo (RF-16), el cursor es el de la regla; si no, el del campo.
            state.selection = edit.content.text.plainText == plainText ? selection : edit.cursor..<edit.cursor
        }
        setContent(edit.content)
    }

    /// Cambia el contenido y programa el guardado si de verdad cambió.
    private func setContent(_ content: NoteContent) {
        guard content != state.content else { return }
        state.content = content
        contentChanged()
    }

    // MARK: - Guardado

    private func contentChanged() {
        hasUnsavedChanges = true
        // Tras un fallo, el mensaje sigue visible hasta que un guardado funcione (RF-38 a RF-40).
        if state.saveStatus != .failed {
            state.saveStatus = .idle
        }
        scheduleSave()
    }

    /// Reinicia la espera: varios cambios seguidos se guardan juntos (RF-21).
    private func scheduleSave() {
        pendingSave?.cancel()
        // Durante una eliminación no se guarda; si falla, `delete()` vuelve a programar el guardado.
        guard !isDeleting else { return }
        let clock = clock
        pendingSave = Task { [weak self] in
            // `try?` justificado: `Clock.sleep` no usa typed throws y solo falla al cancelarse
            // (llegó otro cambio o el usuario volvió), lo que se comprueba justo después.
            try? await clock.sleep(for: Self.autosaveDelay)
            guard !Task.isCancelled else { return }
            await self?.saveNow()
        }
    }

    /// Guarda lo pendiente. Devuelve `false` si el guardado falló.
    @discardableResult
    private func saveNow() async -> Bool {
        guard hasUnsavedChanges else { return true }
        let draft = currentDraft()
        let result: NoteSaveResult
        do {
            result = try await saveNote(draft, lastSaved: lastSaved)
        } catch {
            // `error` es `AppError` (typed throws): se muestra un mensaje sin detalles técnicos.
            state.saveStatus = .failed
            return false
        }
        switch result {
        case .saved(let note):
            lastSaved = note
            state.headerDate = note.updatedAt
        case .deleted:
            lastSaved = nil
        case .skipped:
            break
        }
        // Si el usuario escribió mientras se guardaba, quedan cambios para el siguiente guardado.
        hasUnsavedChanges = draft != currentDraft()
        state.saveStatus = (hasUnsavedChanges || lastSaved == nil || draft.isBlank) ? .idle : .saved
        return true
    }

    /// Eliminar desde el menú ⋯ (spec 003, RF-4, RF-8, RF-9, RF-27 a RF-29).
    private func delete() async {
        // Sin guardado automático pendiente ni en curso: si no, podría volver a crear la nota tras borrarla.
        await settlePendingSave()
        let result: NoteDeletionResult
        do {
            result = try await deleteNote(currentDraft(), lastSaved: lastSaved)
        } catch {
            // `error` es `AppError` (typed throws). La nota y lo escrito quedan intactos (RF-29).
            isDeleting = false
            state.isDeleteErrorPresented = true
            // Lo escrito sigue sin guardar: se vuelve a programar el guardado automático.
            if hasUnsavedChanges { scheduleSave() }
            return
        }
        // Tras eliminar, `isDeleting` sigue activo: la pantalla se cierra y ningún cambio
        // posterior debe programar un guardado que vuelva a crear la nota.
        switch result {
        case .deleted(let note):
            emit(.deleted(note))
        case .discarded:
            emit(.close)
        }
    }

    /// Cancela la espera del guardado automático y aguarda a que termine un guardado en curso.
    private func settlePendingSave() async {
        let waiting = pendingSave
        waiting?.cancel()
        await waiting?.value
        pendingSave = nil
    }

    /// Volver: guarda lo pendiente y cierra; si no se puede guardar, pregunta si descartar (RF-25, RF-42).
    private func leave() async {
        defer { isLeaving = false }
        // Si la espera ya terminó y está guardando, se aguarda a que acabe para no guardar dos veces a la vez.
        await settlePendingSave()
        if await saveNow() {
            emit(.close)
        } else {
            state.isDiscardDialogPresented = true
        }
    }

    private func currentDraft() -> NoteDraft {
        NoteDraft(
            id: noteID,
            isNew: isNew,
            title: state.title,
            blocks: state.content.blocks,
            color: state.color,
            category: state.category,
            isPinned: state.isPinned
        )
    }

    private func emit(_ effect: NoteEditorEffect) {
        effectContinuation?.yield(effect)
    }
}

extension NoteDraft {
    /// Sin título ni contenido escrito: lo que `SaveNoteUseCase` trata como nota vacía.
    fileprivate var isBlank: Bool {
        // Una tarea sin texto no es contenido (spec 007, RF-42), igual que en `SaveNoteUseCase`.
        let hasContent = blocks.contains { block in
            let plainText: String
            switch block {
            case .text(let text): plainText = text.plainText
            case .task(let task): plainText = task.text.plainText
            }
            return !plainText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !hasContent
    }
}
