import SwiftUI

/// Cápsula de los avisos inferiores de "Mis notas" (spec 003) y de la papelera (spec 014).
struct NoteBanner<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 16) {
            content
        }
        .font(.subheadline)
        .foregroundStyle(Palette.textPrimary)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(Palette.surface, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .accessibilityElement(children: .contain)
    }
}
