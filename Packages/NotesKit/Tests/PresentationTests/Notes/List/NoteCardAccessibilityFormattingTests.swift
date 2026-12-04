import Domain
import Foundation
import Testing
@testable import Presentation

struct NoteCardAccessibilityFormattingTests {
    private let formatted = NoteText(runs: [
        NoteTextRun("Lanzamiento: ", styles: .bold),
        NoteTextRun("viernes 12", styles: [.bold, .underline]),
        NoteTextRun(". Revisar textos", styles: .strikethrough),
        NoteTextRun(". Preparar prototipo"),
    ])

    @Test("given note with bold, underline and strikethrough when building label then reads plain text without naming the formats")
    func formattedContentReadsPlainText() {
        let note = Note.fixture(title: "Reunión de equipo", blocks: [.text(formatted)], isPinned: false)

        let label = NoteCardAccessibility.label(for: note, dateText: "Hoy, 9:41")

        #expect(label == "Reunión de equipo. Lanzamiento: viernes 12. Revisar textos. Preparar prototipo. Hoy, 9:41")
        let lowercased = label.lowercased()
        #expect(!lowercased.contains("negrita"))
        #expect(!lowercased.contains("subrayado"))
        #expect(!lowercased.contains("tachado"))
    }

    @Test("given formatted note and same note without format when building labels then both labels are equal")
    func formattedLabelEqualsPlainLabel() {
        let id = UUID()
        let formattedNote = Note.fixture(id: id, title: "Reunión de equipo", blocks: [.text(formatted)])
        let plainNote = Note.fixture(id: id, title: "Reunión de equipo", blocks: [.text(NoteText(formatted.plainText))])

        let formattedLabel = NoteCardAccessibility.label(for: formattedNote, dateText: "Hoy, 9:41")
        let plainLabel = NoteCardAccessibility.label(for: plainNote, dateText: "Hoy, 9:41")

        #expect(formattedLabel == plainLabel)
    }
}
