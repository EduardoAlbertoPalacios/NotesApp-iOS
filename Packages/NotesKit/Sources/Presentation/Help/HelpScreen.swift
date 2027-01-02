import Domain
import SwiftUI

/// Vista sin estado de "Ayuda y comentarios" (spec 017; Figma 102:2 claro y 102:68 oscuro). La sección
/// "Valora la app" del diseño no aparece hasta que la app esté publicada.
struct HelpScreen: View {
    let state: HelpState
    let onIntent: (HelpIntent) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Solo el foco del teclado: el texto buscado vive en el estado del ViewModel.
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                intro
                searchField
                questionsSection
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        // Desplazar oculta el teclado sin tocar la búsqueda (RF-26), como en "Mis notas":
        // `scrollDismissesKeyboard` no suelta el foco de un campo que está dentro del propio ScrollView.
        .onScrollPhaseChange { _, phase in
            if phase == .interacting { isSearchFocused = false }
        }
        .accessibilityIdentifier(HelpAccessibilityID.screen)
        .background(Palette.background.ignoresSafeArea())
    }

    // MARK: - Cabecera

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                onIntent(.backTapped)
            } label: {
                Image(systemName: "arrow.left")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Volver", bundle: .module))
            .accessibilityIdentifier(HelpAccessibilityID.backButton)
            .padding(.leading, -12)

            Text("Ayuda y comentarios", bundle: .module)
                .font(.title.bold())
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("¿En qué podemos ayudarte?", bundle: .module)
                .font(.title2.bold())
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("Un poco de ayuda para que tus ideas sigan fluyendo.", bundle: .module)
                .font(.subheadline)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    private var searchField: some View {
        SearchField(
            text: state.searchText,
            prompt: "Buscar una pregunta",
            isFocused: $isSearchFocused,
            fieldID: HelpAccessibilityID.searchField,
            clearButtonID: HelpAccessibilityID.searchClearButton,
            onTextChanged: { onIntent(.searchTextChanged($0)) },
            onClear: { onIntent(.clearSearchTapped) }
        )
    }

    // MARK: - Preguntas

    /// Sin resultados, el mensaje ocupa el lugar de la lista bajo el mismo título (RF-21).
    private var questionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Preguntas frecuentes", bundle: .module)
                .font(.footnote.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Palette.textSecondary)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) {
                if state.hasNoResults {
                    noResults
                } else {
                    questions
                }
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private var questions: some View {
        let results = state.results
        return ForEach(results) { question in
            VStack(alignment: .leading, spacing: 0) {
                if question.id != results.first?.id {
                    Divider().overlay(Palette.swatchBorder)
                }
                row(question)
            }
        }
    }

    /// La respuesta va fuera del botón: VoiceOver la lee como un elemento aparte (plan D-8).
    private func row(_ question: HelpQuestion) -> some View {
        let isExpanded = state.expandedIDs.contains(question.id)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    onIntent(.questionTapped(question.id))
                }
            } label: {
                HStack(spacing: 12) {
                    Text(question.question)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // Derecha si está cerrada y arriba si está abierta (RF-14, RF-15).
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(minWidth: 16)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(question.question))
            .accessibilityValue(isExpanded ? Text("Abierta", bundle: .module) : Text("Cerrada", bundle: .module))
            .accessibilityIdentifier(HelpAccessibilityID.question(question.id))

            if isExpanded {
                Text(question.answer)
                    .font(.footnote)
                    .foregroundStyle(Palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                    .transition(.opacity)
                    .accessibilityIdentifier(HelpAccessibilityID.answer(question.id))
            }
        }
    }

    private var noResults: some View {
        Text(HelpStrings.noMatches(state.searchText))
            .font(.subheadline)
            .foregroundStyle(Palette.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .accessibilityIdentifier(HelpAccessibilityID.noResults)
    }
}

// MARK: - Previews

private enum PreviewData {
    /// Solo para las previews: las de verdad las suministra el repositorio de `Data`.
    static let questions: [HelpQuestion] = [
        HelpQuestion(
            id: "storage", question: "¿Dónde se guardan mis notas?",
            answer: "Tus notas se guardan en este dispositivo. Para tener una copia, ve a Ajustes → Exportar notas."
        ),
        HelpQuestion(
            id: "pin", question: "¿Cómo fijo una nota?",
            answer: "En la nota, toca «Fijar nota» en la barra superior. Para quitarla, toca el mismo botón."
        ),
        HelpQuestion(
            id: "theme", question: "¿Cómo cambio entre tema claro y oscuro?",
            answer: "Ve a Ajustes → Tema y elige Claro u Oscuro."
        ),
    ]

    static func state(search: String = "", expanded: Set<HelpQuestion.ID> = []) -> HelpState {
        HelpState(questions: questions, searchText: search, expandedIDs: expanded)
    }

    static let allExpanded = state(expanded: Set(questions.map(\.id)))
}

#Preview("Cerradas") { HelpScreen(state: PreviewData.state(), onIntent: { _ in }) }
#Preview("Cerradas · oscuro") {
    HelpScreen(state: PreviewData.state(), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Una abierta") { HelpScreen(state: PreviewData.state(expanded: ["storage"]), onIntent: { _ in }) }
#Preview("Una abierta · oscuro") {
    HelpScreen(state: PreviewData.state(expanded: ["storage"]), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Todas abiertas") { HelpScreen(state: PreviewData.allExpanded, onIntent: { _ in }) }
#Preview("Todas abiertas · oscuro") {
    HelpScreen(state: PreviewData.allExpanded, onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Con resultados") { HelpScreen(state: PreviewData.state(search: "tema"), onIntent: { _ in }) }
#Preview("Con resultados · oscuro") {
    HelpScreen(state: PreviewData.state(search: "tema"), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Sin resultados") { HelpScreen(state: PreviewData.state(search: "hsysh"), onIntent: { _ in }) }
#Preview("Sin resultados · oscuro") {
    HelpScreen(state: PreviewData.state(search: "hsysh"), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Texto grande") {
    HelpScreen(state: PreviewData.allExpanded, onIntent: { _ in }).dynamicTypeSize(.accessibility5)
}
#Preview("Texto grande · oscuro") {
    HelpScreen(state: PreviewData.allExpanded, onIntent: { _ in })
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
