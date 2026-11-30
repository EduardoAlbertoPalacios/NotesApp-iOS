import Domain
import SwiftUI

/// Hoja para elegir el color de una nota (spec 005, D-8, D-18; Figma 40:1115 y 4:1710).
///
/// No guarda la selección: la recibe en `selected` y avisa con `onSelect`, `onApply` y `onClose`.
/// Quien la presenta guarda la selección provisional en su `State` (`colorSheet`, D-9).
struct NoteColorSheet: View {
    let title: String
    let description: String
    /// Título de la tarjeta de muestra: el de la nota ("Sin título" si está vacío) o "Nota nueva".
    let previewTitle: String
    let selected: NoteColor
    let onSelect: (NoteColor) -> Void
    let onApply: () -> Void
    let onClose: () -> Void

    /// Altura medida del contenido, para ajustar la hoja (dato de maquetación, no de negocio).
    @State private var contentHeight: CGFloat = 520

    private static let rows: [[NoteColor]] = [
        Array(NoteColor.allCases.prefix(4)),
        Array(NoteColor.allCases.dropFirst(4)),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                options
                preview
                applyButton
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                contentHeight = height
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.sheetBackground)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Palette.sheetTitle)
                    .accessibilityAddTraits(.isHeader)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(Palette.surface, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Cerrar", bundle: .module))
            .accessibilityIdentifier(NoteColorSheetAccessibilityID.closeColorSheetButton)
        }
    }

    private var options: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 16) {
            ForEach(Self.rows, id: \.self) { row in
                GridRow(alignment: .top) {
                    ForEach(row, id: \.self) { color in
                        option(color)
                    }
                }
            }
        }
    }

    private func option(_ color: NoteColor) -> some View {
        let isSelected = color == selected
        return Button {
            onSelect(color)
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle().fill(color.fill)
                    Circle()
                        .strokeBorder(
                            isSelected ? Palette.swatchSelectedBorder : Palette.swatchBorder,
                            lineWidth: isSelected ? 2 : 1
                        )
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(color.onFill)
                    } else if color == .plain {
                        // "Sin color": barra diagonal, como en el diseño.
                        Image(systemName: "line.diagonal")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .frame(width: 50, height: 50)
                Text(color.localizedName)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Palette.swatchSelectedLabel : Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(color.localizedName))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(NoteColorSheetAccessibilityID.colorOption(color))
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(previewTitle)
                .font(.headline)
                .foregroundStyle(selected.onFill)
                .lineLimit(1)
                .truncationMode(.tail)
            Text("Así se verá en tus notas · \(selected.localizedName)", bundle: .module)
                .font(.footnote)
                .foregroundStyle(selected.onFillSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 73, alignment: .leading)
        .background(selected.fill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(NoteColorSheetAccessibilityID.colorPreview)
    }

    private var applyButton: some View {
        Button(action: onApply) {
            Text("Aplicar color", bundle: .module)
                .font(.headline)
                .foregroundStyle(Palette.onCard)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Palette.accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(NoteColorSheetAccessibilityID.applyColorButton)
    }
}

// MARK: - Previews

private struct NoteColorSheetPreview: View {
    var selected: NoteColor = .aqua
    var previewTitle = "Ideas sueltas"
    var colorScheme: ColorScheme = .light
    var dynamicTypeSize: DynamicTypeSize = .large

    var body: some View {
        Palette.background
            .ignoresSafeArea()
            .sheet(isPresented: .constant(true)) {
                NoteColorSheet(
                    title: "Color de la nota",
                    description: "Dale a cada idea su propio color.",
                    previewTitle: previewTitle,
                    selected: selected,
                    onSelect: { _ in },
                    onApply: {},
                    onClose: {}
                )
                .dynamicTypeSize(dynamicTypeSize)
                .preferredColorScheme(colorScheme)
            }
            .preferredColorScheme(colorScheme)
    }
}

#Preview("Cielo") {
    NoteColorSheetPreview()
}

#Preview("Cielo · oscuro") {
    NoteColorSheetPreview(colorScheme: .dark)
}

#Preview("Sin color") {
    NoteColorSheetPreview(selected: .plain)
}

#Preview("Sin color · oscuro") {
    NoteColorSheetPreview(selected: .plain, colorScheme: .dark)
}

#Preview("Texto grande") {
    NoteColorSheetPreview(selected: .sand, dynamicTypeSize: .accessibility2)
}

#Preview("Título largo") {
    NoteColorSheetPreview(
        selected: .lavender,
        previewTitle: "Lista de la compra para la cena del sábado con toda la familia y los amigos"
    )
}
