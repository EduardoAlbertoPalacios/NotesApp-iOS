import Domain
import SwiftUI

/// Vista sin estado de "Ajustes" (spec 005; Figma 40:1211 claro y 4:1794 oscuro).
///
/// Solo funciona la fila "Color predeterminado". Las demás se ven atenuadas y no hacen nada
/// (RF-10, RF-11, D-13): sus valores son fijos, salvo "Tema", que sigue el modo del dispositivo.
struct SettingsScreen: View {
    let state: SettingsState
    let onIntent: (SettingsIntent) -> Void

    /// Solo para mostrar "Claro"/"Oscuro" en "Tema" (RF-12): es un dato visual, no de negocio (D-13).
    @Environment(\.colorScheme) private var colorScheme

    /// Opacidad de las filas sin función (RF-10).
    private static let disabledOpacity = 0.5

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                privacyCard
                section("Apariencia") {
                    themeRow
                    divider
                    defaultColorRow
                    divider
                    notesViewRow
                }
                section("Tus notas") {
                    autosaveRow
                    divider
                    exportRow
                    divider
                    trashRow
                }
                section("Acerca de") {
                    helpRow
                }
                footer
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .accessibilityIdentifier(SettingsAccessibilityID.screen)
        .background(Palette.background.ignoresSafeArea())
        .sheet(
            isPresented: Binding(
                get: { state.colorSheet != nil },
                // Deslizar o tocar fuera cierra sin aplicar (RF-39). Aplicar pone `colorSheet` a `nil`
                // desde el ViewModel y no pasa por aquí.
                set: { isPresented in if !isPresented { onIntent(.colorSheetDismissed) } }
            )
        ) {
            NoteColorSheet(
                title: SettingsStrings.colorSheetTitle,
                description: SettingsStrings.colorSheetDescription,
                previewTitle: SettingsStrings.colorSheetPreviewTitle,
                selected: state.colorSheet?.selected ?? state.defaultColor,
                onSelect: { onIntent(.colorOptionTapped($0)) },
                onApply: { onIntent(.applyColorTapped) },
                onClose: { onIntent(.colorSheetDismissed) }
            )
        }
        .alert(
            Text("No se pudo guardar el color predeterminado", bundle: .module),
            isPresented: Binding(
                get: { state.isSaveErrorPresented },
                set: { isPresented in if !isPresented { onIntent(.saveErrorDismissed) } }
            )
        ) {
            // El cierre lo notifica el `Binding`; el botón no envía nada para no repetir el intent.
            Button(role: .cancel) {
            } label: {
                Text("Aceptar", bundle: .module)
            }
        }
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
            .accessibilityIdentifier(SettingsAccessibilityID.backButton)
            .padding(.leading, -12)

            Text("Ajustes", bundle: .module)
                .font(.title.bold())
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
    }

    /// "Tus ideas, solo tuyas" (RF-4).
    private var privacyCard: some View {
        HStack(spacing: 16) {
            Image(systemName: "checkmark.shield")
                .font(.title3)
                .foregroundStyle(Palette.onCard)
                .frame(width: 44, height: 44)
                .background(Palette.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Tus ideas, solo tuyas", bundle: .module)
                    .font(.headline)
                    .foregroundStyle(Palette.textPrimary)
                Text("Tus notas se guardan en este dispositivo.", bundle: .module)
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Secciones

    private func section(
        _ title: LocalizedStringKey,
        @ViewBuilder rows: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title, bundle: .module)
                .font(.footnote.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Palette.textSecondary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                rows()
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private var divider: some View {
        Divider()
            .overlay(Palette.swatchBorder)
            .padding(.leading, 60)
    }

    // MARK: - Filas

    private var themeRow: some View {
        disabledRow(id: SettingsAccessibilityID.themeRow) {
            rowContent(icon: "moon", title: "Tema", subtitle: "Un espacio cómodo para escribir") {
                Text(colorScheme == .dark ? LocalizedStringKey("Oscuro") : LocalizedStringKey("Claro"), bundle: .module)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.swatchSelectedLabel)
                chevron
            }
        }
    }

    /// Única fila con función (RF-9, RF-16, RF-22). Un solo elemento para VoiceOver con título,
    /// descripción y el color vigente como valor (RF-63, D-18).
    private var defaultColorRow: some View {
        Button {
            onIntent(.defaultColorRowTapped)
        } label: {
            rowContent(icon: "paintpalette", title: "Color predeterminado", subtitle: "Para tus nuevas notas") {
                Text(state.defaultColor.localizedName)
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
                    .accessibilityIdentifier(SettingsAccessibilityID.defaultColorValue)
                chevron
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            // Clave "%@, %@" ya existente en `Localizable.xcstrings`.
            Text("\(SettingsStrings.colorSheetTitle), \(SettingsStrings.colorSheetDescription)", bundle: .module)
        )
        .accessibilityValue(Text(state.defaultColor.localizedName))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(SettingsAccessibilityID.defaultColorRow)
    }

    private var notesViewRow: some View {
        disabledRow(id: SettingsAccessibilityID.notesViewRow) {
            rowContent(icon: "square.grid.2x2", title: "Vista de notas", subtitle: "Organiza tu pantalla de inicio") {
                Text("Cuadrícula", bundle: .module)
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
                chevron
            }
        }
    }

    /// Interruptor siempre activado y sin función (RF-14). Va dentro de `disabledRow` como las demás
    /// filas atenuadas: combinar el elemento de accesibilidad tras `.disabled` lo exponía habilitado (RF-64).
    /// El interruptor es solo visual, así que se oculta a VoiceOver.
    private var autosaveRow: some View {
        disabledRow(id: SettingsAccessibilityID.autosaveRow) {
            rowContent(
                icon: "square.and.arrow.down",
                title: "Guardado automático",
                subtitle: "Guarda mientras escribes"
            ) {
                Toggle(isOn: .constant(true)) {
                    Text("Guardado automático", bundle: .module)
                }
                .labelsHidden()
                .tint(Palette.accent)
                .accessibilityHidden(true)
            }
        }
    }

    private var exportRow: some View {
        disabledRow(id: SettingsAccessibilityID.exportRow) {
            rowContent(icon: "arrow.down.to.line", title: "Exportar notas", subtitle: "Crea una copia de tus ideas") {
                chevron
            }
        }
    }

    /// Sin valor: no hay papelera, las notas eliminadas son definitivas (RF-15).
    private var trashRow: some View {
        disabledRow(id: SettingsAccessibilityID.trashRow) {
            rowContent(icon: "trash", title: "Papelera", subtitle: "Las notas se conservan 30 días") {
                chevron
            }
        }
    }

    private var helpRow: some View {
        disabledRow(id: SettingsAccessibilityID.helpRow) {
            rowContent(icon: "questionmark.circle", title: "Ayuda y comentarios", subtitle: "Nos encanta escucharte") {
                chevron
            }
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Palette.textSecondary)
            .accessibilityHidden(true)
    }

    // MARK: - Piezas de fila

    /// Fila sin función: `.disabled` hace que no responda y que VoiceOver diga "atenuado" (RF-11, RF-64).
    private func disabledRow(id: String, @ViewBuilder content: () -> some View) -> some View {
        Button {
        } label: {
            content()
        }
        .buttonStyle(.plain)
        .disabled(true)
        .opacity(Self.disabledOpacity)
        .accessibilityIdentifier(id)
    }

    private func rowContent(
        icon: String,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        @ViewBuilder trailing: () -> some View
    ) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Palette.swatchSelectedLabel)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title, bundle: .module)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                Text(subtitle, bundle: .module)
                    .font(.footnote)
                    .foregroundStyle(Palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                trailing()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 68)
        .contentShape(Rectangle())
    }

    // MARK: - Pie

    /// "Notas · Versión 1.0" con la versión instalada (RF-8).
    private var footer: some View {
        Text("Notas · Versión \(state.appVersion)", bundle: .module)
            .font(.footnote)
            .foregroundStyle(Palette.textSecondary)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier(SettingsAccessibilityID.versionLabel)
    }
}

// MARK: - Previews

private enum PreviewData {
    static let base = SettingsState(defaultColor: .aqua, appVersion: "1.0")
    static let plain = SettingsState(defaultColor: .plain, appVersion: "1.0")
    static let sheetOpen = SettingsState(
        defaultColor: .aqua,
        colorSheet: NoteColorSheetState(selected: .lavender),
        appVersion: "1.0"
    )
    static let saveError = SettingsState(defaultColor: .mint, isSaveErrorPresented: true, appVersion: "1.0")
}

#Preview("Cielo") {
    SettingsScreen(state: PreviewData.base, onIntent: { _ in })
}

#Preview("Cielo · oscuro") {
    SettingsScreen(state: PreviewData.base, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Sin color") {
    SettingsScreen(state: PreviewData.plain, onIntent: { _ in })
}

#Preview("Sin color · oscuro") {
    SettingsScreen(state: PreviewData.plain, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Hoja abierta") {
    SettingsScreen(state: PreviewData.sheetOpen, onIntent: { _ in })
}

#Preview("Hoja abierta · oscuro") {
    SettingsScreen(state: PreviewData.sheetOpen, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Fallo al guardar") {
    SettingsScreen(state: PreviewData.saveError, onIntent: { _ in })
}

#Preview("Fallo al guardar · oscuro") {
    SettingsScreen(state: PreviewData.saveError, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Texto grande") {
    SettingsScreen(state: PreviewData.base, onIntent: { _ in })
        .dynamicTypeSize(.accessibility2)
}

#Preview("Texto grande · oscuro") {
    SettingsScreen(state: PreviewData.base, onIntent: { _ in })
        .dynamicTypeSize(.accessibility2)
        .preferredColorScheme(.dark)
}
