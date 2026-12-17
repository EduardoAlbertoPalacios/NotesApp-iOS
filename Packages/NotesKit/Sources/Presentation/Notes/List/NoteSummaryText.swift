import Domain
import SwiftUI
import UIKit

/// Dibuja el resumen de una nota en un solo `Text` de cuatro líneas como máximo (spec 012, RF-18,
/// RF-19; plan D-10). Mismo tipo de letra, formato y casillas que `NoteCardView` (RF-31).
struct NoteSummaryText: View {
    let blocks: [NoteBlock]

    static let maxLines = 4

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Ancho de la línea, para saber qué tareas caben enteras; `nil` hasta medirlo.
    @State private var width: CGFloat?

    var body: some View {
        let measure = NoteTaskMeasure(dynamicTypeSize: dynamicTypeSize)
        let summary = NoteSummary(blocks: blocks) { task in
            guard let width else { return true }
            return measure.width(of: task) <= width
        }
        if !summary.isEmpty {
            text(summary)
                .font(.subheadline)
                .lineLimit(Self.maxLines)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }, action: { width = $0 })
        }
    }

    /// Une las piezas sin escribir un literal: así no se añade una clave sin texto, como `%@%@`, a
    /// `Localizable.xcstrings`.
    private func text(_ summary: NoteSummary) -> Text {
        var interpolation = LocalizedStringKey.StringInterpolation(
            literalCapacity: 0, interpolationCount: summary.pieces.count)
        for piece in summary.pieces {
            interpolation.appendInterpolation(text(piece))
            if case .checkbox = piece {
                // De no separación: la casilla nunca se queda sola al final de una línea.
                interpolation.appendInterpolation(Text(verbatim: "\u{00A0}"))
            }
        }
        // Por referencia al `init` y no con una llamada directa: el extractor de textos de Xcode
        // analiza la llamada y, con este bucle, agota la memoria y la compilación falla sin mensaje.
        let makeKey = LocalizedStringKey.init(stringInterpolation:)
        return Text(makeKey(interpolation))
    }

    private func text(_ piece: NoteSummary.Piece) -> Text {
        switch piece {
        case .checkbox(let isDone):
            Text(Image(systemName: isDone ? "checkmark.square.fill" : "square"))
        case .text(let text): Text(text.attributedString)
        case .task(let task): Text(task.attributedString)
        case .gap: Text(verbatim: "    ")
        case .lineBreak: Text(verbatim: "\n")
        }
    }
}

/// Ancho de una tarea con su casilla en una sola línea, con el tipo de letra de la tarjeta.
struct NoteTaskMeasure {
    private let font: UIFont
    private let boldFont: UIFont
    private let checkboxWidth: CGFloat

    init(dynamicTypeSize: DynamicTypeSize) {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        font = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traits)
        let descriptor = font.fontDescriptor.withSymbolicTraits(.traitBold) ?? font.fontDescriptor
        boldFont = UIFont(descriptor: descriptor, size: 0)
        let symbol = UIImage(systemName: "square", withConfiguration: UIImage.SymbolConfiguration(font: font))
        // Con margen: si la medida se queda corta, la tarea se partiría por cualquier letra.
        checkboxWidth = (symbol?.size.width ?? font.pointSize) + font.pointSize / 2
    }

    func width(of task: NoteTask) -> CGFloat {
        task.text.runs.reduce(checkboxWidth) { width, run in
            let font = run.styles.contains(.bold) ? boldFont : font
            return width + (run.text as NSString).size(withAttributes: [.font: font]).width
        }
    }
}
