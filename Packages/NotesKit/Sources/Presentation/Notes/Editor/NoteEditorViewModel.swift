import Common
import Domain
import Foundation
import Observation

/// Editor de una nota nueva o existente (spec 002). Guarda solo tras `autosaveDelay` sin cambios
/// y al volver; con el guardado automático desactivado, solo cuando lo pide el usuario (spec 016).
/// Las reglas de qué se guarda viven en `SaveNoteUseCase`.
@MainActor
@Observable
final class NoteEditorViewModel {
    /// Espera sin cambios antes del guardado automático (RF-21).
    static let autosaveDelay: Duration = .seconds(1)
    /// Pausa sin escribir ni borrar que cierra el paso de escritura (spec 008, RF-30).
    static let stepCloseDelay: Duration = .seconds(1)

    private(set) var state: NoteEditorState

    @ObservationIgnored private var effectContinuation: AsyncStream<NoteEditorEffect>.Continuation?
    @ObservationIgnored private let noteID: UUID
    @ObservationIgnored private let isNew: Bool
    /// Última versión guardada; `nil` si la nota nunca se guardó (o se eliminó por quedar vacía).
    @ObservationIgnored private var lastSaved: Note?
    @ObservationIgnored private var hasUnsavedChanges = false
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    /// Guardado pedido con "Guardar"; `nil` si no hay ninguno en curso (spec 016).
    @ObservationIgnored private var manualSave: Task<Void, Never>?
    @ObservationIgnored private var isSavingManually = false
    /// Hay cambios de esta nota conservados por si se cierra la app (spec 016, RF-42).
    @ObservationIgnored private var hasStoredDraft = false
    /// Escrituras y borrados del borrador, en orden: un borrado no puede adelantarse a una escritura.
    @ObservationIgnored private var draftTask: Task<Void, Never>?
    /// En modo automático, ya se borró el borrador que pudiera quedar de otra vez (spec 016, RF-45).
    @ObservationIgnored private var hasClearedOldDraft = false
    /// La app no está activa: lo que cambie ahora también se conserva (spec 016, RF-42).
    @ObservationIgnored private var isAppInactive = false
    /// Imágenes que se están cargando o guardando, con el lugar del contenido donde van (`nil`, al
    /// final). Ese lugar se mueve con el texto si el usuario sigue escribiendo.
    /// Las claves crecen en el orden en que se eligieron.
    @ObservationIgnored private var pendingImages: [Int: Int?] = [:]
    @ObservationIgnored private var imageImportCount = 0
    /// `leave()` suspendido hasta que no quede ninguna imagen pendiente (spec 010, RF-63).
    @ObservationIgnored private var imagesWaiter: CheckedContinuation<Void, Never>?
    /// El editor se está cerrando: lo que se ve ya no se conserva (spec 016, RF-45).
    @ObservationIgnored private var isClosed = false
    @ObservationIgnored private var isLeaving = false
    @ObservationIgnored private var isDeleting = false
    /// Historial de deshacer de esta apertura del editor (spec 008, plan D-7, D-13).
    @ObservationIgnored private var history = NoteUndoHistory()
    /// Cierra el paso de escritura tras `stepCloseDelay` sin escribir ni borrar (RF-30, D-5).
    @ObservationIgnored private var pendingStepClose: Task<Void, Never>?
    /// La nota tal como se abrió; `nil` si es nueva (RF-52, D-11).
    @ObservationIgnored private let openedNote: Note?
    /// El último cambio sin guardar vino de deshacer o rehacer (RF-52, D-11).
    @ObservationIgnored private var lastChangeCameFromHistory = false
    @ObservationIgnored private var cursorRequestCount = 0
    /// Dónde va la imagen que se está eligiendo: el cursor del contenido al tocar "Imagen", o
    /// `nil` si estaba en el título o en ningún campo (spec 010, RF-16 a RF-21). Se toma al tocar
    /// el botón porque la fototeca y la cámara quitan el foco al campo.
    @ObservationIgnored private var imageInsertionCursor: Int?
    /// Lee las imágenes para compartir; `nil` si no se está preparando nada (spec 013, plan D-6).
    @ObservationIgnored private var shareTask: Task<Void, Never>?

    private let saveNote: SaveNoteUseCase
    private let deleteNote: DeleteNoteUseCase
    private let keepDraft: KeepNoteDraftUseCase
    private let discardDraft: DiscardNoteDraftUseCase
    private let importImage: ImportNoteImageUseCase
    private let loadImageData: LoadNoteImageDataUseCase
    private let cameraAccess: any CameraAccess
    private let clock: any Clock<Duration>

    init(
        destination: NoteEditorTarget,
        saveNote: SaveNoteUseCase,
        deleteNote: DeleteNoteUseCase,
        getDefaultNoteColor: GetDefaultNoteColorUseCase,
        getAutosave: GetAutosaveUseCase,
        keepDraft: KeepNoteDraftUseCase,
        discardDraft: DiscardNoteDraftUseCase,
        importImage: ImportNoteImageUseCase,
        loadImageData: LoadNoteImageDataUseCase,
        cameraAccess: any CameraAccess = SystemCameraAccess(),
        clock: any Clock<Duration>,
        dateProvider: any DateProvider
    ) {
        self.saveNote = saveNote
        self.deleteNote = deleteNote
        self.keepDraft = keepDraft
        self.discardDraft = discardDraft
        self.importImage = importImage
        self.loadImageData = loadImageData
        self.cameraAccess = cameraAccess
        self.clock = clock
        // El predeterminado solo se usa en una nota nueva (spec 005, RF-50, D-7).
        state = .initial(for: destination, now: dateProvider.now(), defaultColor: getDefaultNoteColor())
        switch destination {
        case .newNote:
            noteID = UUID()
            isNew = true
            lastSaved = nil
            openedNote = nil
        case .note(let note):
            noteID = note.id
            isNew = false
            lastSaved = note
            openedNote = note
        case .recovered(let recovered):
            noteID = recovered.draft.id
            isNew = recovered.draft.isNew
            lastSaved = recovered.saved
            openedNote = recovered.saved
        }
        // Se lee una vez: cambiar el ajuste solo afecta a las notas que se abran después (spec 016, RF-9).
        state.isManualSave = !getAutosave()
        if case .recovered = destination {
            // Siempre en modo manual: los cambios recuperados siguen sin guardar aunque el guardado
            // automático se haya activado después (RF-43, plan D-5).
            state.isManualSave = true
            hasStoredDraft = true
            refreshUnsavedChanges()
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
        case .titleChanged(let title, let selection, let origin):
            applyTitleChange(title, selection: selection, origin: origin)
        case .titleSelectionChanged(let range):
            guard state.focusedField == .title, state.titleSelection != range else { return }
            state.titleSelection = range
            // Mover el cursor cierra el paso de escritura (spec 008, RF-32).
            closeStep()
        case .contentChanged(let plainText, let selection, let origin):
            applyTextChange(plainText: plainText, selection: selection, origin: origin)
        case .selectionChanged(let range):
            guard state.focusedField == .content, state.selection != range else { return }
            state.selection = range
            closeStep()
            // Mover el cursor toma los formatos del carácter anterior (RF-16, RF-17); seleccionar,
            // los del primer carácter seleccionado, para lo que se escriba encima (RF-38).
            state.typingStyles = NoteFormatting.typingStyles(replacing: range, of: state.content.text)
        case .checklistButtonTapped:
            guard state.isChecklistButtonEnabled else { return }
            let selection = state.selection ?? 0..<0
            let before = snapshot()
            setContent(NoteChecklist.toggleTasks(in: selection, of: state.content))
            recordStandalone(before: before)
        case .taskCheckboxTapped(let line):
            // No toca la selección ni el foco (spec 007, RF-25, RF-26). Al deshacerlo, el cursor
            // va a la tarea aunque estuviera en el título o en ningún campo (spec 008, CL-7).
            var before = snapshot()
            let ranges = state.content.lineRanges
            let lineEnd = ranges.indices.contains(line) ? ranges[line].upperBound : 0
            before.cursor = .content(lineEnd..<lineEnd)
            setContent(NoteChecklist.toggleDone(line: line, of: state.content))
            recordStandalone(before: before, afterCursor: before.cursor)
        case .deleteBackwardAtLineStart(let line):
            let before = snapshot()
            let edit = NoteChecklist.deleteBackward(atStartOf: line, of: state.content)
            if state.focusedField == .content {
                let cursor = edit.cursor..<edit.cursor
                state.selection = cursor
                state.typingStyles = NoteFormatting.typingStyles(replacing: cursor, of: edit.content.text)
            }
            setContent(edit.content)
            // Es un borrado, aunque solo cambie el tipo de la línea (plan 008, D-3).
            let ranges = before.content.lineRanges
            let start = ranges.indices.contains(line) ? ranges[line].lowerBound : 0
            recordTextChange(
                in: .content,
                change: NoteTextChange(replaced: max(start - 1, 0)..<max(start, 1), inserted: start..<start),
                inserted: "",
                origin: .keyboard,
                before: before
            )
        case .fieldFocused(let field):
            guard state.focusedField != field else { return }
            setFocus(field)
            closeStep()
        case .fieldUnfocused(let field):
            guard state.focusedField == field else { return }
            setFocus(nil)
            closeStep()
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
            shareTask?.cancel()
            Task { await leave() }
        case .deleteTapped:
            guard !isLeaving, !isDeleting else { return }
            isDeleting = true
            shareTask?.cancel()
            Task { await delete() }
        case .deleteErrorDismissed:
            state.isDeleteErrorPresented = false
        case .saveTapped:
            guard state.canSave, !isLeaving, !isDeleting else { return }
            // Ya aquí y no dentro de la tarea: un segundo toque no debe guardar otra vez (spec 016, CL-13).
            isSavingManually = true
            state.canSave = false
            manualSave = Task {
                await saveAndAnnounce()
                manualSave = nil
            }
        case .leaveSaveTapped:
            state.isLeaveDialogPresented = false
            guard !isLeaving, !isDeleting else { return }
            isLeaving = true
            Task { await saveAndLeave() }
        case .leaveDiscardTapped:
            state.isLeaveDialogPresented = false
            removeDraft()
            close()
        case .leaveCancelled:
            state.isLeaveDialogPresented = false
        case .appDeactivated:
            isAppInactive = true
            syncDraft()
        case .appActivated:
            isAppInactive = false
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
        case .undoRequested:
            guard !isLeaving, !isDeleting, let result = NoteUndo.undo(history) else { return }
            restore(result)
        case .redoRequested:
            guard !isLeaving, !isDeleting, let result = NoteUndo.redo(history) else { return }
            restore(result)
        case .imageButtonTapped:
            guard !isLeaving, !isDeleting else { return }
            imageInsertionCursor = state.focusedField == .content ? state.selection?.lowerBound : nil
            state.isImageSourceDialogPresented = true
        case .imageSourceDialogDismissed:
            state.isImageSourceDialogPresented = false
        case .imageSourceChosen(let source):
            state.isImageSourceDialogPresented = false
            switch source {
            case .library:
                state.imagePicker = .library
            case .camera:
                Task { await openCamera() }
            }
        case .imagePickerDismissed:
            state.imagePicker = nil
        case .imagePicked(let data):
            state.imagePicker = nil
            guard !isLeaving, !isDeleting else { return }
            startImageImport(at: imageInsertionCursor) { data }
        case .imageLoadStarted(let load):
            guard !isLeaving, !isDeleting else { return }
            startImageImport(at: imageInsertionCursor) { await load.value }
        case .imagePasted(let data):
            guard !isLeaving, !isDeleting else { return }
            let cursor = state.focusedField == .content ? state.selection?.lowerBound : nil
            startImageImport(at: cursor) { data }
        case .leaveWithoutImageTapped:
            guard state.isWaitingForImageToLeave else { return }
            // Lo que llegue después ya no está pendiente y `insertImage` lo ignora (RF-64).
            pendingImages = [:]
            imagesChanged()
        case .deleteImageTapped(let id):
            removeImage(id)
        case .imageAlertDismissed:
            state.imageAlert = nil
        case .shareTapped:
            // Mientras se prepara o con el menú abierto, otro toque no hace nada (plan D-6).
            guard state.canShare, shareTask == nil, state.share == nil, !isLeaving, !isDeleting else { return }
            let title = state.title
            let content = state.content
            shareTask = Task { [weak self] in
                await self?.prepareShare(title: title, content: content)
                self?.shareTask = nil
            }
        case .shareDismissed:
            // Ni guarda ni toca la nota ni el historial de deshacer (RF-7 a RF-10, plan D-7).
            let hadMissingImages = state.share?.hasMissingImages ?? false
            state.share = nil
            if hadMissingImages { state.shareAlert = .someImagesFailed }
        case .shareAlertDismissed:
            state.shareAlert = nil
        }
    }

    // MARK: - Compartir (spec 013)

    /// Compone el texto y lee las imágenes de lo que se ve en el editor (RF-6, RF-20 a RF-23). Las
    /// imágenes que no se pueden leer se omiten (RF-24); si no queda nada, se avisa (RF-26, RF-27).
    /// Si se cancela (al salir del editor), termina sin cambiar el estado.
    private func prepareShare(title: String, content: NoteContent) async {
        let text = NoteSharing.text(title: title, content: content)
        var images: [NoteShareImage] = []
        var hasMissingImages = false
        for image in NoteSharing.images(in: content) {
            let data: Data
            do {
                data = try await loadImageData(image.id)
            } catch {
                // `error` es `NoteImageError` (typed throws): cualquier fallo omite la imagen (RF-24).
                switch error {
                case .unreadable, .notFound, .storage, .notEnoughSpace:
                    hasMissingImages = true
                    continue
                }
            }
            guard !Task.isCancelled else { return }
            guard let type = NoteShareImageType.identifier(of: data) else {
                hasMissingImages = true
                continue
            }
            images.append(NoteShareImage(data: data, typeIdentifier: type))
        }
        guard !Task.isCancelled, !isLeaving, !isDeleting else { return }
        guard text != nil || !images.isEmpty else {
            state.shareAlert = .nothingToShare
            return
        }
        state.share = NoteSharePayload(
            text: text,
            subject: NoteSharing.subject(title: title),
            images: images,
            hasMissingImages: hasMissingImages
        )
    }

    // MARK: - Imágenes (spec 010)

    /// Con permiso, abre la cámara; sin él, explica cómo concederlo (RF-11, RF-12).
    private func openCamera() async {
        if await cameraAccess.requestAccess() {
            state.imagePicker = .camera
        } else {
            state.imageAlert = .cameraDenied
        }
    }

    private func startImageImport(at cursor: Int?, loading: @escaping @Sendable () async -> Data) {
        imageImportCount += 1
        let id = imageImportCount
        pendingImages.updateValue(cursor, forKey: id)
        imagesChanged()
        Task {
            await insertImage(id, loading: loading)
            pendingImages.removeValue(forKey: id)
            imagesChanged()
        }
    }

    private func imagesChanged() {
        state.isAddingImage = !pendingImages.isEmpty
        guard pendingImages.isEmpty else { return }
        imagesWaiter?.resume()
        imagesWaiter = nil
    }

    /// Mueve el lugar de las imágenes pendientes con el texto que cambia antes de él (RF-16).
    /// Lo escrito justo en ese lugar queda detrás de la imagen. `cursor` es el que queda en `new`,
    /// o `nil` si no está en el contenido.
    private func movePendingImages(from old: NoteContent, to new: NoteContent, cursor: Int?) {
        guard !pendingImages.isEmpty || imageInsertionCursor != nil else { return }
        guard let change = NoteChecklist.change(from: old.text.plainText, to: new.text.plainText, cursor: cursor ?? 0)
        else { return }
        func moved(_ position: Int) -> Int {
            if position <= change.replaced.lowerBound { return position }
            if position < change.replaced.upperBound { return change.inserted.upperBound }
            return position - change.replaced.count + change.inserted.count
        }
        pendingImages = pendingImages.mapValues { $0.map(moved) }
        imageInsertionCursor = imageInsertionCursor.map(moved)
    }

    /// Espera a las imágenes pendientes, o a que el usuario decida salir sin ellas (RF-63, RF-64).
    /// Solo la llama `leave()`, que no se ejecuta dos veces a la vez (`isLeaving`).
    private func waitForImages() async {
        guard !pendingImages.isEmpty else { return }
        state.isWaitingForImageToLeave = true
        emit(.announce(.addingImage))
        await withCheckedContinuation { imagesWaiter = $0 }
        state.isWaitingForImageToLeave = false
    }

    /// Guarda la imagen y la inserta como un paso propio de deshacer (RF-36, RF-41). Si no se
    /// puede guardar, la nota no cambia y se explica por qué (RF-52 a RF-55, RF-58).
    private func insertImage(_ id: Int, loading: @Sendable () async -> Data) async {
        let data = await loading()
        guard pendingImages[id] != nil else { return }
        let image: NoteImage
        do {
            image = try await importImage(data)
        } catch {
            guard pendingImages[id] != nil else { return }
            // `error` es `NoteImageError` (typed throws).
            switch error {
            case .notEnoughSpace:
                state.imageAlert = .notEnoughSpace
            case .unreadable, .notFound, .storage:
                state.imageAlert = .unreadable
            }
            return
        }
        // Volver espera a que termine, así que saliendo también se inserta (RF-63; spec 016, RF-23).
        guard let cursor = pendingImages[id], !isClosed, !isDeleting else { return }
        // Lo escrito antes es un paso aparte: la imagen no se agrupa con el texto (RF-41).
        closeStep()
        let before = snapshot()
        let edit = NoteImages.insert(image, at: cursor, in: state.content)
        let cursorRange = edit.cursor..<edit.cursor
        // El cursor queda detrás de la imagen, en el contenido (RF-22, CL-17).
        state.focusedField = .content
        state.titleSelection = nil
        state.selection = cursorRange
        state.typingStyles = []
        setContent(edit.content)
        // Las elegidas después para el mismo lugar van detrás, en el orden en que se eligieron.
        for (other, place) in pendingImages where other > id && place != nil && place == cursor {
            pendingImages.updateValue(edit.cursor, forKey: other)
        }
        recordStandalone(before: before, afterCursor: .content(cursorRange))
        cursorRequestCount += 1
        state.cursorRequest = NoteEditorCursorRequest(id: cursorRequestCount, cursor: .content(cursorRange))
        if isAppInactive { syncDraft() }
    }

    /// Quita la imagen como un paso propio de deshacer (RF-33, RF-37).
    private func removeImage(_ id: NoteImageID) {
        guard !isLeaving, !isDeleting else { return }
        let lines = state.content.lineKinds
        guard let line = lines.firstIndex(where: { if case .image(let image) = $0 { image.id == id } else { false } })
        else { return }
        closeStep()
        let before = snapshot()
        let start = state.content.lineRanges[line].lowerBound
        let content = NoteImages.remove(id, from: state.content)
        if state.focusedField == .content {
            let cursor = min(start, content.text.length)
            state.selection = cursor..<cursor
        }
        setContent(content)
        recordStandalone(before: before)
    }

    // MARK: - Formato

    /// La selección y los formatos activos son del campo que tenía el cursor: se reinician.
    private func setFocus(_ field: NoteEditorField?) {
        state.focusedField = field
        state.selection = nil
        state.titleSelection = nil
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
        // Las imágenes no toman formato: solo el texto de la selección (spec 010, RF-42).
        let formatted = NoteImages.normalize(
            NoteContent(text: NoteFormatting.toggle(style, in: selection, of: text), lineKinds: state.content.lineKinds)
        ).text
        guard formatted != text else { return }
        let before = snapshot()
        // Lo que se escriba encima toma el formato nuevo de la selección (RF-38).
        state.typingStyles = NoteFormatting.typingStyles(replacing: selection, of: formatted)
        setContent(NoteContent(text: formatted, lineKinds: state.content.lineKinds))
        // Aplicar o quitar formato a una selección es un paso propio (spec 008, RF-21); sin
        // selección no cambia la nota ni registra nada (RF-24).
        recordStandalone(before: before)
    }

    // MARK: - Contenido

    /// Aplica lo que cambió el campo de texto (plan 007, D-6, D-7): lo insertado lleva los
    /// formatos activos (spec 006, RF-15, RF-24) y `NoteChecklist` decide el tipo de cada línea.
    private func applyTextChange(plainText: String, selection: Range<Int>, origin: NoteEditOrigin) {
        let before = snapshot()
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
        recordTextChange(in: .content, change: change, inserted: inserted, origin: origin, before: before)
    }

    /// Cambia el contenido y programa el guardado si de verdad cambió.
    private func setContent(_ content: NoteContent) {
        guard content != state.content else { return }
        movePendingImages(from: state.content, to: content, cursor: state.selection?.lowerBound)
        state.content = content
        contentChanged()
    }

    // MARK: - Título

    /// Aplica un cambio del título y lo registra en el historial (spec 008, RF-18, RF-20).
    private func applyTitleChange(_ title: String, selection: Range<Int>?, origin: NoteEditOrigin) {
        // "Antes" se toma con el cursor previo a la pulsación (RF-40).
        let before = snapshot()
        if state.focusedField == .title, let selection { state.titleSelection = selection }
        guard title != state.title else { return }
        let cursor = selection?.lowerBound ?? title.utf16.count
        let change = NoteChecklist.change(from: state.title, to: title, cursor: cursor)
        state.title = title
        contentChanged()
        guard let change else { return }
        let inserted = NoteText(title).subtext(change.inserted).plainText
        recordTextChange(in: .title, change: change, inserted: inserted, origin: origin, before: before)
    }

    // MARK: - Deshacer (spec 008)

    /// Título, contenido y cursor actuales (plan 008, D-2).
    private func snapshot() -> NoteEditSnapshot {
        NoteEditSnapshot(title: state.title, content: state.content, cursor: currentCursor())
    }

    private func currentCursor() -> NoteEditCursor? {
        switch state.focusedField {
        case .title:
            let end = state.title.utf16.count
            return .title(state.titleSelection ?? end..<end)
        case .content:
            return state.selection.map { .content($0) }
        case nil:
            return nil
        }
    }

    /// Registra un cambio de texto si de verdad cambió algo y reinicia la pausa que cierra el
    /// paso (RF-30).
    private func recordTextChange(
        in field: NoteEditField,
        change: NoteTextChange,
        inserted: String,
        origin: NoteEditOrigin,
        before: NoteEditSnapshot
    ) {
        let after = snapshot()
        guard after.title != before.title || after.content != before.content else { return }
        setHistory(
            NoteUndo.recordTextChange(
                in: field, change: change, inserted: inserted, origin: origin, before: before, after: after,
                in: history))
        scheduleStepClose()
    }

    /// Registra un paso propio si de verdad cambió algo (RF-21 a RF-23).
    private func recordStandalone(before: NoteEditSnapshot, afterCursor: NoteEditCursor? = nil) {
        var after = snapshot()
        if let afterCursor { after.cursor = afterCursor }
        guard after.title != before.title || after.content != before.content else { return }
        pendingStepClose?.cancel()
        setHistory(NoteUndo.recordStandalone(before: before, after: after, in: history))
    }

    private func closeStep() {
        pendingStepClose?.cancel()
        history = NoteUndo.close(history)
    }

    private func scheduleStepClose() {
        pendingStepClose?.cancel()
        let clock = clock
        pendingStepClose = Task { [weak self] in
            // `try?` justificado: igual que en `scheduleSave`, solo falla al cancelarse.
            try? await clock.sleep(for: Self.stepCloseDelay)
            guard !Task.isCancelled else { return }
            self?.closeStep()
        }
    }

    private func setHistory(_ newHistory: NoteUndoHistory) {
        history = newHistory
        state.canUndo = newHistory.canUndo
        state.canRedo = newHistory.canRedo
    }

    /// Vuelve al estado de una instantánea: título, contenido y cursor (RF-35 a RF-42). El color,
    /// la categoría y la fijada no cambian (RF-45). Se guarda como cualquier cambio (RF-50, RF-51).
    private func restore(_ result: NoteUndoResult) {
        pendingStepClose?.cancel()
        setHistory(result.history)
        let snapshot = result.snapshot
        let contentCursor: Int? = if case .content(let range) = snapshot.cursor { range.lowerBound } else { nil }
        movePendingImages(from: state.content, to: snapshot.content, cursor: contentCursor)
        state.title = snapshot.title
        state.content = snapshot.content
        state.isFormatMenuPresented = false
        if let cursor = snapshot.cursor {
            switch cursor {
            case .title(let range):
                state.focusedField = .title
                state.titleSelection = range
                state.selection = nil
                state.typingStyles = []
            case .content(let range):
                state.focusedField = .content
                state.selection = range
                state.titleSelection = nil
                // Formatos activos como al mover el cursor (RF-42).
                state.typingStyles = NoteFormatting.typingStyles(replacing: range, of: snapshot.content.text)
            }
            cursorRequestCount += 1
            state.cursorRequest = NoteEditorCursorRequest(id: cursorRequestCount, cursor: cursor)
        }
        contentChanged(fromHistory: true)
    }

    // MARK: - Guardado

    private func contentChanged(fromHistory: Bool = false) {
        lastChangeCameFromHistory = fromHistory
        guard !state.isManualSave else {
            refreshUnsavedChanges()
            return
        }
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
            // Tras deshacer o rehacer, volver al estado de apertura recupera su fecha (RF-52).
            result = try await saveNote(
                draft, lastSaved: lastSaved, restoringDateOf: lastChangeCameFromHistory ? openedNote : nil)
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
        if !hasClearedOldDraft, result != .skipped {
            // Un borrador que no se llegó a recuperar ya es más antiguo que lo guardado.
            hasClearedOldDraft = true
            removeDraft()
        }
        // Si el usuario escribió mientras se guardaba, quedan cambios para el siguiente guardado.
        hasUnsavedChanges = draft != currentDraft()
        state.saveStatus = (hasUnsavedChanges || lastSaved == nil || draft.isEmptyWhenCleaned) ? .idle : .saved
        return true
    }

    /// Eliminar desde el menú ⋯ (spec 003, RF-4, RF-8, RF-9, RF-27 a RF-29).
    private func delete() async {
        // Sin guardado automático pendiente ni en curso: si no, podría volver a crear la nota tras borrarla.
        await settlePendingSave()
        await manualSave?.value
        // En modo manual va a la papelera la última versión guardada, no los cambios que no se pidió
        // guardar; si nunca se guardó, lo que se ve (spec 016, RF-35, RF-36).
        let savedDraft = state.isManualSave ? lastSaved.map { NoteDraft(editing: $0) } : nil
        let result: NoteDeletionResult
        do {
            result = try await deleteNote(savedDraft ?? currentDraft(), lastSaved: lastSaved)
        } catch {
            // `error` es `AppError` (typed throws). La nota y lo escrito quedan intactos (RF-29).
            isDeleting = false
            state.isDeleteErrorPresented = true
            // Lo escrito sigue sin guardar: se vuelve a programar el guardado automático.
            if hasUnsavedChanges, !state.isManualSave { scheduleSave() }
            return
        }
        // Tras eliminar, `isDeleting` sigue activo: la pantalla se cierra y ningún cambio
        // posterior debe programar un guardado que vuelva a crear la nota.
        removeDraft()
        switch result {
        case .deleted(let note):
            isClosed = true
            emit(.deleted(note))
        case .discarded:
            close()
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
        // Una imagen que aún se está añadiendo también es un cambio: sin esperarla se perdería
        // (spec 010, RF-63). Va antes de guardar porque al insertarse programa otro guardado.
        await waitForImages()
        // Si la espera ya terminó y está guardando, se aguarda a que acabe para no guardar dos veces a la vez.
        await settlePendingSave()
        guard !state.isManualSave else {
            await leaveManually()
            return
        }
        let isSaved = await saveNow()
        // Si la imagen falló, se queda en el editor para que se vea el aviso (spec 010, RF-53, RF-55).
        guard state.imageAlert == nil else { return }
        if isSaved {
            emit(.close)
        } else {
            state.isDiscardDialogPresented = true
        }
    }

    // MARK: - Guardado manual (spec 016)

    /// Compara con la última versión guardada: deshacer hasta ella, o fijar y desfijar, deja la nota
    /// sin cambios (RF-15 a RF-17, CL-2, CL-3).
    private func refreshUnsavedChanges() {
        let draft = currentDraft()
        hasUnsavedChanges = draft.hasChanges(from: lastSaved)
        state.canSave = hasUnsavedChanges && !draft.isEmptyWhenCleaned && !isSavingManually
        if !hasUnsavedChanges {
            state.saveStatus = lastSaved == nil ? .idle : .saved
        } else if state.saveStatus != .failed {
            // Tras un fallo, el mensaje sigue visible hasta que un guardado funcione (RF-38).
            state.saveStatus = .unsaved
        }
    }

    /// Guarda los cambios. Devuelve `false` si no se pudo; lo escrito sigue pendiente (RF-39).
    private func saveManually() async -> Bool {
        isSavingManually = true
        state.canSave = false
        // Si el usuario escribió mientras se guardaba, quedan cambios sin guardar (CL-12).
        defer {
            isSavingManually = false
            refreshUnsavedChanges()
        }
        let draft = currentDraft()
        guard draft.hasChanges(from: lastSaved) else { return true }
        // Vacía no se guarda (RF-16): `SaveNoteUseCase` eliminaría una nota creada en esta sesión (CL-7).
        guard !draft.isEmptyWhenCleaned else { return false }
        do {
            let result = try await saveNote(
                draft, lastSaved: lastSaved, restoringDateOf: lastChangeCameFromHistory ? openedNote : nil)
            if case .saved(let note) = result {
                lastSaved = note
                state.headerDate = note.updatedAt
            }
        } catch {
            // `error` es `AppError` (typed throws): se muestra un mensaje sin detalles técnicos (RF-38).
            state.saveStatus = .failed
            return false
        }
        state.saveStatus = .saved
        return true
    }

    @discardableResult
    private func saveAndAnnounce() async -> Bool {
        let isSaved = await saveManually()
        if isSaved {
            // Con algo escrito mientras se guardaba, el borrador se actualiza en vez de borrarse.
            if hasUnsavedChanges { if hasStoredDraft { syncDraft() } } else { removeDraft() }
            // Si se escribió mientras se guardaba, en pantalla se ve "Cambios sin guardar".
            if !hasUnsavedChanges { emit(.announce(.saved)) }
        } else if state.saveStatus == .failed {
            emit(.announce(.saveFailed))
        }
        return isSaved
    }

    /// Volver en modo manual: con cambios, pregunta (RF-23, RF-25); sin ellos, cierra (RF-32, RF-33).
    private func leaveManually() async {
        await manualSave?.value
        // Si la imagen que se estaba añadiendo falló, se queda en el editor para que se vea el aviso.
        guard state.imageAlert == nil else { return }
        refreshUnsavedChanges()
        guard hasUnsavedChanges else {
            syncDraft()
            close()
            return
        }
        state.leaveDialogOffersSave = state.canSave
        state.isLeaveDialogPresented = true
    }

    /// "Guardar" en el diálogo: cierra solo si se guardó todo (RF-26, RF-27, RF-40).
    private func saveAndLeave() async {
        defer { isLeaving = false }
        guard await saveAndAnnounce(), !hasUnsavedChanges else { return }
        close()
    }

    private func close() {
        isClosed = true
        emit(.close)
    }

    /// Conserva los cambios sin guardar por si la app se cierra; sin cambios, borra lo que este editor
    /// hubiera conservado (RF-42, plan D-10). En modo automático no hay nada que conservar.
    private func syncDraft() {
        guard state.isManualSave, !isClosed else { return }
        guard hasUnsavedChanges else {
            if hasStoredDraft { removeDraft() }
            return
        }
        hasStoredDraft = true
        let draft = currentDraft()
        let previous = draftTask
        draftTask = Task { [keepDraft] in
            await previous?.value
            // `try?` justificado: la app ya no está a la vista y no hay a quién avisar. Los cambios
            // siguen en el editor; solo se perderían si además se cierra la app.
            try? await keepDraft(draft)
        }
    }

    /// Borra lo conservado de esta nota (RF-45).
    private func removeDraft() {
        hasStoredDraft = false
        let previous = draftTask
        draftTask = Task { [discardDraft, noteID] in
            await previous?.value
            // `try?` justificado: si queda el archivo, al abrir la app se compara con la nota guardada
            // y se borra si no hay cambios (plan D-11).
            try? await discardDraft(id: noteID)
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
