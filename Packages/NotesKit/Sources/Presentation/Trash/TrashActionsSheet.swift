import Domain
import SwiftUI

/// Hoja de acciones de una nota de la papelera (spec 014, RF-30), con el estilo de `SettingsOptionSheet`.
struct TrashActionsSheet: View {
    let note: Note
    let onRestore: () -> Void
    let onDelete: () -> Void

    /// Altura medida del contenido, para ajustar la hoja (dato de maquetación, no de negocio).
    @State private var contentHeight: CGFloat = 220

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(note.displayTitle)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.sheetTitle)
                    // Un título largo se corta a dos líneas (CL-16).
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 8)
                VStack(spacing: 0) {
                    action(
                        "Restaurar", icon: "arrow.uturn.backward",
                        identifier: TrashAccessibilityID.restoreAction, perform: onRestore)
                    action(
                        "Eliminar definitivamente", icon: "trash",
                        identifier: TrashAccessibilityID.deleteAction, perform: onDelete)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
        .accessibilityIdentifier(TrashAccessibilityID.actionsSheet)
    }

    private func action(
        _ title: LocalizedStringKey, icon: String, identifier: String, perform: @escaping () -> Void
    ) -> some View {
        Button(action: perform) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                Text(title, bundle: .module)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.body)
            .foregroundStyle(Palette.textPrimary)
            .padding(.vertical, 14)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

#Preview("Título largo") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TrashActionsSheet(
            note: Note(
                title: "Una lista muy larga de cosas que quiero hacer antes de que termine el año que viene",
                blocks: [], color: .aqua, updatedAt: .now, sequence: 0),
            onRestore: {}, onDelete: {})
    }
}

#Preview("Sin título · oscuro") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TrashActionsSheet(
            note: Note(title: "", blocks: [], color: .aqua, updatedAt: .now, sequence: 0),
            onRestore: {}, onDelete: {})
    }
    .preferredColorScheme(.dark)
}
