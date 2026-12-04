import Domain
import Foundation

/// Las opciones del menú de formato, en su orden (spec 006, RF-4).
enum NoteFormatOption: String, CaseIterable, Identifiable, Sendable {
    case bold
    case underline
    case strikethrough

    var id: String { rawValue }

    var style: NoteTextStyles {
        switch self {
        case .bold: .bold
        case .underline: .underline
        case .strikethrough: .strikethrough
        }
    }

    /// Nombre de la opción en el menú y para VoiceOver (RF-36).
    var title: String {
        switch self {
        case .bold: String(localized: "Negrita", bundle: .module)
        case .underline: String(localized: "Subrayado", bundle: .module)
        case .strikethrough: String(localized: "Tachado", bundle: .module)
        }
    }

    /// Palabra que VoiceOver antepone a un tramo con este formato en el editor (RF-34, D-12).
    var spokenName: String {
        switch self {
        case .bold:
            String(localized: "format.spoken.bold", defaultValue: "negrita", bundle: .module,
                   comment: "VoiceOver la antepone al texto en negrita del editor")
        case .underline:
            String(localized: "format.spoken.underline", defaultValue: "subrayado", bundle: .module,
                   comment: "VoiceOver la antepone al texto subrayado del editor")
        case .strikethrough:
            String(localized: "format.spoken.strikethrough", defaultValue: "tachado", bundle: .module,
                   comment: "VoiceOver la antepone al texto tachado del editor")
        }
    }

    var systemImage: String {
        switch self {
        case .bold: "bold"
        case .underline: "underline"
        case .strikethrough: "strikethrough"
        }
    }

    /// Texto que lee VoiceOver en el editor: el texto plano con las palabras del formato delante
    /// de cada tramo con formato ("negrita, subrayado: viernes 12"). Sin formato, es el texto tal cual.
    static func spokenText(of text: NoteText) -> String {
        text.runs.map { run in
            let words = allCases.filter { run.styles.contains($0.style) }.map(\.spokenName)
            guard !words.isEmpty else { return run.text }
            let separator = String(
                localized: "format.spoken.separator",
                defaultValue: ", ",
                bundle: .module,
                comment: "Separa los formatos de un tramo que lee VoiceOver"
            )
            // Clave "%@: %@": formatos y texto del tramo.
            return String(
                localized: "\(words.joined(separator: separator)): \(run.text)",
                bundle: .module,
                comment: "Tramo con formato que lee VoiceOver: formatos y texto"
            )
        }
        .joined()
    }
}
