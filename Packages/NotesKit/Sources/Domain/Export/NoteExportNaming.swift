import Foundation

/// Nombres de los archivos exportados (spec 015, RF-29, RF-39 a RF-43; plan D-2 a D-4).
/// Sin estado: el ViewModel las usa directamente.
public enum NoteExportNaming {
    /// Longitud máxima del nombre, sin la extensión ni el número de repetido (RF-42).
    static let maxCharacters = 100
    /// Tamaño máximo del nombre con el número de repetido, sin la extensión. iOS no admite más de
    /// 255 bytes, y un solo emoji puede ocupar 25 (CL-22).
    static let maxBytes = 240

    private static let forbidden: Set<Unicode.Scalar> = ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]

    /// El título sin espacios ni saltos de línea en los extremos; `nil` si queda vacío.
    public static func visibleTitle(_ title: String) -> String? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Un nombre de PDF por título, en el mismo orden y sin repetir ninguno (RF-39 a RF-43).
    /// - Parameter untitled: nombre de las notas sin título ("Sin título").
    public static func fileNames(for titles: [String], untitled: String) -> [String] {
        var used: Set<String> = []
        return titles.map { title in
            let base = sanitized(visibleTitle(title) ?? untitled)
            var name = truncated(base, reservingBytes: 0)
            var number = 2
            while !used.insert(key(name)).inserted {
                let suffix = " (\(number))"
                name = truncated(base, reservingBytes: suffix.utf8.count) + suffix
                number += 1
            }
            return name + ".pdf"
        }
    }

    /// "Notas 2026-12-28 16.05.zip" (RF-29), siempre con el calendario gregoriano y en 24 horas. La hora
    /// lleva punto porque ":" no puede ir en un nombre (RF-41).
    public static func archiveName(prefix: String, date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let day = [padded(parts.year, to: 4), padded(parts.month, to: 2), padded(parts.day, to: 2)]
        let time = [padded(parts.hour, to: 2), padded(parts.minute, to: 2)]
        return "\(prefix) \(day.joined(separator: "-")) \(time.joined(separator: ".")).zip"
    }

    // MARK: - Privado

    private static func padded(_ value: Int?, to length: Int) -> String {
        let digits = String(value ?? 0)
        return String(repeating: "0", count: max(0, length - digits.count)) + digits
    }

    /// Sustituye por "_" lo que no puede ir en un nombre (RF-41) y un punto inicial, que ocultaría
    /// el archivo en la app Archivos (CL-9).
    private static func sanitized(_ title: String) -> String {
        let name = String(title.map { isForbidden($0) ? "_" : $0 })
        // Se mira el primer escalar: un punto con una tilde suelta también ocultaría el archivo.
        return name.unicodeScalars.first == "." ? "_" + name.dropFirst() : name
    }

    private static func isForbidden(_ character: Character) -> Bool {
        if character.isNewline { return true }
        // Por escalares: "/" con una tilde suelta es otro carácter, pero sigue separando carpetas. De los
        // invisibles, solo los de control: los de formato unen las partes de algunos emojis.
        return character.unicodeScalars.contains {
            forbidden.contains($0) || $0.properties.generalCategory == .control
        }
    }

    /// Los primeros caracteres completos que caben en los dos límites (RF-42, CL-22).
    private static func truncated(_ name: String, reservingBytes reserved: Int) -> String {
        var result = ""
        var bytes = reserved
        for character in name.prefix(maxCharacters) {
            // Con las tildes separadas de su letra, que es como más ocupa.
            bytes += String(character).decomposedStringWithCanonicalMapping.utf8.count
            guard bytes <= maxBytes else { break }
            result.append(character)
        }
        // Un solo carácter puede pasar del límite si lleva decenas de tildes sueltas.
        return result.isEmpty ? "_" : result
    }

    /// Dos nombres con la misma clave son el mismo archivo: no distingue mayúsculas ni cómo están
    /// escritas las tildes (RF-43).
    private static func key(_ name: String) -> String {
        name.precomposedStringWithCanonicalMapping.lowercased()
    }
}
