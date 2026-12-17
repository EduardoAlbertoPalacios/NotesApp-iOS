import Domain
import SwiftUI

/// Imagen de una tarjeta de "Mis notas": ajustada al ancho de la tarjeta con su relación de
/// aspecto guardada, así que la cuadrícula no salta al cargarla (spec 010, RF-49, RF-50; plan D-23).
struct NoteCardImageView: View {
    let image: NoteImage
    /// Cero en la tarjeta de lista, donde la imagen llega a los bordes (spec 012, plan D-13).
    var cornerRadius = NoteImageTileView.cornerRadius

    @Environment(\.noteImageLoader) private var loader
    @Environment(\.displayScale) private var displayScale
    @State private var width: CGFloat = 0
    @State private var phase: Phase = .loading

    private enum Phase: Equatable {
        case loading
        case loaded(UIImage)
        case unavailable
    }

    var body: some View {
        Color.clear
            .aspectRatio(CGSize(width: image.pixelWidth, height: image.pixelHeight), contentMode: .fit)
            .overlay { content }
            .background(Color(uiColor: .secondarySystemFill))
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }, action: { width = $0 })
            .task(id: LoadKey(id: image.id, width: width)) { await load() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            // Mientras carga, solo el fondo neutro del tamaño reservado (D-23).
            EmptyView()
        case .loaded(let uiImage):
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        case .unavailable:
            // Imagen dañada o sin archivo (RF-56, CL-13).
            VStack(spacing: 4) {
                Image(systemName: "photo")
                Text("Imagen no disponible", bundle: .module)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
            .padding(8)
        }
    }

    private struct LoadKey: Equatable {
        let id: NoteImageID
        let width: CGFloat
    }

    private func load() async {
        guard width > 0 else { return }
        guard let loader else {
            phase = .unavailable
            return
        }
        let result = await loader.image(for: image, pointWidth: width, scale: displayScale)
        guard !Task.isCancelled else { return }
        phase = result.map { .loaded($0) } ?? .unavailable
    }
}
