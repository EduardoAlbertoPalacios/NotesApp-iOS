import Foundation

/// iOS guarda los nombres del .zip en UTF-8 pero no lo indica en el archivo, y otros sistemas (por ejemplo,
/// Windows) mostrarían mal las tildes y los emojis. Aquí se activa ese indicador en cada entrada
/// (spec 015, plan D-16): el bit 11 de sus marcas, en el índice y en su propia cabecera.
enum ZipFileNames {
    private static let utf8Flag: UInt16 = 1 << 11
    private static let endSignature: UInt32 = 0x0605_4b50
    private static let entrySignature: UInt32 = 0x0201_4b50
    private static let headerSignature: UInt32 = 0x0403_4b50
    private static let endLength = 22
    private static let entryLength = 46

    /// Devuelve `false`, sin tocar nada, si el archivo no tiene la forma esperada: el .zip sigue siendo
    /// válido, solo que sin el indicador.
    @discardableResult
    static func markAsUTF8(_ url: URL) throws -> Bool {
        let handle = try FileHandle(forUpdating: url)
        // `try?` justificado: las escrituras ya se han hecho o ya han lanzado; cerrar no aporta nada más.
        defer { try? handle.close() }
        guard let offsets = try flagOffsets(in: handle) else { return false }
        for (offset, flags) in offsets {
            let value = flags | utf8Flag
            try handle.seek(toOffset: offset)
            try handle.write(contentsOf: Data([UInt8(value & 0xFF), UInt8(value >> 8)]))
        }
        return true
    }

    /// Dónde están las marcas de cada entrada, y su valor. Se reúnen todas antes de escribir ninguna.
    private static func flagOffsets(in handle: FileHandle) throws -> [(offset: UInt64, flags: UInt16)]? {
        let size = try handle.seekToEnd()
        // El final del archivo puede llevar un comentario de hasta 65 535 bytes.
        let tailStart = size - min(size, UInt64(endLength + 0xFFFF))
        let tail = try read(from: tailStart, count: Int(size - tailStart), in: handle)
        guard
            let end = stride(from: tail.count - endLength, through: 0, by: -1).first(where: {
                tail.uint32(at: $0) == endSignature
            }),
            let count = tail.uint16(at: end + 10), let indexSize = tail.uint32(at: end + 12),
            let indexStart = tail.uint32(at: end + 16),
            // Con más de 4 GB o de 65 534 archivos el índice tiene otra forma (ZIP64).
            count != .max, indexSize != .max, indexStart != .max
        else { return nil }

        let index = try read(from: UInt64(indexStart), count: Int(indexSize), in: handle)
        var result: [(offset: UInt64, flags: UInt16)] = []
        var position = 0
        for _ in 0..<count {
            guard
                index.uint32(at: position) == entrySignature,
                let flags = index.uint16(at: position + 8), let nameLength = index.uint16(at: position + 28),
                let extraLength = index.uint16(at: position + 30),
                let commentLength = index.uint16(at: position + 32),
                let headerStart = index.uint32(at: position + 42)
            else { return nil }
            let header = try read(from: UInt64(headerStart), count: 8, in: handle)
            guard header.uint32(at: 0) == headerSignature, let headerFlags = header.uint16(at: 6) else { return nil }
            result.append((UInt64(indexStart) + UInt64(position) + 8, flags))
            result.append((UInt64(headerStart) + 6, headerFlags))
            position += entryLength + Int(nameLength) + Int(extraLength) + Int(commentLength)
        }
        return result
    }

    private static func read(from offset: UInt64, count: Int, in handle: FileHandle) throws -> [UInt8] {
        try handle.seek(toOffset: offset)
        return Array(try handle.read(upToCount: count) ?? Data())
    }
}

extension [UInt8] {
    /// Número en *little-endian*, o `nil` si no hay bytes suficientes.
    fileprivate func uint16(at offset: Int) -> UInt16? {
        guard offset >= 0, offset + 2 <= count else { return nil }
        return UInt16(self[offset]) | UInt16(self[offset + 1]) << 8
    }

    fileprivate func uint32(at offset: Int) -> UInt32? {
        guard let low = uint16(at: offset), let high = uint16(at: offset + 2) else { return nil }
        return UInt32(low) | UInt32(high) << 16
    }
}
