import CoreGraphics
import Foundation

/// Una página de PDF dibujada sobre papel blanco. Las posiciones van en puntos desde la esquina
/// superior izquierda, como en `NotePDFLayout`.
struct PageBitmap {
    struct Pixel {
        let red: Int
        let green: Int
        let blue: Int

        /// Con margen: las imágenes van en JPEG.
        var isRed: Bool { red > 200 && green < 60 && blue < 60 }
        var isBlue: Bool { red < 60 && green < 60 && blue > 200 }
        var isWhite: Bool { min(red, green, blue) > 250 }
        var isDark: Bool { max(red, green, blue) < 100 }
        var isGray: Bool { max(red, green, blue) - min(red, green, blue) < 10 }
    }

    private static let scale = 2
    private let width: Int
    private let height: Int
    private let bytes: [UInt8]

    init?(_ page: CGPDFPage) {
        let box = page.getBoxRect(.mediaBox)
        let scale = CGFloat(Self.scale)
        width = Int((box.width * scale).rounded(.up))
        height = Int((box.height * scale).rounded(.up))
        guard
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // El borde superior de la página coincide con la primera fila.
        context.translateBy(x: 0, y: CGFloat(height) - box.height * scale)
        context.scaleBy(x: scale, y: scale)
        context.drawPDFPage(page)
        guard let data = context.data else { return nil }
        bytes = Array(UnsafeRawBufferPointer(start: data, count: width * height * 4))
    }

    func pixel(x: CGFloat, y: CGFloat) -> Pixel {
        pixel(column: Int(x * CGFloat(Self.scale)), row: Int(y * CGFloat(Self.scale)))
    }

    /// El rectángulo que ocupan los píxeles que cumplen la condición, o `nil` si no hay ninguno.
    func bounds(where matches: (Pixel) -> Bool) -> CGRect? {
        var columns: ClosedRange<Int>?
        var rows: ClosedRange<Int>?
        for row in 0..<height {
            for column in 0..<width where matches(pixel(column: column, row: row)) {
                columns = min(columns?.lowerBound ?? column, column)...max(columns?.upperBound ?? column, column)
                rows = min(rows?.lowerBound ?? row, row)...max(rows?.upperBound ?? row, row)
            }
        }
        guard let columns, let rows else { return nil }
        let scale = CGFloat(Self.scale)
        return CGRect(
            x: CGFloat(columns.lowerBound) / scale, y: CGFloat(rows.lowerBound) / scale,
            width: CGFloat(columns.count) / scale, height: CGFloat(rows.count) / scale)
    }

    /// Los tramos oscuros de una columna, de arriba abajo y de al menos `minLength` puntos: el lado
    /// izquierdo de cada casilla.
    func darkRuns(x: CGFloat, below top: CGFloat, minLength: CGFloat) -> [ClosedRange<CGFloat>] {
        let scale = CGFloat(Self.scale)
        let column = Int(x * scale)
        var result: [ClosedRange<CGFloat>] = []
        var start: Int?
        for row in Int(top * scale)...height {
            let isDark = row < height && pixel(column: column, row: row).isDark
            if isDark, start == nil { start = row }
            guard !isDark, let first = start else { continue }
            if CGFloat(row - first) / scale >= minLength {
                result.append((CGFloat(first) / scale)...(CGFloat(row) / scale))
            }
            start = nil
        }
        return result
    }

    private func pixel(column: Int, row: Int) -> Pixel {
        let index = (row * width + column) * 4
        return Pixel(red: Int(bytes[index]), green: Int(bytes[index + 1]), blue: Int(bytes[index + 2]))
    }
}
