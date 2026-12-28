import Foundation

/// Las entradas de un .zip, leídas de su índice final. Foundation no sabe abrir un .zip en iOS.
enum ZipListing {
    struct Entry: Equatable {
        let name: String
        /// Dónde están sus marcas en el índice y en su cabecera local.
        let indexFlagsOffset: Int
        let headerFlagsOffset: Int
        let indexFlags: Int
        let headerFlags: Int
    }

    /// `nil` si los datos no son un .zip válido.
    static func entryNames(of data: Data) -> [String]? {
        entries(of: data)?.map(\.name)
    }

    /// `nil` si los datos no son un .zip válido.
    static func entries(of data: Data) -> [Entry]? {
        let bytes = [UInt8](data)
        let endSize = 22
        guard
            bytes.count >= endSize,
            let end = (0...(bytes.count - endSize)).last(where: { number(bytes, at: $0, length: 4) == 0x0605_4B50 })
        else { return nil }
        var offset = number(bytes, at: end + 16, length: 4)
        var entries: [Entry] = []
        for _ in 0..<number(bytes, at: end + 10, length: 2) {
            guard offset + 46 <= end, number(bytes, at: offset, length: 4) == 0x0201_4B50 else { return nil }
            let nameLength = number(bytes, at: offset + 28, length: 2)
            let start = offset + 46
            let header = number(bytes, at: offset + 42, length: 4)
            guard start + nameLength <= end,
                let name = String(bytes: bytes[start..<(start + nameLength)], encoding: .utf8),
                header + 30 <= end, number(bytes, at: header, length: 4) == 0x0403_4B50
            else { return nil }
            entries.append(
                Entry(
                    name: name, indexFlagsOffset: offset + 8, headerFlagsOffset: header + 6,
                    indexFlags: number(bytes, at: offset + 8, length: 2),
                    headerFlags: number(bytes, at: header + 6, length: 2)))
            offset =
                start + nameLength + number(bytes, at: offset + 30, length: 2)
                + number(bytes, at: offset + 32, length: 2)
        }
        return entries
    }

    private static func number(_ bytes: [UInt8], at offset: Int, length: Int) -> Int {
        (0..<length).reduce(0) { $0 | Int(bytes[offset + $1]) << (8 * $1) }
    }
}
