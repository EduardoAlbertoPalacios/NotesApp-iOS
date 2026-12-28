import Domain
import UIKit

/// Dibuja el PDF de una nota (spec 015, RF-44 a RF-61; plan D-9 a D-15). Trabaja fuera del hilo
/// principal: los objetos de TextKit se crean y se usan solo dentro de `render`.
struct NotePDFRenderer: Sendable {
    let images: any NoteImageRepository

    /// Escribe el PDF en `url`. Devuelve si falta alguna imagen (RF-61), o `nil` si se cancela la tarea.
    /// Si falla o se cancela, el archivo puede quedar a medias: lo borra quien llama.
    func render(_ document: NoteExportDocument, to url: URL) async throws(NoteExportError) -> Bool? {
        guard let unreadable = await unreadableImages(in: document) else { return nil }
        var hasMissingImages = !unreadable.isEmpty

        let storage = NSTextStorage(
            attributedString: NotePDFText.attributedString(for: document, omitting: unreadable))
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        var mediaBox = NotePDFLayout.page
        guard let context = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else { throw .failed }

        var pageCount = 0
        var nextGlyph = 0
        repeat {
            guard !Task.isCancelled else {
                context.closePDF()
                return nil
            }
            // Un contenedor por página: el texto que no cabe pasa al siguiente (RF-56), y una imagen
            // ocupa una sola línea, así que nunca se parte (RF-55).
            let container = NSTextContainer(size: NotePDFLayout.content.size)
            container.lineFragmentPadding = 0
            layout.addTextContainer(container)
            let glyphs = layout.glyphRange(for: container)
            // Sin avance no terminaría nunca; no debería pasar, porque todo cabe en una página.
            guard glyphs.length > 0 else {
                context.closePDF()
                throw .failed
            }
            let pageImages = await printableImages(in: glyphs, layout: layout, storage: storage)
            if pageImages.contains(where: { $0.image == nil }) { hasMissingImages = true }
            autoreleasepool {
                draw(glyphs, images: pageImages, layout: layout, storage: storage, in: context)
            }
            pageCount += 1
            nextGlyph = NSMaxRange(glyphs)
        } while nextGlyph < layout.numberOfGlyphs
        context.closePDF()

        guard Self.isComplete(url, pageCount: pageCount) else { throw Self.writeError(for: url) }
        return hasMissingImages
    }

    // MARK: - Imágenes

    private struct PageImage {
        let frame: CGRect
        /// `nil` si no se pudo leer al dibujarla.
        let image: CGImage?
    }

    /// Las imágenes que no se pueden leer, o `nil` si se cancela. Se sabe antes de repartir el texto
    /// en páginas para que no dejen un hueco (plan D-14).
    private func unreadableImages(in document: NoteExportDocument) async -> Set<NoteImageID>? {
        var result: Set<NoteImageID> = []
        for case .image(let image) in document.blocks {
            guard !Task.isCancelled else { return nil }
            let data = await data(for: image)
            let isReadable = autoreleasepool { data.map(NotePDFImage.isReadable) ?? false }
            if !isReadable { result.insert(image.id) }
        }
        return result
    }

    /// Solo las de una página: todas las de la nota no cabrían en memoria (plan D-13).
    private func printableImages(
        in glyphs: NSRange, layout: NSLayoutManager, storage: NSTextStorage
    ) async -> [PageImage] {
        var placed: [(image: NoteImage, frame: CGRect)] = []
        let characters = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        storage.enumerateAttribute(NotePDFText.imageKey, in: characters) { value, range, _ in
            guard let image = value as? NoteImage else { return }
            let origin = Self.baseline(ofCharacterAt: range.location, in: layout)
            let size = NotePDFLayout.imageSize(image)
            let corner = CGPoint(x: origin.x, y: origin.y - size.height)
            placed.append((image, CGRect(origin: corner, size: size)))
        }
        var result: [PageImage] = []
        for (image, frame) in placed {
            let data = await data(for: image)
            let printable = autoreleasepool { data.flatMap { NotePDFImage.printable($0, size: frame.size) } }
            result.append(PageImage(frame: frame, image: printable))
        }
        return result
    }

    private func data(for image: NoteImage) async -> Data? {
        do {
            return try await images.imageData(for: image.id)
        } catch {
            // `error` es `NoteImageError` (typed throws): la nota se exporta sin la imagen y se avisa
            // al terminar (RF-61, RF-62).
            return nil
        }
    }

    // MARK: - Dibujo

    private func draw(
        _ glyphs: NSRange, images: [PageImage], layout: NSLayoutManager, storage: NSTextStorage,
        in context: CGContext
    ) {
        context.beginPDFPage(nil)
        // UIKit mide desde arriba y el PDF desde abajo.
        context.translateBy(x: 0, y: NotePDFLayout.page.height)
        context.scaleBy(x: 1, y: -1)

        UIGraphicsPushContext(context)
        layout.drawGlyphs(forGlyphRange: glyphs, at: NotePDFLayout.content.origin)
        UIGraphicsPopContext()

        let characters = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        storage.enumerateAttribute(NotePDFText.taskKey, in: characters) { value, range, _ in
            guard let task = value as? NotePDFTask else { return }
            let baseline = Self.baseline(ofCharacterAt: range.location, in: layout)
            drawCheckbox(isDone: task.isDone, baseline: baseline.y, in: context)
        }
        for image in images {
            guard let cgImage = image.image else { continue }
            context.saveGState()
            context.translateBy(x: image.frame.minX, y: image.frame.maxY)
            context.scaleBy(x: 1, y: -1)
            context.draw(cgImage, in: CGRect(origin: .zero, size: image.frame.size))
            context.restoreGState()
        }
        context.endPDFPage()
    }

    /// Posición de un carácter en la página, sobre la línea base.
    private static func baseline(ofCharacterAt index: Int, in layout: NSLayoutManager) -> CGPoint {
        let glyph = layout.glyphIndexForCharacter(at: index)
        let line = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        let location = layout.location(forGlyphAt: glyph)
        return CGPoint(
            x: NotePDFLayout.content.minX + line.minX + location.x,
            y: NotePDFLayout.content.minY + line.minY + location.y)
    }

    /// Casilla vacía, o con una marca si la tarea está completada (RF-49). Dibujada: no depende de que
    /// la fuente tenga esos símbolos.
    private func drawCheckbox(isDone: Bool, baseline: CGFloat, in context: CGContext) {
        let side = NotePDFLayout.checkboxSide
        let box = CGRect(x: NotePDFLayout.content.minX + 0.5, y: baseline - side + 0.5, width: side, height: side)
        context.setStrokeColor(CGColor(gray: 0, alpha: 1))
        context.setLineWidth(1)
        context.stroke(box)
        guard isDone else { return }
        context.setLineWidth(1.4)
        context.move(to: CGPoint(x: box.minX + side * 0.22, y: box.minY + side * 0.52))
        context.addLine(to: CGPoint(x: box.minX + side * 0.42, y: box.minY + side * 0.74))
        context.addLine(to: CGPoint(x: box.minX + side * 0.80, y: box.minY + side * 0.26))
        context.strokePath()
    }

    // MARK: - Comprobación

    /// El contexto PDF no avisa si no puede escribir, por ejemplo con el disco lleno: se comprueba que el
    /// archivo termina como un PDF y que tiene todas las páginas (plan D-15).
    static func isComplete(_ url: URL, pageCount: Int) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        // `try?` justificado aquí y arriba: si no se puede leer, el archivo no sirve, sea cual sea la causa.
        defer { try? handle.close() }
        guard
            let end = try? handle.seekToEnd(), end > 0,
            (try? handle.seek(toOffset: end > 32 ? end - 32 : 0)) != nil,
            let tail = try? handle.readToEnd(), tail.range(of: Data("%%EOF".utf8)) != nil
        else { return false }
        return CGPDFDocument(url as CFURL)?.numberOfPages == pageCount
    }

    /// Un PDF incompleto casi siempre es falta de espacio; se distingue mirando el que queda.
    private static func writeError(for url: URL) -> NoteExportError {
        // `try?` justificado: sin el dato se informa del fallo genérico; el usuario ve el mismo aviso.
        let values = try? url.deletingLastPathComponent().resourceValues(forKeys: [.volumeAvailableCapacityKey])
        guard let available = values?.volumeAvailableCapacity else { return .failed }
        return available < 1_000_000 ? .notEnoughSpace : .failed
    }
}
