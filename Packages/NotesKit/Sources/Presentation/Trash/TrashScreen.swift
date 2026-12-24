import Domain
import SwiftUI

/// Vista sin estado de la papelera (spec 014).
struct TrashScreen: View {
    let state: TrashState
    let onIntent: (TrashIntent) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                content
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 88)
        }
        .accessibilityIdentifier(TrashAccessibilityID.screen)
        .overlay(alignment: .bottom) {
            ZStack {
                if let banner = state.banner {
                    NoteBanner {
                        Text(TrashStrings.text(banner))
                        Spacer(minLength: 0)
                    }
                    .accessibilityIdentifier(TrashAccessibilityID.banner)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.2), value: state.banner)
        }
        .background(Palette.background.ignoresSafeArea())
        .sheet(
            item: Binding(
                get: { state.sheet },
                // Deslizar o tocar fuera cierra sin elegir (RF-31, RF-52). Elegir una opción la cierra
                // desde el ViewModel y no pasa por aquí.
                set: { sheet in if sheet == nil { onIntent(.sheetDismissed) } }
            ),
            onDismiss: { onIntent(.sheetClosed) }
        ) { sheet in
            switch sheet {
            case .actions(let trashed):
                TrashActionsSheet(
                    note: trashed.note,
                    onRestore: { onIntent(.restoreTapped) },
                    onDelete: { onIntent(.deleteTapped) }
                )
            case .retention:
                SettingsOptionSheet(
                    title: TrashStrings.retentionTitle,
                    options: TrashRetention.allCases,
                    selected: state.retention,
                    name: { $0.localizedName },
                    identifier: TrashAccessibilityID.retentionSheet,
                    optionIdentifier: { TrashAccessibilityID.retentionOption($0) },
                    onSelect: { onIntent(.retentionOptionTapped($0)) }
                )
            }
        }
        .alert(
            state.confirmation.map { TrashStrings.title($0) } ?? "",
            isPresented: Binding(
                get: { state.confirmation != nil },
                set: { isPresented in if !isPresented { onIntent(.confirmationDismissed) } }
            ),
            presenting: state.confirmation
        ) { confirmation in
            // El cierre lo notifica el `Binding`; "Cancelar" no envía nada para no repetirlo. El botón
            // destructivo lleva la confirmación: el `Binding` puede vaciar el estado antes que su acción.
            switch confirmation {
            case .delete, .retention: confirmButton("Eliminar", confirmation)
            case .empty: confirmButton("Vaciar", confirmation)
            }
            Button(role: .cancel) {
            } label: {
                Text("Cancelar", bundle: .module)
            }
            .accessibilityIdentifier(TrashAccessibilityID.confirmationCancel)
        } message: { confirmation in
            Text(TrashStrings.message(confirmation))
        }
    }

    private func confirmButton(_ title: LocalizedStringKey, _ confirmation: TrashConfirmation) -> some View {
        Button(role: .destructive) {
            onIntent(.confirmed(confirmation))
        } label: {
            Text(title, bundle: .module)
        }
        .accessibilityIdentifier(TrashAccessibilityID.confirmationAccept)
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
            .accessibilityIdentifier(TrashAccessibilityID.backButton)
            .padding(.leading, -12)

            Text("Papelera", bundle: .module)
                .font(.title.bold())
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button {
                onIntent(.retentionButtonTapped)
            } label: {
                Image(systemName: "timer")
                    .font(.title3)
                    .foregroundStyle(Palette.textPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(TrashStrings.retentionTitle))
            .accessibilityValue(Text(state.retention.localizedName))
            .accessibilityIdentifier(TrashAccessibilityID.retentionButton)
            .padding(.trailing, -12)
        }
    }

    // MARK: - Contenido

    @ViewBuilder
    private var content: some View {
        if state.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
                .accessibilityIdentifier(TrashAccessibilityID.loading)
        } else if state.hasLoadError {
            message("No se pudo cargar la papelera", identifier: TrashAccessibilityID.error)
        } else if state.isEmpty {
            message("La papelera está vacía", identifier: TrashAccessibilityID.emptyState)
        } else {
            listHeader
            // Una sola columna, sea cual sea la vista de "Mis notas" (RF-22).
            LazyVStack(spacing: 12) {
                ForEach(state.items) { item in
                    Button {
                        onIntent(.noteTapped(item.trashed))
                    } label: {
                        NoteListCardView(
                            note: item.displayNote,
                            footer: .trash(TrashStrings.daysLeft(item.daysLeft))
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(TrashAccessibilityID.card)
                }
            }
        }
    }

    /// Contador a la izquierda y "Vaciar papelera" a la derecha; si no caben, uno debajo del otro.
    private var listHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                counter
                Spacer(minLength: 8)
                emptyButton
            }
            VStack(alignment: .leading, spacing: 0) {
                counter
                emptyButton
            }
        }
    }

    private var counter: some View {
        Text(TrashStrings.count(state.items.count))
            .font(.subheadline)
            .foregroundStyle(Palette.textSecondary)
            .accessibilityIdentifier(TrashAccessibilityID.counter)
    }

    private var emptyButton: some View {
        Button {
            onIntent(.emptyTapped)
        } label: {
            Text("Vaciar papelera", bundle: .module)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.swatchSelectedLabel)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(TrashAccessibilityID.emptyButton)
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
}

// MARK: - Previews

private enum PreviewData {
    static func item(
        _ title: String, _ blocks: [NoteBlock], color: NoteColor = .aqua, daysLeft: Int? = 29
    ) -> TrashItem {
        TrashItem(
            trashed: TrashedNote(
                note: Note(
                    title: title, blocks: blocks, color: color, category: .work, isPinned: true,
                    updatedAt: .now, sequence: 0),
                deletedAt: .now),
            daysLeft: daysLeft)
    }

    static let items: [TrashItem] = [
        item("Hola", [.text("Hola\nQué tal")]),
        item(
            "Compras", [.task(NoteTask(text: "Leche", isDone: true)), .task(NoteTask(text: "Pan", isDone: false))],
            color: .mint, daysLeft: 1),
        item("", [.text("Una nota sin título")], color: .plain, daysLeft: 0),
        item(
            "Recibo", [.image(NoteImage(pixelWidth: 400, pixelHeight: 200)), .text("Cena")], color: .peach, daysLeft: 14
        ),
    ]

    static let colors: [TrashItem] = NoteColor.allCases.map { item("Una buena idea", [.text("Texto")], color: $0) }

    static func state(
        _ items: [TrashItem] = items, retention: TrashRetention = .days30, sheet: TrashSheet? = nil,
        confirmation: TrashConfirmation? = nil, banner: TrashBanner? = nil
    ) -> TrashState {
        TrashState(
            isLoading: false, items: items, retention: retention, sheet: sheet,
            confirmation: confirmation, banner: banner)
    }
}

#Preview("Con notas") { TrashScreen(state: PreviewData.state(), onIntent: { _ in }) }
#Preview("Con notas · oscuro") {
    TrashScreen(state: PreviewData.state(), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Ocho colores") { TrashScreen(state: PreviewData.state(PreviewData.colors), onIntent: { _ in }) }
#Preview("Ocho colores · oscuro") {
    TrashScreen(state: PreviewData.state(PreviewData.colors), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Nunca") {
    TrashScreen(
        state: PreviewData.state([PreviewData.item("Hola", [.text("Sin fecha")], daysLeft: nil)], retention: .never),
        onIntent: { _ in })
}
#Preview("Vacía") { TrashScreen(state: PreviewData.state([]), onIntent: { _ in }) }
#Preview("Vacía · oscuro") {
    TrashScreen(state: PreviewData.state([]), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Cargando") { TrashScreen(state: TrashState(retention: .days30), onIntent: { _ in }) }
#Preview("Error") {
    TrashScreen(state: TrashState(isLoading: false, hasLoadError: true, retention: .days30), onIntent: { _ in })
}
#Preview("Hoja de acciones") {
    TrashScreen(
        state: PreviewData.state(sheet: .actions(PreviewData.items[0].trashed)), onIntent: { _ in })
}
#Preview("Hoja del plazo · oscuro") {
    TrashScreen(state: PreviewData.state(sheet: .retention), onIntent: { _ in }).preferredColorScheme(.dark)
}
#Preview("Confirmar vaciar") {
    TrashScreen(
        state: PreviewData.state(confirmation: .empty(PreviewData.items.map(\.trashed))), onIntent: { _ in })
}
#Preview("Confirmar plazo") {
    TrashScreen(state: PreviewData.state(confirmation: .retention(.days7, expiring: 1)), onIntent: { _ in })
}
#Preview("Fallo al restaurar") {
    TrashScreen(state: PreviewData.state(banner: .failure(.restore)), onIntent: { _ in })
}
#Preview("Nota restaurada") { TrashScreen(state: PreviewData.state(banner: .restored), onIntent: { _ in }) }
#Preview("Texto grande") {
    TrashScreen(state: PreviewData.state(), onIntent: { _ in }).dynamicTypeSize(.accessibility2)
}
