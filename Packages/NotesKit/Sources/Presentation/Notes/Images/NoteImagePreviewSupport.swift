import Common
import Domain
import Foundation
import UIKit

/// Imágenes para los `#Preview` del editor y de las tarjetas: un degradado dibujado en memoria,
/// sin archivos. Solo la usan las previews.
enum NoteImagePreviewSupport {
    static let landscape = NoteImage(
        id: NoteImageID(UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1))), pixelWidth: 1200,
        pixelHeight: 800)
    static let portrait = NoteImage(
        id: NoteImageID(UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2))), pixelWidth: 900,
        pixelHeight: 1200)
    /// Una imagen pequeña: se ve a su tamaño natural, sin estirarse (RF-27).
    static let small = NoteImage(
        id: NoteImageID(UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3))), pixelWidth: 240, pixelHeight: 240
    )

    @MainActor static let loader = NoteImageLoader(loadData: LoadNoteImageDataUseCase(repository: Repository()))

    private struct Repository: NoteImageRepository {
        func importImage(_ data: Data) async throws(NoteImageError) -> NoteImage { throw .unreadable }

        func imageData(for id: NoteImageID) async throws(NoteImageError) -> Data {
            let image = [landscape, portrait, small].first { $0.id == id } ?? landscape
            let size = CGSize(width: image.pixelWidth, height: image.pixelHeight)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let rendered = UIGraphicsImageRenderer(size: size, format: format).image { context in
                let colors = [UIColor.systemTeal.cgColor, UIColor.systemIndigo.cgColor] as CFArray
                guard let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: nil) else { return }
                context.cgContext.drawLinearGradient(
                    gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
            guard let data = rendered.pngData() else { throw .unreadable }
            return data
        }

        func delete(_ ids: Set<NoteImageID>) async throws(AppError) {}

        func storedIDs() async throws(AppError) -> Set<NoteImageID> { [] }
    }

    /// Contenido con texto e imágenes en medio, al principio y al final.
    static var content: NoteContent {
        NoteContent(blocks: [
            .image(landscape),
            .text(NoteText("Pizarra de la reunión del lunes.")),
            .image(small),
            .task(NoteTask(text: NoteText("Pasar las notas a limpio"), isDone: false)),
            .image(portrait),
        ])
    }
}
