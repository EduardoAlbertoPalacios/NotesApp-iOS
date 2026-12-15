import Domain
import UIKit

/// Adjunto del carácter U+FFFC de una imagen: no dibuja nada, solo reserva su hueco en el texto.
/// La imagen la pinta encima `NoteImageTileView` (plan 010, D-12).
final class NoteImageAttachment: NSTextAttachment {
    let noteImage: NoteImage
    /// Escala de la pantalla: una imagen más estrecha que el contenido se ve a su tamaño natural.
    private let displayScale: CGFloat

    init(noteImage: NoteImage, displayScale: CGFloat) {
        self.noteImage = noteImage
        self.displayScale = max(displayScale, 1)
        super.init(data: nil, ofType: nil)
        // Sin imagen, TextKit dibujaría su icono de archivo: una imagen vacía no pinta nada.
        image = UIImage()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) no se usa")
    }

    /// El ancho del contenido, o el de la imagen si es menor, con el alto proporcional (RF-26 a RF-28).
    func size(forLineWidth lineWidth: CGFloat) -> CGSize {
        let naturalWidth = CGFloat(noteImage.pixelWidth) / displayScale
        let width = max(1, min(lineWidth, naturalWidth))
        let aspect = CGFloat(noteImage.pixelHeight) / CGFloat(max(noteImage.pixelWidth, 1))
        return CGSize(width: width, height: (width * aspect).rounded(.up))
    }

    override func attachmentBounds(
        for attributes: [NSAttributedString.Key: Any],
        location: any NSTextLocation,
        textContainer: NSTextContainer?,
        proposedLineFragment: CGRect,
        position: CGPoint
    ) -> CGRect {
        CGRect(origin: .zero, size: size(forLineWidth: proposedLineFragment.width))
    }

    override func attachmentBounds(
        for textContainer: NSTextContainer?,
        proposedLineFragment lineFrag: CGRect,
        glyphPosition position: CGPoint,
        characterIndex charIndex: Int
    ) -> CGRect {
        CGRect(origin: .zero, size: size(forLineWidth: lineFrag.width))
    }
}

/// Imagen dibujada sobre su hueco del contenido, con el menú "Eliminar imagen" y su elemento de
/// VoiceOver (plan 010, D-12, D-14, D-21, D-22). Tocarla no hace nada (RF-35).
final class NoteImageTileView: UIView, UIContextMenuInteractionDelegate {
    private(set) var noteImage: NoteImage
    var onDelete: (NoteImageID) -> Void = { _ in }

    private let imageView = UIImageView()
    private let unavailableView = UIStackView()
    private var loadTask: Task<Void, Never>?
    private var loadedKey: String?

    static let cornerRadius: CGFloat = 12

    init(noteImage: NoteImage) {
        self.noteImage = noteImage
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerRadius = Self.cornerRadius
        layer.cornerCurve = .continuous
        backgroundColor = UIColor.secondarySystemFill
        imageView.contentMode = .scaleAspectFill
        imageView.frame = bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(imageView)
        configureUnavailableView()
        addInteraction(UIContextMenuInteraction(delegate: self))
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Imagen", bundle: .module)
        accessibilityTraits = .image
        accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: String(localized: "Eliminar imagen", bundle: .module)) {
                [weak self] _ in
                guard let self else { return false }
                self.onDelete(self.noteImage.id)
                return true
            }
        ]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) no se usa")
    }

    func configure(noteImage: NoteImage, identifier: String) {
        if noteImage != self.noteImage {
            // La vista se reutiliza para otra imagen: la carga anterior ya no vale.
            loadTask?.cancel()
            self.noteImage = noteImage
            loadedKey = nil
            imageView.image = nil
        }
        accessibilityIdentifier = identifier
    }

    /// Carga la imagen al ancho que ocupa. Si no se puede, muestra "Imagen no disponible" (RF-56).
    func load(with loader: NoteImageLoader?, scale: CGFloat) {
        let width = bounds.width
        guard width > 0 else { return }
        let key = "\(noteImage.id.rawValue.uuidString)-\(Int(width))"
        guard key != loadedKey else { return }
        loadedKey = key
        loadTask?.cancel()
        guard let loader else {
            showUnavailable()
            return
        }
        let image = noteImage
        loadTask = Task { [weak self] in
            let result = await loader.image(for: image, pointWidth: width, scale: scale)
            guard !Task.isCancelled, let self else { return }
            if let result {
                self.imageView.image = result
                self.unavailableView.isHidden = true
            } else {
                self.showUnavailable()
            }
        }
    }

    private func showUnavailable() {
        imageView.image = nil
        unavailableView.isHidden = false
    }

    private func configureUnavailableView() {
        let icon = UIImageView(image: UIImage(systemName: "photo"))
        icon.tintColor = .secondaryLabel
        let label = UILabel()
        label.text = String(localized: "Imagen no disponible", bundle: .module)
        label.font = .preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        label.textAlignment = .center
        unavailableView.addArrangedSubview(icon)
        unavailableView.addArrangedSubview(label)
        unavailableView.axis = .vertical
        unavailableView.alignment = .center
        unavailableView.spacing = 4
        unavailableView.isHidden = true
        unavailableView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(unavailableView)
        NSLayoutConstraint.activate([
            unavailableView.centerXAnchor.constraint(equalTo: centerXAnchor),
            unavailableView.centerYAnchor.constraint(equalTo: centerYAnchor),
            unavailableView.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
        ])
    }

    deinit {
        loadTask?.cancel()
    }

    // MARK: - UIContextMenuInteractionDelegate

    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        configurationForMenuAtLocation location: CGPoint
    ) -> UIContextMenuConfiguration? {
        UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            let delete = UIAction(
                title: String(localized: "Eliminar imagen", bundle: .module),
                image: UIImage(systemName: "trash"),
                attributes: .destructive
            ) { _ in
                guard let self else { return }
                self.onDelete(self.noteImage.id)
            }
            delete.accessibilityIdentifier = NoteEditorAccessibilityID.deleteImageMenuItem
            return UIMenu(children: [delete])
        }
    }
}
