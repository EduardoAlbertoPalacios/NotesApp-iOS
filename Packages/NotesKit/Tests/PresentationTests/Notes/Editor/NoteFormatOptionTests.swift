import Domain
import Testing

@testable import Presentation

/// Opciones del menú de formato y texto que lee VoiceOver en el editor (spec 006, RF-4, RF-34).
struct NoteFormatOptionTests {
    @Test("given the format options when listing them then they are bold, underline and strikethrough in that order")
    func optionsOrder() {
        #expect(NoteFormatOption.allCases == [.bold, .underline, .strikethrough])
        #expect(NoteFormatOption.allCases.map(\.style) == NoteTextStyles.allStyles)
    }

    @Test(
        "given each format option when reading its style then it is the matching format",
        arguments: [
            (NoteFormatOption.bold, NoteTextStyles.bold),
            (.underline, .underline),
            (.strikethrough, .strikethrough),
        ])
    func optionStyle(option: NoteFormatOption, style: NoteTextStyles) {
        #expect(option.style == style)
    }

    @Test("given plain text when reading the spoken text then it is exactly the text")
    func spokenPlainText() {
        let text = NoteText("Un café y una libreta.\nOtra línea")

        #expect(NoteFormatOption.spokenText(of: text) == "Un café y una libreta.\nOtra línea")
    }

    @Test("given empty text when reading the spoken text then it is empty")
    func spokenEmptyText() {
        #expect(NoteFormatOption.spokenText(of: NoteText()) == "")
    }

    @Test("given a bold and underlined run inside plain text when reading the spoken text then announces both formats before the run")
    func spokenBoldUnderlinedRun() {
        let text = NoteText.styled(("Lanzamiento el ", []), ("viernes 12", [.bold, .underline]), (" a las 10", []))

        #expect(NoteFormatOption.spokenText(of: text) == "Lanzamiento el negrita, subrayado: viernes 12 a las 10")
    }

    @Test("given several runs with different formats when reading the spoken text then announces each run formats in menu order")
    func spokenSeveralRuns() {
        let text = NoteText.styled(
            ("Hoy", .bold),
            (" y ", []),
            ("mañana", .strikethrough),
            (", ", []),
            ("todo", [.strikethrough, .underline, .bold])
        )

        #expect(
            NoteFormatOption.spokenText(of: text)
                == "negrita: Hoy y tachado: mañana, negrita, subrayado, tachado: todo"
        )
    }
}
