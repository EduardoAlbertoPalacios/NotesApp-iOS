import Domain
import Testing

@testable import Presentation

/// Textos de "Exportar notas" (spec 015, RF-14, RF-29, RF-32, RF-33, RF-40, RF-46, RF-62, RF-66).
struct ExportStringsTests {
    @Test(
        "given a number of selected notes when counting then uses singular or plural (RF-14)",
        arguments: [(0, "0 seleccionadas"), (1, "1 seleccionada"), (2, "2 seleccionadas")])
    func selected(count: Int, expected: String) {
        #expect(ExportStrings.selected(count) == expected)
    }

    @Test(
        "given a finished export when reading its text then counts the notes and reports missing images (RF-32, RF-62)",
        arguments: [
            (1, false, "1 nota exportada"),
            (3, false, "3 notas exportadas"),
            (1, true, "1 nota exportada\nAlgunas imágenes no se pudieron incluir"),
            (3, true, "3 notas exportadas\nAlgunas imágenes no se pudieron incluir"),
        ])
    func finished(count: Int, hasMissingImages: Bool, expected: String) {
        let summary = NoteExportSummary(noteCount: count, hasMissingImages: hasMissingImages)

        #expect(ExportStrings.finished(summary) == expected)
    }

    @Test(
        "given a category when reading the details then goes before the date, or only the date without it (RF-46)",
        arguments: [
            (NoteCategory.work, "Trabajo · 12 nov 2026, 10:30"), (.personal, "Personal · 12 nov 2026, 10:30"),
            (nil, "12 nov 2026, 10:30"),
        ] as [(NoteCategory?, String)])
    func details(category: NoteCategory?, expected: String) {
        #expect(ExportStrings.details(category: category, date: "12 nov 2026, 10:30") == expected)
    }

    @Test("given the announcements and names when read then match the spec (RF-29, RF-33, RF-40, RF-66)")
    func fixedTexts() {
        #expect(ExportStrings.text(.started) == "Exportando notas")
        #expect(ExportStrings.text(.failed) == "No se pudieron exportar las notas")
        #expect(ExportStrings.failure == "No se pudieron exportar las notas")
        #expect(ExportStrings.untitled == "Sin título")
        #expect(ExportStrings.archivePrefix == "Notas")
    }
}
