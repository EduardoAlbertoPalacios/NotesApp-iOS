import Domain
import SwiftUI
import UIKit

/// Vista sin estado del editor (Figma "Editor"). Compartir abre el menú del sistema (spec 013).
/// El botón de color abre la hoja "Color de la nota" (spec 005, RF-25 a RF-28). El menú ⋯
/// solo ofrece "Eliminar nota" (spec 003, RF-1 a RF-3).
struct NoteEditorScreen: View {
    let state: NoteEditorState
    let now: Date
    let onIntent: (NoteEditorIntent) -> Void
    /// Historial compartido por el título, el contenido y los gestos del sistema (spec 008, D-9).
    /// Lo posee `NoteEditorRoute`; la pantalla solo lo entrega a los campos.
    let undoManager: NoteEditorUndoManager

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.noteImageLoader) private var imageLoader
    @Environment(\.openURL) private var openURL
    private let dateFormatter = NoteDateFormatter()

    /// Cambian solo cuando cambia `state.color`, es decir, al pulsar "Aplicar color" (RF-68, RF-69).
    private var colors: NoteEditorColors { NoteEditorColors(for: state.color) }

    var body: some View {
        editor
            .background(background)
            .statusBarColorScheme(colors.usesLightScheme ? .light : nil)
            .animation(.easeInOut(duration: 0.25), value: state.color)
            .alert(
                Text("No se pudieron guardar los cambios", bundle: .module),
                isPresented: Binding(
                    get: { state.isDiscardDialogPresented },
                    set: { isPresented in
                        if !isPresented, state.isDiscardDialogPresented { onIntent(.keepEditingTapped) }
                    }
                )
            ) {
                Button(role: .destructive) {
                    onIntent(.discardConfirmed)
                } label: {
                    Text("Descartar cambios", bundle: .module)
                }
                Button(role: .cancel) {
                    onIntent(.keepEditingTapped)
                } label: {
                    Text("Seguir editando", bundle: .module)
                }
            } message: {
                Text("Si sales ahora, perderás lo que no se pudo guardar.", bundle: .module)
            }
            .alert(
                Text("¿Guardar los cambios?", bundle: .module),
                isPresented: Binding(
                    get: { state.isLeaveDialogPresented },
                    set: { isPresented in
                        if !isPresented, state.isLeaveDialogPresented { onIntent(.leaveCancelled) }
                    }
                )
            ) {
                leaveDialogButtons
            } message: {
                Text("Si sales sin guardar, perderás los cambios.", bundle: .module)
            }
            .alert(
                Text("No se pudo eliminar la nota", bundle: .module),
                isPresented: Binding(
                    get: { state.isDeleteErrorPresented },
                    set: { isPresented in
                        if !isPresented, state.isDeleteErrorPresented { onIntent(.deleteErrorDismissed) }
                    }
                )
            ) {
                Button(role: .cancel) {
                    onIntent(.deleteErrorDismissed)
                } label: {
                    Text("Aceptar", bundle: .module)
                }
            }
            .alert(
                Text(state.shareAlert?.title ?? ""),
                isPresented: Binding(
                    get: { state.shareAlert != nil },
                    set: { isPresented in
                        if !isPresented, state.shareAlert != nil { onIntent(.shareAlertDismissed) }
                    }
                )
            ) {
                Button(role: .cancel) {
                    onIntent(.shareAlertDismissed)
                } label: {
                    Text("Aceptar", bundle: .module)
                }
            }
            .sheet(
                isPresented: Binding(
                    get: { state.colorSheet != nil },
                    set: { isPresented in
                        // Cerrar deslizando o tocando fuera tampoco aplica el color (RF-40).
                        if !isPresented, state.colorSheet != nil { onIntent(.colorSheetDismissed) }
                    }
                )
            ) {
                colorSheet
            }
            .modifier(imagePresentation)
    }

    // MARK: - Guardado manual (spec 016)

    /// "Guardar" solo si hay algo que se pueda guardar (RF-24, RF-25).
    @ViewBuilder
    private var leaveDialogButtons: some View {
        if state.leaveDialogOffersSave {
            Button {
                onIntent(.leaveSaveTapped)
            } label: {
                Text("Guardar", bundle: .module)
            }
            .accessibilityIdentifier(NoteEditorAccessibilityID.leaveSave)
        }
        Button(role: .destructive) {
            onIntent(.leaveDiscardTapped)
        } label: {
            Text("Descartar", bundle: .module)
        }
        .accessibilityIdentifier(NoteEditorAccessibilityID.leaveDiscard)
        Button(role: .cancel) {
            onIntent(.leaveCancelled)
        } label: {
            Text("Cancelar", bundle: .module)
        }
        .accessibilityIdentifier(NoteEditorAccessibilityID.leaveCancel)
    }

    /// "Guardar", con texto (RF-14). En una sola línea y reducido lo justo si no cabe con texto muy
    /// grande, para no tapar los demás botones (RF-49).
    private var saveButton: some View {
        Button {
            onIntent(.saveTapped)
        } label: {
            Text("Guardar", bundle: .module)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(Palette.textPrimary)
                .padding(.horizontal, 8)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .disabled(!state.canSave)
        .accessibilityIdentifier(NoteEditorAccessibilityID.saveButton)
    }

    // MARK: - Imágenes (spec 010)

    private var imagePresentation: NoteEditorImagePresentation {
        NoteEditorImagePresentation(
            state: state,
            onIntent: onIntent,
            openSettings: {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                openURL(url)
            }
        )
    }

    /// "Imagen": ofrece la fototeca y, si hay, la cámara (RF-1, RF-2). Como "Aa", no quita el
    /// foco al contenido: la imagen va donde estaba el cursor (RF-16).
    private var imageButton: some View {
        Button {
            onIntent(.imageButtonTapped)
        } label: {
            barIcon("photo")
        }
        .accessibilityLabel(Text("Imagen", bundle: .module))
        .accessibilityIdentifier(NoteEditorAccessibilityID.imageButton)
    }

    /// Fondo con el color de la nota hasta todos los bordes (RF-27, RF-66). Con color, la barra de
    /// estado usa el esquema claro en `body`: su texto blanco no se leería sobre el pastel.
    private var background: some View {
        colors.background
            .ignoresSafeArea()
    }

    /// Contenido del editor. Con color se dibuja con el esquema claro (`NoteEditorColors`); las alertas
    /// y la hoja cuelgan de `body`, fuera de este esquema forzado, y siguen el modo del dispositivo.
    private var editor: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    categorySelector
                    titleField
                    content
                    saveStatusView
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            // En el ScrollView y no en el contenedor: si no, sustituye los identificadores
            // de las barras superior e inferior (como en `NoteListScreen`).
            .accessibilityIdentifier(NoteEditorAccessibilityID.screen)
            .background(
                NoteEditorUndoResponder(
                    isActive: state.focusedField == nil, undoManager: undoManager, actions: undoActions)
            )
            // Superpuesto, para que el texto no se mueva al aparecer ni al desaparecer.
            .overlay(alignment: .bottom) {
                if state.isAddingImage {
                    NoteAddingImageBanner(
                        offersLeaving: state.isWaitingForImageToLeave,
                        onLeave: { onIntent(.leaveWithoutImageTapped) }
                    )
                    .padding(12)
                    // Una foto que ya está en el dispositivo se añade antes: así no parpadea.
                    .transition(
                        .asymmetric(insertion: .opacity.animation(.easeIn(duration: 0.2).delay(0.4)), removal: .opacity)
                    )
                }
            }
            .animation(.easeInOut(duration: 0.2), value: state.isAddingImage)
            bottomBar
        }
        .environment(\.colorScheme, colors.usesLightScheme ? .light : colorScheme)
    }

    // MARK: - Hoja de color

    private var colorSheet: some View {
        NoteColorSheet(
            title: String(localized: "Color de la nota", bundle: .module),
            description: String(localized: "Dale a cada idea su propio color.", bundle: .module),
            // Vista previa con el título actual o "Sin título" (RF-30, RF-31).
            previewTitle: state.title.isEmpty ? String(localized: "Sin título", bundle: .module) : state.title,
            // Mientras se cierra la hoja, `colorSheet` ya es `nil`: se muestra el color vigente.
            selected: state.colorSheet?.selected ?? state.color,
            onSelect: { onIntent(.colorOptionTapped($0)) },
            onApply: { onIntent(.applyColorTapped) },
            onClose: { onIntent(.colorSheetDismissed) }
        )
    }

    // MARK: - Barra superior

    private var topBar: some View {
        HStack(spacing: 8) {
            Button {
                onIntent(.backTapped)
            } label: {
                barIcon("arrow.left")
            }
            .accessibilityLabel(Text("Volver", bundle: .module))
            .accessibilityIdentifier(NoteEditorAccessibilityID.backButton)

            Spacer()

            if state.isManualSave { saveButton }

            Button {
                onIntent(.pinTapped)
            } label: {
                barIcon(state.isPinned ? "pin.fill" : "pin")
            }
            .accessibilityLabel(Text("Fijar nota", bundle: .module))
            .accessibilityValue(
                state.isPinned ? Text("Fijada", bundle: .module) : Text("Sin fijar", bundle: .module)
            )
            .accessibilityIdentifier(NoteEditorAccessibilityID.pinButton)

            shareButton
            moreMenu
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    /// Compartir: atenuado sin título, contenido ni imágenes (spec 013, RF-2, RF-3, RF-29). El menú
    /// del sistema se presenta desde detrás del botón para que en iPad lo señale (RF-5, plan D-8).
    private var shareButton: some View {
        Button {
            onIntent(.shareTapped)
        } label: {
            barIcon("square.and.arrow.up")
        }
        .disabled(!state.canShare)
        .accessibilityLabel(Text("Compartir nota", bundle: .module))
        .accessibilityIdentifier(NoteEditorAccessibilityID.shareButton)
        .background(NoteShareSheet(payload: state.share, onDismiss: { onIntent(.shareDismissed) }))
    }

    /// Menú ⋯ con una sola opción, en el color de texto normal como en la referencia de Android:
    /// sin `role: .destructive`, que la pintaría en rojo (spec 003, RF-1, RF-2).
    private var moreMenu: some View {
        Menu {
            Button {
                onIntent(.deleteTapped)
            } label: {
                Text("Eliminar nota", bundle: .module)
            }
            .accessibilityIdentifier(NoteEditorAccessibilityID.deleteMenuItem)
        } label: {
            barIcon("ellipsis")
        }
        .accessibilityLabel(Text("Más opciones", bundle: .module))
        .accessibilityIdentifier(NoteEditorAccessibilityID.moreButton)
    }

    private func barIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.title3)
            .foregroundStyle(Palette.textPrimary)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    // MARK: - Cabecera y categoría

    private var header: some View {
        HStack(spacing: 10) {
            if let category = state.category {
                Text(category.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(colors.onAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(colors.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityIdentifier(NoteEditorAccessibilityID.headerCategory)
            }
            Text(dateFormatter.string(for: state.headerDate, now: now))
                .font(.footnote)
                .foregroundStyle(Palette.textSecondary)
                .accessibilityIdentifier(NoteEditorAccessibilityID.headerDate)
        }
    }

    private var categorySelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Categoría", bundle: .module)
                .font(.headline)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 12) {
                ForEach(NoteCategory.allCases, id: \.self) { category in
                    categoryOption(category)
                }
            }
        }
    }

    private func categoryOption(_ category: NoteCategory) -> some View {
        let isSelected = state.category == category
        return Button {
            onIntent(.categoryTapped(category))
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(category.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? colors.onAccent : Palette.textPrimary)
                Text(category.summary)
                    .font(.footnote)
                    .foregroundStyle(isSelected ? colors.onAccent : Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(12)
            .background(
                isSelected ? colors.accent : colors.surface,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? Color.clear : colors.border)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(NoteEditorAccessibilityID.category(category))
    }

    // MARK: - Título y contenido

    /// Teclado del tema de la app (spec 011, RF-18, plan D-14). `colorScheme` se lee en la pantalla,
    /// fuera del esquema claro que se fuerza en el contenido de las notas con color.
    private var keyboardAppearance: UIKeyboardAppearance {
        colorScheme == .dark ? .dark : .light
    }

    /// Título en un `UITextView` (spec 008, plan D-8), con el texto de ayuda superpuesto como en
    /// el contenido (RF-8 de la spec 002).
    private var titleField: some View {
        TitleTextView(
            text: state.title,
            cursorRequest: state.cursorRequest,
            textColor: Palette.textPrimary,
            keyboardAppearance: keyboardAppearance,
            undoManager: undoManager,
            onTextChange: { onIntent(.titleChanged($0, selection: $1, origin: $2)) },
            onSelectionChange: { onIntent(.titleSelectionChanged($0)) },
            onFocusChange: { onIntent($0 ? .fieldFocused(.title) : .fieldUnfocused(.title)) }
        )
        .overlay(alignment: .topLeading) {
            if state.isTitleEmpty {
                Text("Título", bundle: .module)
                    .font(.largeTitle.bold())
                    .foregroundStyle(Palette.textSecondary)
                    .allowsHitTesting(false)
                    // El campo ya se anuncia como "Título" (`accessibilityLabel`).
                    .accessibilityHidden(true)
            }
        }
    }

    /// Lo que el `UndoManager` compartido debe responder ahora; lo aplica
    /// `NoteEditorUndoResponder` al actualizarse (spec 008, plan D-9).
    private var undoActions: NoteEditorUndoManager.Actions {
        NoteEditorUndoManager.Actions(
            canUndo: state.canUndo,
            canRedo: state.canRedo,
            undo: { [onIntent] in onIntent(.undoRequested) },
            redo: { [onIntent] in onIntent(.redoRequested) }
        )
    }

    /// Contenido con formato y tareas, en un solo campo (spec 006; spec 007, plan D-1, D-8).
    private var content: some View {
        FormattedTextView(
            content: state.content,
            selection: state.focusedField == .content ? state.selection : nil,
            typingStyles: state.focusedField == .content ? state.typingStyles : [],
            cursorRequest: state.cursorRequest,
            colors: FormattedTextView.Colors(
                text: Palette.textPrimary,
                secondary: Palette.textSecondary,
                checkbox: colors.checkboxPending,
                accent: colors.checkboxDone
            ),
            keyboardAppearance: keyboardAppearance,
            undoManager: undoManager,
            onTextChange: { onIntent(.contentChanged(plainText: $0, selection: $1, origin: $2)) },
            onSelectionChange: { onIntent(.selectionChanged($0)) },
            onFocusChange: { onIntent($0 ? .fieldFocused(.content) : .fieldUnfocused(.content)) },
            onCheckboxTap: { onIntent(.taskCheckboxTapped(line: $0)) },
            onDeleteBackwardAtLineStart: { onIntent(.deleteBackwardAtLineStart(line: $0)) },
            imageLoader: imageLoader,
            onDeleteImage: { onIntent(.deleteImageTapped($0)) },
            onPasteImage: { onIntent(.imagePasted($0)) }
        )
        // `UITextView` no tiene texto de ayuda: se superpone, sin capturar toques (RF-9 de la spec 002).
        .overlay(alignment: .topLeading) {
            if state.isContentEmpty {
                Text("Escribir nota…", bundle: .module)
                    .font(.body)
                    .foregroundStyle(Palette.textSecondary)
                    .allowsHitTesting(false)
                    .accessibilityIdentifier(NoteEditorAccessibilityID.contentPlaceholder)
            }
        }
    }

    // MARK: - Estado del guardado

    @ViewBuilder
    private var saveStatusView: some View {
        switch state.saveStatus {
        case .idle:
            EmptyView()
        case .unsaved:
            // Texto principal: el gris secundario no llega a 4,5:1 sobre algunos colores de nota.
            Text("Cambios sin guardar", bundle: .module)
                .font(.caption)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityIdentifier(NoteEditorAccessibilityID.unsavedStatus)
        case .saved:
            Label {
                Text("Todos los cambios guardados", bundle: .module)
            } icon: {
                Image(systemName: "checkmark")
            }
            .font(.caption)
            .foregroundStyle(Palette.textSecondary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(NoteEditorAccessibilityID.saveStatus)
        case .failed:
            Label {
                Text("No se pudieron guardar los cambios. Lo que escribiste sigue aquí.", bundle: .module)
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
            .font(.footnote)
            .foregroundStyle(Palette.textPrimary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(NoteEditorAccessibilityID.saveError)
        }
    }

    // MARK: - Barra inferior

    private var bottomBar: some View {
        HStack {
            formatButton
            Spacer()
            checklistButton
            Spacer()
            imageButton
            Spacer()
            undoButton
            Spacer()
            colorButton
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(colors.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    /// "Deshacer": habilitado mientras haya pasos (spec 008, RF-1 a RF-3, D-12). Como "Aa", no
    /// quita el foco al campo.
    private var undoButton: some View {
        Button {
            onIntent(.undoRequested)
        } label: {
            barIcon("arrow.uturn.backward")
        }
        .disabled(!state.canUndo)
        .accessibilityLabel(Text("Deshacer", bundle: .module))
        .accessibilityIdentifier(NoteEditorAccessibilityID.undoButton)
    }

    /// "Lista de tareas": solo con el cursor en el contenido (spec 007, RF-2 a RF-4, D-13). Como
    /// "Aa", no quita el foco al contenido (Paso 1 del plan 007).
    private var checklistButton: some View {
        Button {
            onIntent(.checklistButtonTapped)
        } label: {
            barIcon("checklist")
        }
        .disabled(!state.isChecklistButtonEnabled)
        .accessibilityLabel(Text("Lista de tareas", bundle: .module))
        .accessibilityIdentifier(NoteEditorAccessibilityID.checklistButton)
    }

    /// "Aa": solo con el cursor en el contenido (spec 006, RF-1 a RF-3, D-13). El menú sale por
    /// encima del botón para no tapar la línea que se edita, y no quita el foco al contenido (T-01).
    private var formatButton: some View {
        Button {
            onIntent(.formatButtonTapped)
        } label: {
            barIcon("textformat")
        }
        .disabled(!state.isFormatButtonEnabled)
        .accessibilityLabel(Text("Formato de texto", bundle: .module))
        .accessibilityIdentifier(NoteEditorAccessibilityID.formatButton)
        .popover(
            isPresented: Binding(
                get: { state.isFormatMenuPresented },
                set: { isPresented in
                    // Tocar fuera cierra el menú sin cambiar el formato (RF-6).
                    if !isPresented, state.isFormatMenuPresented { onIntent(.formatMenuDismissed) }
                }
            ),
            arrowEdge: .bottom
        ) {
            formatMenu
                .presentationCompactAdaptation(.popover)
        }
    }

    /// Las tres opciones con su icono y una ✓ si están activas: el estado no depende solo del
    /// color (RNF). Los identificadores van en cada botón, no en el contenedor (T-01).
    private var formatMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(NoteFormatOption.allCases) { option in
                let isActive = state.formatMenuActiveStyles.contains(option.style)
                Button {
                    onIntent(.formatOptionTapped(option.style))
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: option.systemImage)
                            .frame(width: 24)
                        Text(option.title)
                        Spacer(minLength: 24)
                        Image(systemName: "checkmark")
                            .fontWeight(.semibold)
                            .opacity(isActive ? 1 : 0)
                    }
                    .font(.body)
                    .foregroundStyle(Palette.textPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(option.title))
                .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier(NoteEditorAccessibilityID.formatOption(option))
            }
        }
        .frame(minWidth: 220)
    }

    /// Botón con el color actual de la nota; con "Sin color", el círculo tachado del selector
    /// (spec 005, RF-25, RF-26, RF-44, D-17). El nombre del color va como valor accesible.
    private var colorButton: some View {
        Button {
            onIntent(.colorButtonTapped)
        } label: {
            ZStack {
                Circle().fill(state.color.fill)
                Circle().strokeBorder(Palette.swatchBorder, lineWidth: 1)
                if state.color == .plain {
                    Image(systemName: "line.diagonal")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .frame(width: 24, height: 24)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Color de la nota", bundle: .module))
        .accessibilityValue(Text(state.color.localizedName))
        .accessibilityIdentifier(NoteEditorAccessibilityID.colorButton)
    }
}

// MARK: - Previews

private enum EditorPreviewData {
    static let now = Date(timeIntervalSince1970: 1_793_354_280)
    static let samples = SampleNotes.make(now: now)

    static func state(_ destination: NoteEditorTarget) -> NoteEditorState {
        .initial(for: destination, now: now, defaultColor: .aqua)
    }

    static var withText: NoteEditorState {
        state(.note(samples[0]))
    }

    static var withTasks: NoteEditorState {
        let shopping = samples.first { note in
            note.blocks.contains { if case .task = $0 { true } else { false } }
        }
        return state(.note(shopping ?? samples[0]))
    }

    static var pinnedWithCategory: NoteEditorState {
        var state = withText
        state.isPinned = true
        state.category = .work
        return state
    }

    static var failed: NoteEditorState {
        var state = withText
        state.saveStatus = .failed
        return state
    }

    /// Guardado automático desactivado (spec 016).
    static func manual(
        color: NoteColor = .aqua, status: NoteEditorSaveStatus = .unsaved, canSave: Bool = true
    ) -> NoteEditorState {
        var state = withText
        state.color = color
        state.isManualSave = true
        state.saveStatus = status
        state.canSave = canSave
        return state
    }

    static func leaveDialog(offersSave: Bool) -> NoteEditorState {
        var state = manual(canSave: offersSave)
        state.isLeaveDialogPresented = true
        state.leaveDialogOffersSave = offersSave
        return state
    }

    static var deleteError: NoteEditorState {
        var state = withText
        state.isDeleteErrorPresented = true
        return state
    }

    static var colorSheetOpen: NoteEditorState {
        var state = withText
        state.colorSheet = NoteColorSheetState(selected: .lavender)
        return state
    }

    static var plainColor: NoteEditorState {
        var state = withText
        state.color = .plain
        return state
    }

    static var discardDialog: NoteEditorState {
        var state = failed
        state.isDiscardDialogPresented = true
        return state
    }

    /// Contenido con negrita, subrayado y tachado (spec 006).
    static var formatted: NoteEditorState {
        var state = withText
        state.content = NoteContent(blocks: [
            .text(
                NoteText(runs: [
                    NoteTextRun("Nuevo lanzamiento: ", styles: .bold),
                    NoteTextRun("viernes 12", styles: [.bold, .underline]),
                    NoteTextRun("\n• Inicio más sencillo"),
                    NoteTextRun("\n• Textos claros", styles: .strikethrough),
                ])
            )
        ])
        return state
    }

    /// Cursor en el contenido: "Aa" habilitado (RF-1).
    static var contentFocused: NoteEditorState {
        var state = formatted
        state.focusedField = .content
        state.selection = 0..<0
        return state
    }

    /// Menú abierto con "viernes 12" seleccionado: Negrita y Subrayado marcados (RF-7).
    static var formatMenuWithSelection: NoteEditorState {
        var state = contentFocused
        state.selection = 19..<29
        state.isFormatMenuPresented = true
        return state
    }

    /// Tareas pendientes, completadas y con formato, con una línea de texto entre ellas (spec 007).
    static var formattedTasks: NoteEditorState {
        var state = withTasks
        state.content = NoteContent(blocks: [
            .text("Para el finde:"),
            .task(NoteTask(text: NoteText(runs: [NoteTextRun("Tomates "), NoteTextRun("maduros", styles: .bold)]))),
            .task(NoteTask(text: NoteText(runs: [NoteTextRun("Pan", styles: .underline)]), isDone: true)),
            .task(NoteTask(text: "Una tarea larga que ocupa más de una línea en la pantalla del iPhone")),
            .text(""),
        ])
        return state
    }

    /// Cursor en una tarea: "Aa" y "Lista de tareas" habilitados (spec 007, RF-2, RF-33).
    static var taskFocused: NoteEditorState {
        var state = formattedTasks
        state.focusedField = .content
        state.selection = 20..<20
        return state
    }

    /// Menú abierto sin selección y con Tachado activo para lo que se escriba (RF-8).
    static var formatMenuTyping: NoteEditorState {
        var state = contentFocused
        state.typingStyles = .strikethrough
        state.isFormatMenuPresented = true
        return state
    }
}

extension NoteEditorScreen {
    /// Para los `#Preview`: sin intents y con su propio `UndoManager`.
    fileprivate init(previewing state: NoteEditorState) {
        self.init(state: state, now: EditorPreviewData.now, onIntent: { _ in }, undoManager: NoteEditorUndoManager())
    }
}

// MARK: Imágenes (spec 010)

extension EditorPreviewData {
    fileprivate static var withImages: NoteEditorState {
        var state = withText
        state.content = NoteImagePreviewSupport.content
        return state
    }
}

#Preview("Imágenes en medio, al principio y al final") {
    NoteEditorScreen(previewing: EditorPreviewData.withImages)
        .environment(\.noteImageLoader, NoteImagePreviewSupport.loader)
}

#Preview("Imágenes · Oscuro") {
    NoteEditorScreen(previewing: EditorPreviewData.withImages)
        .environment(\.noteImageLoader, NoteImagePreviewSupport.loader)
        .preferredColorScheme(.dark)
}

#Preview("Imágenes · Texto grande") {
    NoteEditorScreen(previewing: EditorPreviewData.withImages)
        .environment(\.noteImageLoader, NoteImagePreviewSupport.loader)
        .dynamicTypeSize(.accessibility2)
}

#Preview("Imagen no disponible") {
    // Sin cargador: todas las imágenes se ven como "Imagen no disponible" (RF-56).
    NoteEditorScreen(previewing: EditorPreviewData.withImages)
}

#Preview("Error al añadir la imagen") {
    var state = EditorPreviewData.withText
    state.imageAlert = .unreadable
    return NoteEditorScreen(previewing: state)
}

#Preview("Añadiendo imagen") {
    var state = EditorPreviewData.withText
    state.isAddingImage = true
    return NoteEditorScreen(previewing: state)
}

#Preview("Añadiendo imagen · Saliendo") {
    var state = EditorPreviewData.withText
    state.isAddingImage = true
    state.isWaitingForImageToLeave = true
    return NoteEditorScreen(previewing: state)
}

#Preview("Añadiendo imagen · Saliendo · Oscuro y texto grande") {
    var state = EditorPreviewData.withText
    state.color = .plain
    state.isAddingImage = true
    state.isWaitingForImageToLeave = true
    return NoteEditorScreen(previewing: state)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}

#Preview("Sin acceso a la cámara") {
    var state = EditorPreviewData.withText
    state.imageAlert = .cameraDenied
    return NoteEditorScreen(previewing: state)
}

#Preview("Compartir: algunas imágenes no se pudieron compartir") {
    var state = EditorPreviewData.withText
    state.shareAlert = .someImagesFailed
    return NoteEditorScreen(previewing: state)
}

#Preview("Compartir: no se pudo compartir la nota") {
    var state = EditorPreviewData.withText
    state.shareAlert = .nothingToShare
    return NoteEditorScreen(previewing: state)
}

#Preview("Nota nueva vacía") {
    NoteEditorScreen(previewing: EditorPreviewData.state(.newNote(category: nil)))
}

#Preview("Nota nueva desde el filtro Trabajo") {
    NoteEditorScreen(previewing: EditorPreviewData.state(.newNote(category: .work)))
}

#Preview("Con texto") {
    NoteEditorScreen(previewing: EditorPreviewData.withText)
}

#Preview("Con tareas") {
    NoteEditorScreen(previewing: EditorPreviewData.withTasks)
}

#Preview("Tareas con formato · botones deshabilitados") {
    NoteEditorScreen(previewing: EditorPreviewData.formattedTasks)
}

#Preview("Tareas · cursor en una tarea") {
    NoteEditorScreen(previewing: EditorPreviewData.taskFocused)
}

#Preview("Tareas · Oscuro y Sin color") {
    var state = EditorPreviewData.formattedTasks
    state.color = .plain
    return NoteEditorScreen(previewing: state)
        .preferredColorScheme(.dark)
}

#Preview("Tareas · Texto grande") {
    NoteEditorScreen(previewing: EditorPreviewData.formattedTasks)
        .dynamicTypeSize(.accessibility2)
}

#Preview("Con texto · Deshacer habilitado") {
    var state = EditorPreviewData.withText
    state.canUndo = true
    return NoteEditorScreen(previewing: state)
}

#Preview("Título vacío · Deshacer habilitado · Oscuro") {
    var state = EditorPreviewData.withText
    state.title = ""
    state.canUndo = true
    return NoteEditorScreen(previewing: state)
        .preferredColorScheme(.dark)
}

#Preview("Fijada con categoría") {
    NoteEditorScreen(previewing: EditorPreviewData.pinnedWithCategory)
}

#Preview("Error al guardar") {
    NoteEditorScreen(previewing: EditorPreviewData.failed)
}

#Preview("Diálogo de descarte") {
    NoteEditorScreen(previewing: EditorPreviewData.discardDialog)
}

#Preview("Error al eliminar") {
    NoteEditorScreen(previewing: EditorPreviewData.deleteError)
}

#Preview("Error al eliminar · Oscuro") {
    NoteEditorScreen(previewing: EditorPreviewData.deleteError)
        .preferredColorScheme(.dark)
}

#Preview("Hoja de color abierta") {
    NoteEditorScreen(previewing: EditorPreviewData.colorSheetOpen)
}

#Preview("Hoja de color abierta · Oscuro") {
    NoteEditorScreen(previewing: EditorPreviewData.colorSheetOpen)
        .preferredColorScheme(.dark)
}

#Preview("Botón con Sin color") {
    NoteEditorScreen(previewing: EditorPreviewData.plainColor)
}

#Preview("Texto grande") {
    NoteEditorScreen(previewing: EditorPreviewData.pinnedWithCategory)
        .dynamicTypeSize(.accessibility2)
}

#Preview("Oscuro") {
    NoteEditorScreen(previewing: EditorPreviewData.pinnedWithCategory)
        .preferredColorScheme(.dark)
}

#Preview("Con formato · Aa deshabilitado") {
    NoteEditorScreen(previewing: EditorPreviewData.formatted)
}

#Preview("Con formato · Oscuro y Sin color") {
    var state = EditorPreviewData.formatted
    state.color = .plain
    return NoteEditorScreen(previewing: state)
        .preferredColorScheme(.dark)
}

#Preview("Menú de formato con selección") {
    NoteEditorScreen(previewing: EditorPreviewData.formatMenuWithSelection)
}

#Preview("Menú de formato sin selección") {
    NoteEditorScreen(previewing: EditorPreviewData.formatMenuTyping)
}

// MARK: Guardado manual (spec 016)

#Preview("Guardado manual · Sin cambios") {
    NoteEditorScreen(previewing: EditorPreviewData.manual(status: .saved, canSave: false))
}

#Preview("Guardado manual · Con cambios", arguments: NoteColor.allCases) { color in
    NoteEditorScreen(previewing: EditorPreviewData.manual(color: color))
}

#Preview("Guardado manual · Oscuro", arguments: NoteColor.allCases) { color in
    NoteEditorScreen(previewing: EditorPreviewData.manual(color: color))
        .preferredColorScheme(.dark)
}

#Preview("Guardado manual · Guardando") {
    NoteEditorScreen(previewing: EditorPreviewData.manual(canSave: false))
}

#Preview("Guardado manual · Fallo") {
    NoteEditorScreen(previewing: EditorPreviewData.manual(status: .failed))
}

#Preview("Guardado manual · Texto grande") {
    NoteEditorScreen(previewing: EditorPreviewData.manual())
        .dynamicTypeSize(.accessibility5)
}

#Preview("¿Guardar los cambios?") {
    NoteEditorScreen(previewing: EditorPreviewData.leaveDialog(offersSave: true))
}

#Preview("¿Guardar los cambios? · Nota vacía") {
    NoteEditorScreen(previewing: EditorPreviewData.leaveDialog(offersSave: false))
}
