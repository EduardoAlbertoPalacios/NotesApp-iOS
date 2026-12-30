import SwiftUI

/// "Añadiendo imagen…" sobre el contenido del editor (spec 010, RF-62). Si el usuario tocó volver,
/// ofrece además salir sin esperar (RF-64).
struct NoteAddingImageBanner: View {
    let offersLeaving: Bool
    let onLeave: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                ProgressView()
                    .accessibilityHidden(true)
                Text("Añadiendo imagen…", bundle: .module)
                    .font(.subheadline)
                    .foregroundStyle(Palette.textPrimary)
                    .accessibilityIdentifier(NoteEditorAccessibilityID.addingImage)
            }
            if offersLeaving {
                Button(action: onLeave) {
                    Text("Salir sin la imagen", bundle: .module)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.textPrimary)
                        .underline()
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier(NoteEditorAccessibilityID.leaveWithoutImage)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
