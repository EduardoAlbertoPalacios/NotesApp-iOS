import SwiftUI

/// Buscador de "Mis notas" (spec 004) y de la ayuda (spec 017). El texto vive en el estado de la
/// pantalla: la vista solo envía cada cambio.
struct SearchField: View {
    let text: String
    /// Texto de ayuda y etiqueta de VoiceOver.
    let prompt: LocalizedStringKey
    /// El foco lo guarda la pantalla, que lo suelta al desplazarse.
    let isFocused: FocusState<Bool>.Binding
    let fieldID: String
    let clearButtonID: String
    let onTextChanged: (String) -> Void
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Palette.textSecondary)
                .accessibilityHidden(true)
            TextField(
                text: Binding(get: { text }, set: { onTextChanged($0) }),
                prompt: Text(prompt, bundle: .module).foregroundStyle(Palette.textSecondary)
            ) {
                // Etiqueta de VoiceOver; también lee el texto buscado (spec 004, RF-40).
                Text(prompt, bundle: .module)
            }
            .foregroundStyle(Palette.textPrimary)
            .submitLabel(.search)
            .autocorrectionDisabled()
            .focused(isFocused)
            // Explícita: la etiqueta del `TextField` no llega a VoiceOver ni a XCUITest (spec 004, RF-40).
            .accessibilityLabel(Text(prompt, bundle: .module))
            .accessibilityIdentifier(fieldID)
            if !text.isEmpty {
                Button {
                    onClear()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Palette.textSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Borrar búsqueda", bundle: .module))
                .accessibilityIdentifier(clearButtonID)
            }
        }
        .font(.body)
        .padding(.leading, 18)
        .padding(.trailing, text.isEmpty ? 18 : 6)
        .frame(minHeight: 50)
        .background(Palette.surface, in: Capsule())
    }
}

// MARK: - Previews

private struct SearchFieldPreview: View {
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            field("")
            field("reunión")
            field("reunión").disabled(true).opacity(0.6)
        }
        .padding(24)
        .background(Palette.background)
    }

    private func field(_ text: String) -> some View {
        SearchField(
            text: text, prompt: "Buscar en tus notas", isFocused: $isFocused, fieldID: "preview.field",
            clearButtonID: "preview.clear", onTextChanged: { _ in }, onClear: {})
    }
}

#Preview("Buscador") { SearchFieldPreview() }
#Preview("Buscador · oscuro") { SearchFieldPreview().preferredColorScheme(.dark) }
