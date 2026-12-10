import Common
import Domain
import Foundation

/// Codifica `[NoteBlock]` como JSON para guardarlo en `NoteEntity.blocksData`.
enum NoteBlocksCoder {
    private struct BlockDTO: Codable {
        enum Kind: String, Codable {
            case text
            case task
            /// Imagen (spec 010, plan D-10): solo la referencia y el tamaño; los bytes van aparte.
            case image
        }

        let kind: Kind
        /// Texto plano; en un bloque de texto, el formato va aparte en `styles`.
        let text: String
        let isDone: Bool?
        /// Tramos con formato de un bloque de texto (spec 006, plan D-4) o de una tarea (spec 007,
        /// plan D-4). `nil` en lo guardado antes del formato y en lo que no tiene ninguno: se lee
        /// como texto plano.
        let styles: [StyledRangeDTO]?
        /// Solo en un bloque de imagen: `UUID` de la imagen y tamaño en píxeles.
        var imageID: String? = nil
        var width: Int? = nil
        var height: Int? = nil
    }

    /// Tramo con formato: offsets UTF-16 del texto plano y nombres de los formatos.
    private struct StyledRangeDTO: Codable {
        let start: Int
        let length: Int
        let styles: [String]
    }

    /// Nombres guardados de cada formato. No se renombran: ya están en el almacén.
    private static let styleNames: [(name: String, style: NoteTextStyles)] = [
        ("bold", .bold),
        ("underline", .underline),
        ("strikethrough", .strikethrough),
    ]

    static func encode(_ blocks: [NoteBlock]) throws(AppError) -> Data {
        let dtos = blocks.map { block -> BlockDTO in
            switch block {
            case .text(let text):
                BlockDTO(kind: .text, text: text.plainText, isDone: nil, styles: encodeStyles(of: text))
            case .task(let task):
                BlockDTO(
                    kind: .task,
                    text: task.text.plainText,
                    isDone: task.isDone,
                    styles: encodeStyles(of: task.text)
                )
            case .image(let image):
                BlockDTO(
                    kind: .image,
                    text: "",
                    isDone: nil,
                    styles: nil,
                    imageID: image.id.rawValue.uuidString,
                    width: image.pixelWidth,
                    height: image.pixelHeight
                )
            }
        }
        do {
            return try JSONEncoder().encode(dtos)
        } catch {
            // Límite con Foundation: JSONEncoder lanza `any Error`; se traduce a AppError.
            throw .corruptedData
        }
    }

    static func decode(_ data: Data) throws(AppError) -> [NoteBlock] {
        let dtos: [BlockDTO]
        do {
            dtos = try JSONDecoder().decode([BlockDTO].self, from: data)
        } catch {
            // Límite con Foundation: JSONDecoder lanza `any Error`; se traduce a AppError.
            throw .corruptedData
        }
        var blocks: [NoteBlock] = []
        for dto in dtos {
            switch dto.kind {
            case .text:
                blocks.append(.text(try decodeText(dto.text, styles: dto.styles)))
            case .task:
                let text = try decodeText(dto.text, styles: dto.styles)
                blocks.append(.task(NoteTask(text: text, isDone: dto.isDone ?? false)))
            case .image:
                // Un bloque de imagen incompleto es un dato dañado, como un formato inválido.
                guard
                    let rawID = dto.imageID, let uuid = UUID(uuidString: rawID),
                    let width = dto.width, let height = dto.height, width > 0, height > 0
                else { throw .corruptedData }
                blocks.append(.image(NoteImage(id: NoteImageID(uuid), pixelWidth: width, pixelHeight: height)))
            }
        }
        return blocks
    }

    private static func encodeStyles(of text: NoteText) -> [StyledRangeDTO]? {
        // Un tramo sin ningún formato conocido (bits que no son negrita, subrayado ni tachado)
        // no se guarda: `decodeText` lo rechazaría y la nota ya no se podría leer.
        let dtos = text.styledRanges.compactMap { styled -> StyledRangeDTO? in
            let names = styleNames.filter { styled.styles.contains($0.style) }.map(\.name)
            guard !names.isEmpty else { return nil }
            return StyledRangeDTO(start: styled.range.lowerBound, length: styled.range.count, styles: names)
        }
        return dtos.isEmpty ? nil : dtos
    }

    /// Un tramo fuera del texto, solapado, vacío o con un formato desconocido ⇒ datos corruptos.
    private static func decodeText(_ plainText: String, styles: [StyledRangeDTO]?) throws(AppError) -> NoteText {
        guard let styles else { return NoteText(plainText) }
        var ranges: [NoteTextStyledRange] = []
        for dto in styles {
            // `start + length` no puede desbordar: un JSON corrupto no debe cerrar la app.
            guard dto.start >= 0, dto.length > 0, dto.length <= Int.max - dto.start, !dto.styles.isEmpty else {
                throw .corruptedData
            }
            var style: NoteTextStyles = []
            for name in dto.styles {
                guard let known = styleNames.first(where: { $0.name == name }) else { throw .corruptedData }
                style.insert(known.style)
            }
            ranges.append(NoteTextStyledRange(range: dto.start..<(dto.start + dto.length), styles: style))
        }
        guard let text = NoteText(plainText: plainText, styledRanges: ranges) else { throw .corruptedData }
        return text
    }
}
