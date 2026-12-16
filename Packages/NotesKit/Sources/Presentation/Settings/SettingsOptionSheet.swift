import SwiftUI

/// Hoja de "Ajustes" para elegir una opción (specs 011 y 012): asa, título y una fila por opción,
/// sin descripción, sin botón de cerrar y sin vista previa. La usan `ThemeSheet` y `NotesViewSheet`,
/// para que las dos se vean igual. Colores de la hoja de color del Figma (40:1115 claro, 4:1710 oscuro).
///
/// No guarda nada: muestra `selected` y avisa con `onSelect`; quien la presenta la cierra.
struct SettingsOptionSheet<Option: Hashable>: View {
    let title: String
    let options: [Option]
    let selected: Option
    let name: (Option) -> String
    let identifier: String
    let optionIdentifier: (Option) -> String
    let onSelect: (Option) -> Void

    /// Altura medida del contenido, para ajustar la hoja (dato de maquetación, no de negocio).
    @State private var contentHeight: CGFloat = 220

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.sheetTitle)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 8)
                VStack(spacing: 0) {
                    ForEach(options, id: \.self) { value in
                        option(value)
                    }
                }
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
        .accessibilityIdentifier(identifier)
    }

    /// Nombre a la izquierda y marca a la derecha en la elegida (spec 011, RF-6 a RF-8; spec 012, RF-9, RF-10). Zona táctil de toda
    /// la fila, de al menos 44 pt de alto.
    private func option(_ value: Option) -> some View {
        let isSelected = value == selected
        return Button {
            onSelect(value)
        } label: {
            HStack(spacing: 12) {
                Text(name(value))
                    .font(.body.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Palette.swatchSelectedLabel : Palette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.swatchSelectedLabel)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 14)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(optionIdentifier(value))
    }
}
