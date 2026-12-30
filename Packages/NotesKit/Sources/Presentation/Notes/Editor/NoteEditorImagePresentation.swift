import SwiftUI

/// Diálogo de origen, fototeca, cámara y alerta de error de las imágenes (spec 010, D-15 a D-17,
/// D-19). Todo sale de `NoteEditorState`: la vista solo lo presenta y envía los intents.
struct NoteEditorImagePresentation: ViewModifier {
    let state: NoteEditorState
    let onIntent: (NoteEditorIntent) -> Void
    let openSettings: () -> Void

    /// Tema de la app: se aplica a la fototeca y a la cámara (spec 011, RF-19, plan D-15).
    @Environment(\.colorScheme) private var colorScheme

    private var interfaceStyle: UIUserInterfaceStyle {
        colorScheme == .dark ? .dark : .light
    }

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                Text("Imagen", bundle: .module),
                isPresented: Binding(
                    get: { state.isImageSourceDialogPresented },
                    set: { isPresented in
                        // Cerrar sin elegir no cambia la nota (RF-3).
                        if !isPresented, state.isImageSourceDialogPresented { onIntent(.imageSourceDialogDismissed) }
                    }
                ),
                titleVisibility: .hidden
            ) {
                Button {
                    onIntent(.imageSourceChosen(.library))
                } label: {
                    Text("Fototeca", bundle: .module)
                }
                .accessibilityIdentifier(NoteEditorAccessibilityID.imageSourceLibrary)
                if NoteCameraPicker.isAvailable {
                    Button {
                        onIntent(.imageSourceChosen(.camera))
                    } label: {
                        Text("Cámara", bundle: .module)
                    }
                    .accessibilityIdentifier(NoteEditorAccessibilityID.imageSourceCamera)
                }
            }
            .sheet(isPresented: pickerBinding(.library)) {
                NotePhotoPicker(
                    interfaceStyle: interfaceStyle,
                    onPick: { onIntent(.imageLoadStarted($0)) },
                    onClose: { onIntent(.imagePickerDismissed) }
                )
                .ignoresSafeArea()
            }
            .fullScreenCover(isPresented: pickerBinding(.camera)) {
                NoteCameraPicker(
                    interfaceStyle: interfaceStyle,
                    onPick: { onIntent(.imagePicked($0)) },
                    onCancel: { onIntent(.imagePickerDismissed) }
                )
                .ignoresSafeArea()
            }
            .alert(
                Text(state.imageAlert?.title ?? ""),
                isPresented: Binding(
                    get: { state.imageAlert != nil },
                    set: { isPresented in
                        if !isPresented, state.imageAlert != nil { onIntent(.imageAlertDismissed) }
                    }
                )
            ) {
                if state.imageAlert == .cameraDenied {
                    // RF-12: abre los ajustes de la app.
                    Button {
                        onIntent(.imageAlertDismissed)
                        openSettings()
                    } label: {
                        Text("Abrir Ajustes", bundle: .module)
                    }
                }
                Button(role: .cancel) {
                    onIntent(.imageAlertDismissed)
                } label: {
                    Text("Aceptar", bundle: .module)
                }
            }
    }

    private func pickerBinding(_ source: NoteImageSource) -> Binding<Bool> {
        Binding(
            get: { state.imagePicker == source },
            set: { isPresented in
                // Cerrar sin elegir (RF-7, RF-10).
                if !isPresented, state.imagePicker == source { onIntent(.imagePickerDismissed) }
            }
        )
    }
}
