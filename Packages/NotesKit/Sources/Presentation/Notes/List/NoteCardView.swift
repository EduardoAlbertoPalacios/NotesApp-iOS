import Domain
import SwiftUI

struct NoteCardView: View {
    let note: Note
    let dateText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                Text(note.displayTitle)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(note.color.onFill)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if note.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.footnote)
                        .foregroundStyle(note.color.onFill)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(note.blocks.enumerated()), id: \.offset) { _, block in
                    blockView(block)
                }
            }
            Text(dateText)
                .font(.caption)
                .foregroundStyle(note.color.onFillSecondary)
                .padding(.top, 8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(note.color.fill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        // Una sola parada de VoiceOver por tarjeta, con el estado de cada tarea en la lectura (RF-40 a RF-42).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(NoteCardAccessibility.label(for: note, dateText: dateText))
    }

    @ViewBuilder
    private func blockView(_ block: NoteBlock) -> some View {
        switch block {
        case .text(let text):
            Text(text.attributedString)
                .font(.subheadline)
                .foregroundStyle(note.color.onFill)
                .fixedSize(horizontal: false, vertical: true)
        case .task(let task):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: task.isDone ? "checkmark.square.fill" : "square")
                    .font(.subheadline)
                Text(task.attributedString)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(note.color.onFill)
        case .image(let image):
            // Otra imagen en el mismo sitio empieza su carga desde cero.
            NoteCardImageView(image: image)
                .id(image.id)
        }
    }
}

extension Note {
    /// Título visible: una nota sin título se muestra como "Sin título" (spec 002, RF-34).
    var displayTitle: String {
        title.isEmpty ? String(localized: "Sin título", bundle: .module) : title
    }
}

/// Texto que lee VoiceOver para una tarjeta.
enum NoteCardAccessibility {
    /// - Parameters:
    ///   - dateText: última parte: la fecha o, en la papelera, los días que faltan (spec 014, RF-68).
    ///   - includesCategory: solo en la vista "Lista", que muestra la etiqueta (spec 012, RF-49).
    static func label(for note: Note, dateText: String?, includesCategory: Bool = false) -> String {
        var parts = [note.displayTitle]
        if note.isPinned {
            parts.append(String(localized: "Fijada", bundle: .module))
        }
        if includesCategory, let category = note.category {
            parts.append(category.title)
        }
        for block in note.blocks {
            switch block {
            case .text(let text):
                parts.append(text.plainText)
            case .task(let task):
                let status = task.isDone
                    ? String(localized: "completada", bundle: .module)
                    : String(localized: "pendiente", bundle: .module)
                parts.append(String(localized: "\(task.text.plainText), \(status)", bundle: .module))
            case .image:
                // Spec 010, RF-59.
                parts.append(String(localized: "Imagen", bundle: .module))
            }
        }
        if let dateText { parts.append(dateText) }
        let separator = String(
            localized: "noteCard.accessibility.separator",
            defaultValue: ". ",
            bundle: .module,
            comment: "Separa las partes que lee VoiceOver en una tarjeta"
        )
        return parts.joined(separator: separator)
    }
}

// MARK: - Previews

private enum NoteCardPreviewData {
    static func note(_ color: NoteColor) -> Note {
        Note(
            title: "Ideas sueltas",
            blocks: [
                .text("Probar la receta de pan de masa madre."),
                .task(NoteTask(text: "Comprar harina", isDone: true)),
            ],
            color: color,
            isPinned: true,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000),
            sequence: 0
        )
    }

    /// Nota con tareas con formato, pendientes y completadas (spec 007, RF-44, RF-45).
    static func tasks(_ color: NoteColor) -> Note {
        Note(
            title: "La compra",
            blocks: [
                .task(
                    NoteTask(text: NoteText(runs: [NoteTextRun("Tomates "), NoteTextRun("maduros", styles: .bold)]))
                ),
                .task(NoteTask(text: NoteText(runs: [NoteTextRun("Pan", styles: .underline)]), isDone: true)),
                .task(NoteTask(text: "Café", isDone: true)),
            ],
            color: color,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000),
            sequence: 2
        )
    }

    @MainActor static var taskCards: some View {
        VStack(spacing: 12) {
            ForEach(NoteColor.allCases, id: \.self) { color in
                NoteCardView(note: tasks(color), dateText: "Hoy, 9:41")
            }
        }
        .padding()
        .background(Palette.background)
    }

    /// Nota con negrita, subrayado y tachado (spec 006, RF-31).
    static func formatted(_ color: NoteColor) -> Note {
        Note(
            title: "Reunión de equipo",
            blocks: [
                .text(
                    NoteText(runs: [
                        NoteTextRun("Lanzamiento: ", styles: .bold),
                        NoteTextRun("viernes 12", styles: [.bold, .underline]),
                        NoteTextRun("\nRevisar textos", styles: .strikethrough),
                        NoteTextRun("\nPreparar prototipo"),
                    ])
                )
            ],
            color: color,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000),
            sequence: 1
        )
    }

    @MainActor static var formattedCards: some View {
        VStack(spacing: 12) {
            ForEach(NoteColor.allCases, id: \.self) { color in
                NoteCardView(note: formatted(color), dateText: "Hoy, 9:41")
            }
        }
        .padding()
        .background(Palette.background)
    }

    @MainActor static var cards: some View {
        HStack(alignment: .top, spacing: 12) {
            NoteCardView(note: note(.plain), dateText: "Hoy, 9:41")
            NoteCardView(note: note(.sand), dateText: "Hoy, 9:41")
        }
        .padding()
        .background(Palette.background)
    }
}

#Preview("Tarjetas Sin color y Arena") {
    NoteCardPreviewData.cards
}

#Preview("Tarjetas Sin color y Arena · oscuro") {
    NoteCardPreviewData.cards
        .preferredColorScheme(.dark)
}

#Preview("Tarjetas con formato") {
    ScrollView { NoteCardPreviewData.formattedCards }
}

#Preview("Tarjetas con formato · oscuro") {
    ScrollView { NoteCardPreviewData.formattedCards }
        .preferredColorScheme(.dark)
}

#Preview("Tarjetas con tareas") {
    ScrollView { NoteCardPreviewData.taskCards }
}

#Preview("Tarjetas con tareas · oscuro") {
    ScrollView { NoteCardPreviewData.taskCards }
        .preferredColorScheme(.dark)
}

// MARK: Imágenes (spec 010)

extension NoteCardPreviewData {
    fileprivate static func withImages(_ color: NoteColor) -> Note {
        Note(
            title: "Pizarra del lunes",
            blocks: NoteImagePreviewSupport.content.blocks,
            color: color,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000),
            sequence: 1
        )
    }

    @MainActor fileprivate static var imageCards: some View {
        HStack(alignment: .top, spacing: 12) {
            NoteCardView(note: withImages(.plain), dateText: "Hoy, 9:41")
            NoteCardView(note: withImages(.sand), dateText: "Hoy, 9:41")
        }
        .padding()
        .background(Palette.background)
    }
}

#Preview("Tarjetas con imágenes") {
    ScrollView { NoteCardPreviewData.imageCards }
        .environment(\.noteImageLoader, NoteImagePreviewSupport.loader)
}

#Preview("Tarjetas con imágenes · oscuro") {
    ScrollView { NoteCardPreviewData.imageCards }
        .environment(\.noteImageLoader, NoteImagePreviewSupport.loader)
        .preferredColorScheme(.dark)
}

#Preview("Tarjetas con imagen no disponible") {
    // Sin cargador: las imágenes se ven como "Imagen no disponible" (RF-56).
    ScrollView { NoteCardPreviewData.imageCards }
}
