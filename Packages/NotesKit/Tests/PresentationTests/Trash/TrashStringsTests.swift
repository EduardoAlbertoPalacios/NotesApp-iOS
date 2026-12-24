import Domain
import Testing

@testable import Presentation

/// Textos de la papelera (spec 014, RF-25, RF-26, RF-33 a RF-63).
struct TrashStringsTests {
    @Test(
        "given a number of notes when counting then uses singular or plural",
        arguments: [(1, "1 nota"), (8, "8 notas")])
    func count(count: Int, expected: String) {
        #expect(TrashStrings.count(count) == expected)
    }

    @Test(
        "given days left when reading its text then says today, tomorrow, the days or nothing with never",
        arguments: [
            (0, "Se eliminará hoy"), (1, "Se eliminará mañana"), (2, "Se eliminará en 2 días"),
            (90, "Se eliminará en 90 días"), (nil, nil),
        ] as [(Int?, String?)])
    func daysLeft(days: Int?, expected: String?) {
        #expect(TrashStrings.daysLeft(days) == expected)
    }

    @Test(
        "given each retention when reading its name then is the option text",
        arguments: zip(TrashRetention.allCases, ["7 días", "30 días", "90 días", "Nunca"]))
    func retentionName(retention: TrashRetention, expected: String) {
        #expect(retention.localizedName == expected)
    }

    @Test("given the retention sheet when reading its title then is Vaciar automáticamente")
    func retentionTitle() {
        #expect(TrashStrings.retentionTitle == "Vaciar automáticamente")
    }

    @Test("given the delete confirmation when reading its texts then warns it cannot be recovered")
    func deleteConfirmation() {
        let confirmation = TrashConfirmation.delete(.fixture())

        #expect(TrashStrings.title(confirmation) == "¿Eliminar definitivamente?")
        #expect(TrashStrings.message(confirmation) == "No podrás recuperarla.")
    }

    @Test(
        "given the empty confirmation when reading its texts then uses singular or plural",
        arguments: [
            (1, "Se eliminará definitivamente 1 nota."), (3, "Se eliminarán definitivamente 3 notas."),
        ])
    func emptyConfirmation(count: Int, expected: String) {
        let confirmation = TrashConfirmation.empty((0..<count).map { _ in .fixture() })

        #expect(TrashStrings.title(confirmation) == "¿Vaciar la papelera?")
        #expect(TrashStrings.message(confirmation) == expected)
    }

    @Test(
        "given the retention confirmation when reading its texts then says how many notes and days",
        arguments: [
            (
                1, TrashRetention.days7,
                "1 nota lleva más de 7 días en la papelera y se eliminará definitivamente."
            ),
            (3, .days30, "3 notas llevan más de 30 días en la papelera y se eliminarán definitivamente."),
        ])
    func retentionConfirmation(expiring: Int, retention: TrashRetention, expected: String) {
        let confirmation = TrashConfirmation.retention(retention, expiring: expiring)

        #expect(TrashStrings.title(confirmation) == "¿Cambiar el plazo?")
        #expect(TrashStrings.message(confirmation) == expected)
    }

    @Test(
        "given each banner when reading its text then matches the spec",
        arguments: [
            (TrashBanner.restored, "Nota restaurada"),
            (.failure(.restore), "No se pudo restaurar la nota"),
            (.failure(.delete), "No se pudo eliminar la nota"),
            (.failure(.empty), "No se pudo vaciar la papelera"),
            (.failure(.saveRetention), "No se pudo guardar el plazo"),
        ])
    func banner(banner: TrashBanner, expected: String) {
        #expect(TrashStrings.text(banner) == expected)
    }
}

struct TrashItemTests {
    @Test("given a pinned note when displayed in the trash then only stops being pinned (RF-24)")
    func displayNoteIsNotPinned() {
        let note = Note.fixture(title: "Fijada", color: .mint, category: .work, isPinned: true, sequence: 4)
        var expected = note
        expected.isPinned = false

        let item = TrashItem(trashed: .fixture(note), daysLeft: 3)

        #expect(item.displayNote == expected)
        #expect(item.trashed.note.isPinned)
    }
}
