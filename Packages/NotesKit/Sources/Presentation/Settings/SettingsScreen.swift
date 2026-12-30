import Domain
import SwiftUI

/// Vista sin estado de "Ajustes" (spec 005; Figma 40:1211 claro y 4:1794 oscuro).
///
/// Funcionan las filas "Tema" (spec 011), "Color predeterminado", "Vista de notas" (spec 012),
/// "Guardado automático" (spec 016), "Exportar notas" (spec 015) y "Papelera" (spec 014).
/// "Ayuda y comentarios" se ve atenuada y no hace nada (RF-10, RF-11, D-13).
struct SettingsScreen: View {
    let state: SettingsState
    let onIntent: (SettingsIntent) -> Void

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
        .overlay(alignment: .bottom) { exportBanner }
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
        .sheet(
            isPresented: Binding(
                get: { state.isThemeSheetPresented },
                // Deslizar o tocar fuera cierra sin elegir (spec 011, RF-12). Elegir una opción la
                // cierra desde el ViewModel y no pasa por aquí (RF-10).
                set: { isPresented in if !isPresented { onIntent(.themeSheetDismissed) } }
            )
        ) {
            ThemeSheet(selected: state.theme, onSelect: { onIntent(.themeOptionTapped($0)) })
        }
        .sheet(
            isPresented: Binding(
                get: { state.isNotesViewSheetPresented },
                // Deslizar o tocar fuera cierra sin elegir (spec 012, RF-13). Elegir una opción la
                // cierra desde el ViewModel y no pasa por aquí (RF-12).
                set: { isPresented in if !isPresented { onIntent(.notesViewSheetDismissed) } }
            )
        ) {
            NotesViewSheet(selected: state.notesViewMode, onSelect: { onIntent(.notesViewOptionTapped($0)) })
        }
        .alert(
            saveErrorTitle,
            isPresented: Binding(
                get: { state.saveError != nil },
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

    /// Texto de la alerta según el ajuste que no se pudo guardar (spec 011, plan D-8).
    private var saveErrorTitle: Text {
        switch state.saveError {
        case .theme: Text("No se pudo guardar el tema", bundle: .module)
        case .notesView: Text("No se pudo guardar la vista", bundle: .module)
        case .autosave: Text("No se pudo guardar el ajuste de guardado automático", bundle: .module)
        case .defaultColor, nil: Text("No se pudo guardar el color predeterminado", bundle: .module)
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

    /// Abre la hoja "Tema" y muestra el tema vigente de la app, no el del dispositivo (spec 011,
    /// RF-1 a RF-3). Un solo elemento para VoiceOver con título, descripción y tema (RF-31).
    private var themeRow: some View {
        Button {
            onIntent(.themeRowTapped)
        } label: {
            rowContent(icon: "moon", title: "Tema", subtitle: "Un espacio cómodo para escribir") {
                Text(state.theme.localizedName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.swatchSelectedLabel)
                chevron
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            // Clave "%@, %@" ya existente en `Localizable.xcstrings`.
            Text("\(SettingsStrings.themeTitle), \(SettingsStrings.themeDescription)", bundle: .module)
        )
        .accessibilityValue(Text(state.theme.localizedName))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(SettingsAccessibilityID.themeRow)
    }

    /// Un solo elemento para VoiceOver con título, descripción y el color vigente como valor
    /// (RF-9, RF-16, RF-22, RF-63, D-18).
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

    /// Abre la hoja "Vista de notas" y muestra la vista vigente (spec 012, RF-6 a RF-8). Un solo
    /// elemento para VoiceOver con título, descripción y vista (RF-47).
    private var notesViewRow: some View {
        Button {
            onIntent(.notesViewRowTapped)
        } label: {
            rowContent(icon: "square.grid.2x2", title: "Vista de notas", subtitle: "Organiza tu pantalla de inicio") {
                Text(state.notesViewMode.localizedName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.swatchSelectedLabel)
                chevron
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            // Clave "%@, %@" ya existente en `Localizable.xcstrings`.
            Text("\(SettingsStrings.notesViewTitle), \(SettingsStrings.notesViewDescription)", bundle: .module)
        )
        .accessibilityValue(Text(state.notesViewMode.localizedName))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(SettingsAccessibilityID.notesViewRow)
    }

    /// Activa o desactiva el guardado automático (spec 016, RF-1 a RF-3). Responde toda la fila, no
    /// solo el interruptor, que es un dibujo sin toques propios. VoiceOver la lee como un único
    /// interruptor, con título, descripción y estado (RF-46).
    private var autosaveRow: some View {
        Button {
            onIntent(.autosaveRowTapped)
        } label: {
            rowContent(
                icon: "square.and.arrow.down",
                title: "Guardado automático",
                subtitle: "Guarda mientras escribes"
            ) {
                Toggle(isOn: .constant(state.isAutosaveEnabled)) {
                    Text("Guardado automático", bundle: .module)
                }
                .labelsHidden()
                .tint(Palette.accent)
                .allowsHitTesting(false)
                .animation(.default, value: state.isAutosaveEnabled)
            }
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(
                isOn: Binding(get: { state.isAutosaveEnabled }, set: { _ in onIntent(.autosaveRowTapped) })
            ) {
                // Clave "%@, %@" ya existente en `Localizable.xcstrings`.
                Text("\(SettingsStrings.autosaveTitle), \(SettingsStrings.autosaveDescription)", bundle: .module)
            }
            .accessibilityIdentifier(SettingsAccessibilityID.autosaveRow)
        }
    }

    private var exportRow: some View {
        Button {
            onIntent(.exportRowTapped)
        } label: {
            rowContent(icon: "arrow.down.to.line", title: "Exportar notas", subtitle: "Crea una copia de tus ideas") {
                chevron
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(SettingsAccessibilityID.exportRow)
    }

    /// "3 notas exportadas" y, si faltan imágenes, una segunda línea (spec 015, RF-32, RF-62).
    private var exportBanner: some View {
        ZStack {
            if let summary = state.exportBanner {
                let text = ExportStrings.finished(summary)
                NoteBanner {
                    Text(text)
                    Spacer(minLength: 0)
                }
                .accessibilityIdentifier(SettingsAccessibilityID.exportBanner)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                // Al aparecer, y no como efecto: llega mientras se vuelve a esta pantalla, cuando aún no
                // hay quien reciba los efectos (spec 015, RF-67, plan D-26).
                .onAppear { AccessibilityNotification.Announcement(text).post() }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.exportBanner)
    }

    /// Abre la papelera y muestra cuántas notas tiene (spec 014, RF-16 a RF-20). Un solo elemento
    /// para VoiceOver con título y descripción (RF-71).
    private var trashRow: some View {
        let description = SettingsStrings.trashDescription(state.trashCount)
        return Button {
            onIntent(.trashRowTapped)
        } label: {
            rowContent(icon: "trash", title: "Papelera", subtitle: description.map { Text($0) }) {
                chevron
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            description.map {
                // Clave "%@, %@" ya existente en `Localizable.xcstrings`.
                Text("\(SettingsStrings.trashTitle), \($0)", bundle: .module)
            } ?? Text(SettingsStrings.trashTitle)
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(SettingsAccessibilityID.trashRow)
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
        rowContent(icon: icon, title: title, subtitle: Text(subtitle, bundle: .module), trailing: trailing)
    }

    /// Con `subtitle` a `nil`, la fila sale sin descripción.
    private func rowContent(
        icon: String,
        title: LocalizedStringKey,
        subtitle: Text?,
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
                if let subtitle {
                    subtitle
                        .font(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                }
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
    static func autosave(_ isEnabled: Bool, saveError: SettingsSaveError? = nil) -> SettingsState {
        var state = trash(3)
        state.isAutosaveEnabled = isEnabled
        state.saveError = saveError
        return state
    }
    static func exported(missing: Bool) -> SettingsState {
        SettingsState(
            defaultColor: .aqua, theme: .light, notesViewMode: .grid,
            exportBanner: NoteExportSummary(noteCount: 3, hasMissingImages: missing), appVersion: "1.0")
    }
    static let base = SettingsState(defaultColor: .aqua, theme: .light, notesViewMode: .grid, appVersion: "1.0")
    static let baseDark = SettingsState(defaultColor: .aqua, theme: .dark, notesViewMode: .grid, appVersion: "1.0")
    static let plain = SettingsState(defaultColor: .plain, theme: .light, notesViewMode: .grid, appVersion: "1.0")
    static let plainDark = SettingsState(defaultColor: .plain, theme: .dark, notesViewMode: .grid, appVersion: "1.0")
    static let sheetOpen = SettingsState(
        defaultColor: .aqua,
        colorSheet: NoteColorSheetState(selected: .lavender),
        theme: .light, notesViewMode: .grid,
        appVersion: "1.0"
    )
    static let sheetOpenDark = SettingsState(
        defaultColor: .aqua,
        colorSheet: NoteColorSheetState(selected: .lavender),
        theme: .dark, notesViewMode: .grid,
        appVersion: "1.0"
    )
    static let themeSheetLight = SettingsState(
        defaultColor: .aqua, theme: .light, isThemeSheetPresented: true, notesViewMode: .grid, appVersion: "1.0")
    static let themeSheetDark = SettingsState(
        defaultColor: .aqua, theme: .dark, isThemeSheetPresented: true, notesViewMode: .grid, appVersion: "1.0")
    static let saveError = SettingsState(
        defaultColor: .mint, theme: .light, notesViewMode: .grid, saveError: .defaultColor, appVersion: "1.0")
    static let saveErrorDark = SettingsState(
        defaultColor: .mint, theme: .dark, notesViewMode: .grid, saveError: .defaultColor, appVersion: "1.0")
    static let themeSaveError = SettingsState(
        defaultColor: .aqua, theme: .light, notesViewMode: .grid, saveError: .theme, appVersion: "1.0")
    static func notesView(
        _ mode: NotesViewMode, theme: ThemeMode = .light, isSheetPresented: Bool = false,
        saveError: SettingsSaveError? = nil
    ) -> SettingsState {
        SettingsState(
            defaultColor: .aqua, theme: theme, notesViewMode: mode, isNotesViewSheetPresented: isSheetPresented,
            saveError: saveError, appVersion: "1.0")
    }
    static func trash(_ count: Int?) -> SettingsState {
        SettingsState(
            defaultColor: .aqua, theme: .light, notesViewMode: .grid, trashCount: count, appVersion: "1.0")
    }
    static let themeSaveErrorDark = SettingsState(
        defaultColor: .aqua, theme: .dark, notesViewMode: .grid, saveError: .theme, appVersion: "1.0")
}

#Preview("Cielo") {
    SettingsScreen(state: PreviewData.base, onIntent: { _ in })
}

#Preview("Cielo · oscuro") {
    SettingsScreen(state: PreviewData.baseDark, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Sin color") {
    SettingsScreen(state: PreviewData.plain, onIntent: { _ in })
}

#Preview("Sin color · oscuro") {
    SettingsScreen(state: PreviewData.plainDark, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Hoja de color abierta") {
    SettingsScreen(state: PreviewData.sheetOpen, onIntent: { _ in })
}

#Preview("Hoja de color abierta · oscuro") {
    SettingsScreen(state: PreviewData.sheetOpenDark, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Hoja Tema · Claro") {
    SettingsScreen(state: PreviewData.themeSheetLight, onIntent: { _ in })
}

#Preview("Hoja Tema · Oscuro") {
    SettingsScreen(state: PreviewData.themeSheetDark, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Fallo al guardar el color") {
    SettingsScreen(state: PreviewData.saveError, onIntent: { _ in })
}

#Preview("Fallo al guardar el color · oscuro") {
    SettingsScreen(state: PreviewData.saveErrorDark, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Fallo al guardar el tema") {
    SettingsScreen(state: PreviewData.themeSaveError, onIntent: { _ in })
}

#Preview("Fallo al guardar el tema · oscuro") {
    SettingsScreen(state: PreviewData.themeSaveErrorDark, onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Texto grande") {
    SettingsScreen(state: PreviewData.base, onIntent: { _ in })
        .dynamicTypeSize(.accessibility2)
}

#Preview("Texto grande · oscuro") {
    SettingsScreen(state: PreviewData.baseDark, onIntent: { _ in })
        .dynamicTypeSize(.accessibility2)
        .preferredColorScheme(.dark)
}

#Preview("Hoja Tema · texto grande") {
    SettingsScreen(state: PreviewData.themeSheetLight, onIntent: { _ in })
        .dynamicTypeSize(.accessibility2)
}

#Preview("Vista Lista") {
    SettingsScreen(state: PreviewData.notesView(.list), onIntent: { _ in })
}

#Preview("Vista Lista · oscuro") {
    SettingsScreen(state: PreviewData.notesView(.list, theme: .dark), onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Hoja Vista de notas") {
    SettingsScreen(state: PreviewData.notesView(.grid, isSheetPresented: true), onIntent: { _ in })
}

#Preview("Hoja Vista de notas · oscuro") {
    SettingsScreen(state: PreviewData.notesView(.list, theme: .dark, isSheetPresented: true), onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Fallo al guardar la vista") {
    SettingsScreen(state: PreviewData.notesView(.list, saveError: .notesView), onIntent: { _ in })
}

#Preview("Fallo al guardar la vista · oscuro") {
    SettingsScreen(state: PreviewData.notesView(.list, theme: .dark, saveError: .notesView), onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Papelera con notas") {
    SettingsScreen(state: PreviewData.trash(8), onIntent: { _ in })
}

#Preview("Papelera con una nota · oscuro") {
    SettingsScreen(state: PreviewData.trash(1), onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Papelera vacía") {
    SettingsScreen(state: PreviewData.trash(0), onIntent: { _ in })
}

#Preview("Papelera sin leer") {
    SettingsScreen(state: PreviewData.trash(nil), onIntent: { _ in })
}
#Preview("Notas exportadas") {
    SettingsScreen(state: PreviewData.exported(missing: false), onIntent: { _ in })
}
#Preview("Exportadas sin algunas imágenes · oscuro") {
    SettingsScreen(state: PreviewData.exported(missing: true), onIntent: { _ in }).preferredColorScheme(.dark)
}

#Preview("Guardado automático desactivado") {
    SettingsScreen(state: PreviewData.autosave(false), onIntent: { _ in })
}

#Preview("Guardado automático desactivado · oscuro") {
    SettingsScreen(state: PreviewData.autosave(false), onIntent: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Fallo al guardar el guardado automático") {
    SettingsScreen(state: PreviewData.autosave(false, saveError: .autosave), onIntent: { _ in })
}
