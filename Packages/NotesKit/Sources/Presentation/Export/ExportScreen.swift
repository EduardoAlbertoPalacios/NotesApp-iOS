import Domain
import SwiftUI

/// Vista sin estado de "Exportar notas" (spec 015). Sin marco en Figma: sigue la captura de Android.
struct ExportScreen: View {
    let state: ExportState
    let onIntent: (ExportIntent) -> Void

    /// Opacidad de la lista mientras se exporta y del botón deshabilitado.
    private static let disabledOpacity = 0.5

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                content
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .accessibilityIdentifier(ExportAccessibilityID.screen)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .background(Palette.background.ignoresSafeArea())
        .background {
            ExportFilePicker(
                export: preparedExport,
                onSaved: { onIntent(.exportSaved) },
                onCancelled: { onIntent(.exportCancelled) },
                onFailed: { onIntent(.exportFailed) }
            )
            .accessibilityHidden(true)
        }
    }

    private var preparedExport: NoteExport? {
        if case .saving(let export) = state.phase { export } else { nil }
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
            .accessibilityIdentifier(ExportAccessibilityID.backButton)
            .padding(.leading, -12)

            Text("Exportar notas", bundle: .module)
                .font(.title.bold())
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: - Contenido

    @ViewBuilder
    private var content: some View {
        if state.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
                .accessibilityIdentifier(ExportAccessibilityID.loading)
        } else if state.hasLoadError {
            message("No se pudieron cargar las notas", identifier: ExportAccessibilityID.error)
        } else if state.items.isEmpty {
            message("No hay notas para exportar", identifier: ExportAccessibilityID.emptyState)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                listHeader
                list
            }
            .disabled(state.isExporting)
            .opacity(state.isExporting ? Self.disabledOpacity : 1)
        }
    }

    /// Contador a la izquierda y "Seleccionar todas" a la derecha; si no caben, uno debajo del otro.
    private var listHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                counter
                Spacer(minLength: 8)
                toggleAllButton
            }
            VStack(alignment: .leading, spacing: 0) {
                counter
                toggleAllButton
            }
        }
    }

    private var counter: some View {
        Text(ExportStrings.selected(state.selectedIDs.count))
            .font(.subheadline)
            .foregroundStyle(Palette.textSecondary)
            .accessibilityIdentifier(ExportAccessibilityID.counter)
    }

    private var toggleAllButton: some View {
        Button {
            onIntent(.toggleAllTapped)
        } label: {
            Text(state.isAllSelected ? "Quitar selección" : "Seleccionar todas", bundle: .module)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.swatchSelectedLabel)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(ExportAccessibilityID.toggleAllButton)
    }

    private var list: some View {
        LazyVStack(spacing: 0) {
            ForEach(state.items) { item in
                if item.id != state.items.first?.id {
                    Divider().overlay(Palette.swatchBorder)
                }
                row(item)
            }
        }
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func row(_ item: ExportItem) -> some View {
        let isSelected = state.selectedIDs.contains(item.id)
        return Button {
            onIntent(.noteTapped(item.id))
        } label: {
            HStack(spacing: 16) {
                checkbox(isSelected: isSelected)
                Text(item.title ?? ExportStrings.untitled)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 68)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // VoiceOver lee el título y si está seleccionada (RF-63).
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(ExportAccessibilityID.row)
    }

    private func checkbox(isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(isSelected ? Palette.accent : .clear)
            .strokeBorder(isSelected ? Palette.accent : Palette.textSecondary, lineWidth: 1.5)
            .frame(width: 22, height: 22)
            .overlay {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Palette.onCard)
                }
            }
            .accessibilityHidden(true)
    }

    private func message(_ text: LocalizedStringKey, identifier: String) -> some View {
        Text(text, bundle: .module)
            .font(.body)
            .foregroundStyle(Palette.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 80)
            .accessibilityIdentifier(identifier)
    }

    // MARK: - Botón "Exportar" y aviso

    private var bottomBar: some View {
        VStack(spacing: 12) {
            if state.isFailureBannerVisible {
                NoteBanner {
                    Text(ExportStrings.failure)
                    Spacer(minLength: 0)
                }
                .accessibilityIdentifier(ExportAccessibilityID.failureBanner)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if state.showsList || state.isExporting {
                exportButton
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Palette.background)
        .animation(.easeInOut(duration: 0.2), value: state.isFailureBannerVisible)
    }

    private var exportButton: some View {
        Button {
            onIntent(.exportTapped)
        } label: {
            HStack(spacing: 10) {
                if state.isExporting {
                    ProgressView().tint(Palette.onCard)
                }
                Text(state.isExporting ? "Exportando…" : "Exportar", bundle: .module)
                    .font(.headline)
                    .foregroundStyle(isButtonActive ? Palette.onCard : Palette.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(isButtonActive ? Palette.accent : Palette.surface, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!state.canExport)
        .opacity(isButtonActive ? 1 : Self.disabledOpacity)
        .accessibilityIdentifier(ExportAccessibilityID.exportButton)
    }

    /// Con color mientras se puede exportar y mientras se exporta; gris sin selección (RF-15, RF-18).
    private var isButtonActive: Bool { state.canExport || state.isExporting }
}

// MARK: - Previews

private enum PreviewData {
    static let items: [ExportItem] = [
        ExportItem(id: UUID(), title: "Día de fútbol"),
        ExportItem(id: UUID(), title: "Hola"),
        ExportItem(id: UUID(), title: nil),
        ExportItem(
            id: UUID(),
            title: "Una nota con un título muy largo que no cabe en una línea ni en dos líneas de la lista"
        ),
    ]

    static func state(
        selected: Int = 0, phase: ExportPhase = .selecting, isFailureBannerVisible: Bool = false
    ) -> ExportState {
        ExportState(
            isLoading: false, items: items, selectedIDs: Set(items.prefix(selected).map(\.id)), phase: phase,
            isFailureBannerVisible: isFailureBannerVisible)
    }
}

#Preview("Sin selección") { ExportScreen(state: PreviewData.state(), onIntent: { _ in }) }
#Preview("Sin selección · oscuro") {
    ExportScreen(state: PreviewData.state(), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Dos seleccionadas") { ExportScreen(state: PreviewData.state(selected: 2), onIntent: { _ in }) }
#Preview("Dos seleccionadas · oscuro") {
    ExportScreen(state: PreviewData.state(selected: 2), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Todas") { ExportScreen(state: PreviewData.state(selected: 4), onIntent: { _ in }) }
#Preview("Exportando") {
    ExportScreen(state: PreviewData.state(selected: 2, phase: .preparing), onIntent: { _ in })
}
#Preview("Exportando · oscuro") {
    ExportScreen(state: PreviewData.state(selected: 2, phase: .preparing), onIntent: { _ in })
        .preferredColorScheme(.dark)
}
#Preview("Fallo") {
    ExportScreen(state: PreviewData.state(selected: 2, isFailureBannerVisible: true), onIntent: { _ in })
}
#Preview("Sin notas") { ExportScreen(state: ExportState(isLoading: false), onIntent: { _ in }) }
#Preview("Error · oscuro") {
    ExportScreen(state: ExportState(isLoading: false, hasLoadError: true), onIntent: { _ in })
        .preferredColorScheme(.dark)
}
#Preview("Cargando") { ExportScreen(state: ExportState(), onIntent: { _ in }) }
#Preview("Texto grande") {
    ExportScreen(state: PreviewData.state(selected: 1), onIntent: { _ in }).dynamicTypeSize(.accessibility2)
}
