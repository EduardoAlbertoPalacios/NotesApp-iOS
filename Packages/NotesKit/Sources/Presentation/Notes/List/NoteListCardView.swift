import Domain
import SwiftUI

/// Tarjeta de "Mis notas" en la vista "Lista" (spec 012, RF-17 a RF-31; Figma 55:880 claro y
/// 62:311 oscuro): primera imagen, título, resumen de cuatro líneas y pie. También es la de la
/// papelera, que solo cambia el pie (spec 014, RF-24, plan D-20).
struct NoteListCardView: View {
    enum Footer: Equatable {
        /// Categoría y fecha de última edición, en "Mis notas" (spec 012, RF-23 a RF-26).
        case edited(String)
        /// Días que faltan para que se elimine, o `nil` con el plazo "Nunca" (spec 014, RF-25).
        case trash(String?)
    }

    let note: Note
    let footer: Footer

    private static let cornerRadius: CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let image = note.firstImage {
                // Pegada a los bordes: la recortan las esquinas de la tarjeta. Otra imagen en el
                // mismo sitio empieza su carga desde cero.
                NoteCardImageView(image: image, cornerRadius: 0)
                    .id(image.id)
            }
            VStack(alignment: .leading, spacing: 12) {
                title
                NoteSummaryText(blocks: note.blocks)
                    .foregroundStyle(note.color.onFill)
                footerView
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(note.color.fill)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        // Una parada de VoiceOver por tarjeta, con el contenido completo aunque se vea recortado (RF-48, RF-49).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        switch footer {
        case .edited(let dateText):
            NoteCardAccessibility.label(for: note, dateText: dateText, includesCategory: true)
        case .trash(let daysLeftText):
            NoteCardAccessibility.label(for: note, dateText: daysLeftText)
        }
    }

    private var title: some View {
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
    }

    @ViewBuilder
    private var footerView: some View {
        switch footer {
        case .edited(let dateText):
            editedFooter(dateText)
        case .trash(let daysLeftText?):
            // `onFill`, como la etiqueta: el gris no llega a 4,5:1 sobre Rosa (plan 012, D-14).
            Text(daysLeftText)
                .font(.caption)
                .foregroundStyle(note.color.onFill)
        case .trash(nil):
            EmptyView()
        }
    }

    /// Etiqueta a la izquierda y fecha a la derecha; si no caben juntas, la fecha va debajo (RF-23 a RF-26).
    private func editedFooter(_ dateText: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                categoryTag
                Spacer(minLength: 0)
                date(dateText)
            }
            VStack(alignment: .leading, spacing: 8) {
                categoryTag
                date(dateText)
            }
        }
    }

    @ViewBuilder
    private var categoryTag: some View {
        if let category = note.category {
            // `onFill` y no el color secundario: el gris no llega a 4,5:1 sobre Rosa (plan D-14).
            Text(category.title)
                .font(.caption)
                .foregroundStyle(note.color.onFill)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .overlay(Capsule().strokeBorder(note.color.onFill.opacity(0.5)))
        }
    }

    private func date(_ dateText: String) -> some View {
        Text(dateText)
            .font(.caption)
            .foregroundStyle(note.color.onFillSecondary)
    }
}

// MARK: - Previews

private enum PreviewData {
    static func note(
        _ title: String,
        _ blocks: [NoteBlock],
        color: NoteColor = .aqua,
        category: NoteCategory? = .work,
        isPinned: Bool = false
    ) -> Note {
        Note(
            title: title, blocks: blocks, color: color, category: category, isPinned: isPinned,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000), sequence: 0)
    }

    static func task(_ text: String, done: Bool = false) -> NoteBlock {
        .task(NoteTask(text: NoteText(text), isDone: done))
    }

    static let longText = String(repeating: "Texto largo que sigue y sigue. ", count: 12)
    static let shopping = [task("Tomates"), task("Leche de avena"), task("Pan integral", done: true), task("Café")]
    static let formatted = NoteBlock.text(
        NoteText(runs: [
            NoteTextRun("Lanzamiento: ", styles: .bold), NoteTextRun("viernes 12", styles: [.bold, .underline]),
            NoteTextRun("\nRevisar textos", styles: .strikethrough),
        ]))
    /// Sin cargador, como una imagen dañada: "Imagen no disponible" (RF-30).
    static let photo = NoteBlock.image(NoteImagePreviewSupport.landscape)

    static let texts = [
        note("Reunión de equipo", [formatted], isPinned: true),
        note("Texto largo", [.text(NoteText(longText))], color: .yellow, category: .personal),
        note("Cuarta línea en blanco", [.text("Uno\nDos\nTres\n\nCinco")], color: .sand, category: nil),
        note("Un título muy largo que ocupa más de una línea de la tarjeta", [], color: .mint),
        note("", [.text("Nota sin título")], color: .plain, category: nil),
    ]

    static let tasks = [
        note("La compra", shopping, color: .pink, category: .personal),
        note("Mezcla", [.text("Para el sábado:")] + shopping + [.text("Y algo más"), .text("No se ve")]),
        note(
            "Tarea larga",
            [
                task("Corta"), task("Comprar todo lo necesario para la cena del sábado con la familia y los vecinos"),
                task("Otra", done: true), task("Más"),
            ], color: .lavender),
    ]

    static let images = [
        note("Con foto", [.text("Pizarra del lunes"), photo, .text("Pasar a limpio")], color: .peach),
        note(
            "Varias fotos",
            [.image(NoteImagePreviewSupport.portrait), photo], color: .lavender, category: nil),
    ]

    static let colors = NoteColor.allCases.map { note($0.rawValue, shopping, color: $0) }

    @MainActor static func cards(_ notes: [Note]) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(notes) { NoteListCardView(note: $0, footer: .edited("Hoy, 9:41")) }
            }
            .padding(24)
        }
        .background(Palette.background)
    }
}

#Preview("Textos") { PreviewData.cards(PreviewData.texts) }

#Preview("Textos · oscuro") { PreviewData.cards(PreviewData.texts).preferredColorScheme(.dark) }

#Preview("Tareas") { PreviewData.cards(PreviewData.tasks) }

#Preview("Tareas · oscuro") { PreviewData.cards(PreviewData.tasks).preferredColorScheme(.dark) }

#Preview("Imágenes") {
    PreviewData.cards(PreviewData.images).environment(\.noteImageLoader, NoteImagePreviewSupport.loader)
}

#Preview("Imágenes · oscuro") {
    PreviewData.cards(PreviewData.images).environment(\.noteImageLoader, NoteImagePreviewSupport.loader)
        .preferredColorScheme(.dark)
}

#Preview("Imagen no disponible") { PreviewData.cards(PreviewData.images) }

#Preview("Ocho colores") { PreviewData.cards(PreviewData.colors) }

#Preview("Ocho colores · oscuro") { PreviewData.cards(PreviewData.colors).preferredColorScheme(.dark) }

#Preview("Tareas · texto grande") { PreviewData.cards(PreviewData.tasks).dynamicTypeSize(.accessibility3) }

#Preview("Textos · texto grande") { PreviewData.cards(PreviewData.texts).dynamicTypeSize(.accessibility3) }
