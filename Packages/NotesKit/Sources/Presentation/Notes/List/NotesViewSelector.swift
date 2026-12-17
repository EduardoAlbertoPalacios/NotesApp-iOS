import Domain
import SwiftUI

/// Selector "Cuadrícula" / "Lista" de "Mis notas" (spec 012, RF-1 a RF-5; Figma 55:880 claro y
/// 62:311 oscuro). No es un `Picker` segmentado: el del sistema no apila icono y texto ni admite
/// estos colores (plan D-8).
struct NotesViewSelector: View {
    let selected: NotesViewMode
    let onSelect: (NotesViewMode) -> Void

    /// Los dos iconos ocupan lo mismo, para que los nombres queden a la misma altura.
    @ScaledMetric(relativeTo: .body) private var iconHeight: CGFloat = 22

    var body: some View {
        HStack(spacing: 4) {
            ForEach(NotesViewMode.allCases, id: \.self) { mode in
                option(mode)
            }
        }
        .padding(4)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func option(_ mode: NotesViewMode) -> some View {
        let isSelected = mode == selected
        return Button {
            onSelect(mode)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: mode.iconName)
                    .font(.body)
                    .frame(height: iconHeight)
                    .accessibilityHidden(true)
                Text(mode.localizedName)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(isSelected ? Palette.onCard : Palette.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                isSelected ? Palette.accent : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(mode.localizedName))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(NoteListAccessibilityID.viewOption(mode))
    }
}

#Preview("Cuadrícula y Lista") {
    VStack(spacing: 24) {
        ForEach(NotesViewMode.allCases, id: \.self) { NotesViewSelector(selected: $0, onSelect: { _ in }) }
    }
    .padding(24)
}

#Preview("Cuadrícula y Lista · oscuro") {
    VStack(spacing: 24) {
        ForEach(NotesViewMode.allCases, id: \.self) { NotesViewSelector(selected: $0, onSelect: { _ in }) }
    }
    .padding(24)
    .preferredColorScheme(.dark)
}

#Preview("Texto grande") {
    NotesViewSelector(selected: .list, onSelect: { _ in })
        .padding(24)
        .dynamicTypeSize(.accessibility3)
}
