import Domain
import SwiftUI
import UIKit

/// Campo del contenido: todo el texto en un `UITextView`, con las tareas como líneas con sangría
/// y una casilla superpuesta (spec 006, plan D-6, D-7; spec 007, plan D-7 a D-9, D-14).
///
/// `allowsEditingTextAttributes = false` hace que iOS no ofrezca formato en el menú de la
/// selección (spec 006, RF-21), ignore ⌘B/⌘I/⌘U (RF-22) y pegue sin el formato de origen (RF-23).
/// La vista solo traduce: el texto, el tipo de cada línea, la selección y los formatos activos
/// viven en `NoteEditorState`. No lee nunca los atributos del campo: el tachado de las tareas
/// completadas es solo visual (spec 007, RF-31).
struct FormattedTextView: UIViewRepresentable {
    let content: NoteContent
    /// Selección del estado; `nil` si el contenido no tiene el cursor.
    let selection: Range<Int>?
    let typingStyles: NoteTextStyles
    /// Tras deshacer o rehacer: dónde poner el cursor (spec 008, plan D-10).
    let cursorRequest: NoteEditorCursorRequest?
    let colors: Colors
    /// Teclado del tema de la app (spec 011, RF-18).
    let keyboardAppearance: UIKeyboardAppearance
    let undoManager: NoteEditorUndoManager
    let onTextChange: (String, Range<Int>, NoteEditOrigin) -> Void
    let onSelectionChange: (Range<Int>) -> Void
    let onFocusChange: (Bool) -> Void
    let onCheckboxTap: (Int) -> Void
    let onDeleteBackwardAtLineStart: (Int) -> Void
    /// Carga las imágenes; `nil` en previews: se ven como "Imagen no disponible" (spec 010).
    var imageLoader: NoteImageLoader? = nil
    var onDeleteImage: (NoteImageID) -> Void = { _ in }
    var onPasteImage: (Data) -> Void = { _ in }

    struct Colors {
        var text: Color
        /// Texto de las tareas completadas.
        var secondary: Color
        /// Borde de la casilla pendiente.
        var checkbox: Color
        /// Relleno de la casilla completada.
        var accent: Color
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> NoteContentView {
        let view = NoteContentView()
        let textView = view.textView
        textView.editorUndoManager = undoManager
        textView.allowsEditingTextAttributes = false
        textView.isScrollEnabled = false
        textView.backgroundColor = .clear
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.adjustsFontForContentSizeCategory = true
        textView.font = FormattedTextAttributes.baseFont
        // Sin esto, con el scroll desactivado se expande en horizontal (spec 006, T-01).
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.accessibilityIdentifier = NoteEditorAccessibilityID.content
        textView.accessibilityLabel = String(localized: "Contenido", bundle: .module)
        textView.delegate = context.coordinator
        textView.onDeleteBackwardAtLineStart = { [weak coordinator = context.coordinator] line in
            coordinator?.parent.onDeleteBackwardAtLineStart(line)
        }
        view.onCheckboxTap = { [weak coordinator = context.coordinator] line in
            coordinator?.parent.onCheckboxTap(line)
        }
        view.onDeleteImage = { [weak coordinator = context.coordinator] id in
            coordinator?.parent.onDeleteImage(id)
        }
        textView.onPasteImage = { [weak coordinator = context.coordinator] data in
            coordinator?.parent.onPasteImage(data)
        }
        context.coordinator.apply(self, to: view)
        view.textView.applyKeyboardAppearance(keyboardAppearance)
        return view
    }

    func updateUIView(_ view: NoteContentView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.apply(self, to: view)
        view.textView.applyKeyboardAppearance(keyboardAppearance)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: NoteContentView, context: Context) -> CGSize? {
        let width = proposal.width ?? UIView.layoutFittingExpandedSize.width
        let size = uiView.textView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(size.height, FormattedTextAttributes.baseFont.lineHeight))
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: FormattedTextView
        /// Cambios hechos desde el estado: sus avisos de delegado no son del usuario.
        private var isApplyingState = false
        /// Entre `shouldChangeTextIn` y `textViewDidChange`: la selección viaja con el texto.
        private var isEditingText = false
        /// Lo último que se pintó desde el estado.
        private var rendered: NoteContent?
        /// El usuario escribió desde el último pintado: si el estado coincide con el campo en
        /// texto y tipos de línea, lo escrito ya se ve bien (lleva los `typingAttributes`).
        private var userEditedSinceRender = false
        private var appliedCursorRequestID: Int?

        init(parent: FormattedTextView) {
            self.parent = parent
        }

        /// Lleva el estado al campo, reescribiéndolo solo si hace falta: reescribirlo en cada
        /// pulsación movería el cursor y rompería el texto en composición (dictado, teclados CJK).
        func apply(_ view: FormattedTextView, to container: NoteContentView) {
            isApplyingState = true
            defer { isApplyingState = false }
            let textView = container.textView
            let content = view.content
            let palette = palette(for: view)
            if textView.markedTextRange == nil, needsRender(content, in: textView) {
                textView.attributedText = FormattedTextAttributes.attributedString(
                    for: content, palette: palette, displayScale: textView.traitCollection.displayScale)
                rendered = content
                userEditedSinceRender = false
            }
            textView.lineStarts = content.lineRanges.map(\.lowerBound)
            textView.spokenText = NoteFormatOption.spokenText(of: content.text)
            if let selection = view.selection, textView.isFirstResponder,
                selection.upperBound <= textView.attributedText.length,
                textView.selectedRange != NSRange(selection)
            {
                // Tras convertir líneas o aplicar formato se mantiene la misma selección (spec 007, RF-13).
                textView.selectedRange = NSRange(selection)
            }
            textView.typingAttributes = typingAttributes(view, palette: palette, at: textView.selectedRange.location)
            container.update(tasks: tasks(of: content), palette: palette)
            container.update(images: images(of: content), loader: view.imageLoader)
            if let request = view.cursorRequest, request.id != appliedCursorRequestID {
                appliedCursorRequestID = request.id
                if case .content(let range) = request.cursor {
                    textView.focusAndReveal(range)
                    textView.typingAttributes = typingAttributes(view, palette: palette, at: range.lowerBound)
                }
            }
        }

        private func needsRender(_ content: NoteContent, in textView: UITextView) -> Bool {
            guard let rendered else { return true }
            if userEditedSinceRender, textView.text == content.text.plainText, rendered.lineKinds == content.lineKinds {
                self.rendered = content
                userEditedSinceRender = false
                return false
            }
            return rendered != content || textView.text != content.text.plainText
        }

        private func tasks(of content: NoteContent) -> [NoteContentView.Task] {
            zip(content.lineKinds, zip(content.lineRanges, content.lines)).enumerated().compactMap { line, element in
                let (kind, (range, text)) = element
                guard case .task(let isDone) = kind else { return nil }
                return NoteContentView.Task(line: line, offset: range.lowerBound, isDone: isDone, label: text.plainText)
            }
        }

        private func images(of content: NoteContent) -> [NoteContentView.Image] {
            zip(content.lineKinds, content.lineRanges).enumerated().compactMap { line, element in
                guard case .image(let image) = element.0 else { return nil }
                return NoteContentView.Image(line: line, offset: element.1.lowerBound, image: image)
            }
        }

        private func palette(for view: FormattedTextView) -> FormattedTextAttributes.Palette {
            FormattedTextAttributes.Palette(
                text: UIColor(view.colors.text),
                secondary: UIColor(view.colors.secondary),
                checkbox: UIColor(view.colors.checkbox),
                accent: UIColor(view.colors.accent)
            )
        }

        private func typingAttributes(
            _ view: FormattedTextView,
            palette: FormattedTextAttributes.Palette,
            at location: Int
        ) -> [NSAttributedString.Key: Any] {
            let line = view.content.line(at: location)
            let kind = view.content.lineKinds.indices.contains(line) ? view.content.lineKinds[line] : .text
            return FormattedTextAttributes.attributes(for: view.typingStyles, kind: kind, palette: palette)
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            parent.onFocusChange(true)
            parent.onSelectionChange(textView.selectedRange.intRange)
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            parent.onFocusChange(false)
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            isEditingText = true
            return true
        }

        func textViewDidChange(_ textView: UITextView) {
            isEditingText = false
            guard !isApplyingState else { return }
            userEditedSinceRender = true
            let origin = (textView as? EditorUITextView)?.pendingOrigin ?? .keyboard
            parent.onTextChange(textView.text, textView.selectedRange.intRange, origin)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !isApplyingState, !isEditingText, textView.isFirstResponder else { return }
            let range = textView.selectedRange.intRange
            let previous = parent.selection
            parent.onSelectionChange(range)
            // UIKit recalcula los `typingAttributes` a su manera al mover la selección (spec 006,
            // T-01): se vuelven a poner los del estado, con la misma regla que el ViewModel.
            let styles =
                previous == range
                ? parent.typingStyles
                : NoteFormatting.typingStyles(replacing: range, of: parent.content.text)
            let line = parent.content.line(at: range.lowerBound)
            let kind = parent.content.lineKinds.indices.contains(line) ? parent.content.lineKinds[line] : .text
            textView.typingAttributes = FormattedTextAttributes.attributes(
                for: styles, kind: kind, palette: palette(for: parent))
        }
    }
}

/// El campo de texto y las casillas de las tareas, hermanos para que VoiceOver los recorra
/// (spec 007, plan D-8, D-14).
final class NoteContentView: UIView {
    struct Task: Equatable {
        var line: Int
        var offset: Int
        var isDone: Bool
        var label: String
    }

    /// Imagen del contenido: su línea, el offset de su carácter U+FFFC y la imagen (spec 010).
    struct Image: Equatable {
        var line: Int
        var offset: Int
        var image: NoteImage
    }

    let textView = FormattedUITextView()
    var onCheckboxTap: (Int) -> Void = { _ in }
    var onDeleteImage: (NoteImageID) -> Void = { _ in }
    private var tasks: [Task] = []
    private var checkboxes: [UIButton] = []
    private var images: [Image] = []
    private var imageTiles: [NoteImageTileView] = []
    private var imageLoader: NoteImageLoader?
    private var palette: FormattedTextAttributes.Palette?

    /// Lado de la zona táctil de cada casilla (RNF de tamaño táctil).
    static let checkboxSize: CGFloat = 44

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(textView)
        textView.onLayout = { [weak self] in self?.setNeedsLayout() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) no se usa")
    }

    func update(tasks: [Task], palette: FormattedTextAttributes.Palette) {
        guard tasks != self.tasks || palette != self.palette else { return }
        self.tasks = tasks
        self.palette = palette
        while checkboxes.count < tasks.count {
            let button = UIButton(type: .custom)
            button.addAction(
                UIAction { [weak self, weak button] _ in
                    guard let self, let button, let index = self.checkboxes.firstIndex(of: button) else { return }
                    self.checkboxTapped(index)
                },
                for: .touchUpInside
            )
            addSubview(button)
            checkboxes.append(button)
        }
        while checkboxes.count > tasks.count {
            checkboxes.removeLast().removeFromSuperview()
        }
        for (button, task) in zip(checkboxes, tasks) {
            configure(button, for: task, palette: palette)
        }
        updateAccessibilityElements()
        setNeedsLayout()
    }

    /// Una vista por imagen sobre su hueco del texto (plan 010, D-12). Se reutilizan por posición
    /// y solo se recargan si cambia la imagen o su ancho.
    func update(images: [Image], loader: NoteImageLoader?) {
        guard images != self.images || loader !== imageLoader else { return }
        self.images = images
        imageLoader = loader
        while imageTiles.count < images.count, let first = images.dropFirst(imageTiles.count).first {
            let tile = NoteImageTileView(noteImage: first.image)
            tile.onDelete = { [weak self] id in self?.onDeleteImage(id) }
            addSubview(tile)
            imageTiles.append(tile)
        }
        while imageTiles.count > images.count {
            imageTiles.removeLast().removeFromSuperview()
        }
        for (tile, image) in zip(imageTiles, images) {
            tile.configure(noteImage: image.image, identifier: NoteEditorAccessibilityID.image(image.line))
        }
        updateAccessibilityElements()
        setNeedsLayout()
    }

    /// VoiceOver recorre el texto, las casillas y las imágenes (spec 007, D-14; spec 010, D-22).
    private func updateAccessibilityElements() {
        accessibilityElements = [textView] + checkboxes + imageTiles
    }

    private func configure(_ button: UIButton, for task: Task, palette: FormattedTextAttributes.Palette) {
        let configuration = UIImage.SymbolConfiguration(textStyle: .body)
        let image = UIImage(
            systemName: task.isDone ? "checkmark.square.fill" : "square", withConfiguration: configuration)
        button.setImage(image, for: .normal)
        button.tintColor = task.isDone ? palette.accent : palette.checkbox
        button.accessibilityIdentifier = NoteEditorAccessibilityID.taskCheckbox(task.line)
        // Etiqueta: el texto de la tarea; valor: su estado (spec 007, RF-48, RF-49).
        button.accessibilityLabel = task.label
        button.accessibilityValue = Self.stateName(isDone: task.isDone)
        button.accessibilityTraits = .button
    }

    private func checkboxTapped(_ index: Int) {
        guard tasks.indices.contains(index) else { return }
        let task = tasks[index]
        onCheckboxTap(task.line)
        // VoiceOver no relee el valor del botón enfocado al cambiar: se anuncia (spec 007, RF-51).
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: Self.stateName(isDone: !task.isDone))
        }
    }

    private static func stateName(isDone: Bool) -> String {
        isDone ? String(localized: "completada", bundle: .module) : String(localized: "pendiente", bundle: .module)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        textView.frame = bounds
        let size = Self.checkboxSize
        for (button, task) in zip(checkboxes, tasks) {
            guard let position = textView.position(from: textView.beginningOfDocument, offset: task.offset) else {
                continue
            }
            let caret = textView.caretRect(for: position)
            // Casilla de 20 pt pegada al borde izquierdo, como en el Figma `4:1656`: centro a 10 pt.
            let centerX: CGFloat = 10
            button.frame = CGRect(x: centerX - size / 2, y: caret.midY - size / 2, width: size, height: size)
        }
        let scale = traitCollection.displayScale
        for (tile, image) in zip(imageTiles, images) {
            guard let start = textView.position(from: textView.beginningOfDocument, offset: image.offset),
                let end = textView.position(from: start, offset: 1),
                let range = textView.textRange(from: start, to: end)
            else { continue }
            let rect = textView.firstRect(for: range)
            guard !rect.isNull, !rect.isInfinite, rect.width > 0 else { continue }
            // Del carácter solo cuentan el origen y el ancho: el alto puede incluir la parte de la
            // fuente bajo la línea base. El alto es el que reserva el adjunto (RF-26).
            let aspect = CGFloat(image.image.pixelHeight) / CGFloat(max(image.image.pixelWidth, 1))
            let height = (rect.width * aspect).rounded(.up)
            let frame = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: height)
            tile.frame = textView.convert(frame, to: self).integral
            tile.load(with: imageLoader, scale: scale)
        }
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        textView.sizeThatFits(size)
    }
}

/// `UITextView` del contenido.
/// - Su valor accesible antepone las palabras del formato a cada tramo (spec 006, RF-34, D-12).
/// - Borrar al inicio de una línea lo decide el ViewModel (spec 007, RF-17, D-6).
final class FormattedUITextView: EditorUITextView {
    var spokenText = ""
    /// Offset de inicio de cada línea del contenido.
    var lineStarts: [Int] = []
    var onDeleteBackwardAtLineStart: (Int) -> Void = { _ in }
    var onLayout: () -> Void = {}
    var onPasteImage: (Data) -> Void = { _ in }

    /// Pegar una imagen la inserta en el contenido; si no hay imagen, se pega el texto como
    /// siempre (spec 010, RF-13, RF-15; plan D-18).
    override func paste(_ sender: Any?) {
        let pasteboard = UIPasteboard.general
        // Con imagen y texto a la vez (por ejemplo, copiada de Safari), gana la imagen (RF-13).
        if pasteboard.hasImages,
            let type = NotePasteboardImage.preferredType(among: pasteboard.types),
            let data = pasteboard.data(forPasteboardType: type)
        {
            onPasteImage(data)
            return
        }
        super.paste(sender)
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)), UIPasteboard.general.hasImages { return true }
        return super.canPerformAction(action, withSender: sender)
    }

    override var accessibilityValue: String? {
        get { spokenText }
        set { super.accessibilityValue = newValue }
    }

    override func deleteBackward() {
        let selection = selectedRange
        if markedTextRange == nil, selection.length == 0, let line = lineStarts.firstIndex(of: selection.location) {
            onDeleteBackwardAtLineStart(line)
            return
        }
        super.deleteBackward()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout()
    }
}
