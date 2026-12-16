import Domain
import SwiftUI

/// Hoja "Tema" (spec 011, plan D-10, D-13). Estructura de la captura de Android: asa, título y una
/// fila por opción, sin descripción, sin botón de cerrar y sin vista previa. Colores de la hoja de
/// color del Figma (40:1115 claro, 4:1710 oscuro).
///
/// No guarda nada: muestra `selected` y avisa con `onSelect`; quien la presenta la cierra (RF-10).
struct ThemeSheet: View {
    let selected: ThemeMode
    let onSelect: (ThemeMode) -> Void

    /// Altura medida del contenido, para ajustar la hoja (dato de maquetación, no de negocio).
    @State private var contentHeight: CGFloat = 220

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(SettingsStrings.themeTitle)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.sheetTitle)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 8)
                VStack(spacing: 0) {
                    ForEach(ThemeMode.allCases, id: \.self) { mode in
                        option(mode)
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
        .accessibilityIdentifier(SettingsAccessibilityID.themeSheet)
    }

    /// Nombre a la izquierda y marca a la derecha en la elegida (RF-6 a RF-8). Zona táctil de toda
    /// la fila, de al menos 44 pt de alto.
    private func option(_ mode: ThemeMode) -> some View {
        let isSelected = mode == selected
        return Button {
            onSelect(mode)
        } label: {
            HStack(spacing: 12) {
                Text(mode.localizedName)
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
        .accessibilityIdentifier(SettingsAccessibilityID.themeOption(mode))
    }
}

#Preview("Claro elegido") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ThemeSheet(selected: .light, onSelect: { _ in })
    }
}

#Preview("Oscuro elegido · oscuro") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ThemeSheet(selected: .dark, onSelect: { _ in })
    }
    .preferredColorScheme(.dark)
}

#Preview("Texto grande") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ThemeSheet(selected: .light, onSelect: { _ in })
    }
    .dynamicTypeSize(.accessibility2)
}
