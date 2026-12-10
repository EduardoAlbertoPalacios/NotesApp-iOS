import Domain
import Testing
@testable import Presentation

struct NoteListStringsTests {
    @Test("given six notes when building counter then uses plural")
    func counterPlural() {
        #expect(NoteListStrings.counter(6) == "6 notas · un espacio para tus ideas")
    }

    @Test("given one note when building counter then uses singular")
    func counterSingular() {
        #expect(NoteListStrings.counter(1) == "1 nota · un espacio para tus ideas")
    }

    // MARK: - Búsqueda (spec 004)

    @Test("given zero results when building results text then uses plural")
    func resultsZero() {
        #expect(NoteListStrings.results(0) == "0 resultados")
    }

    @Test("given one result when building results text then uses singular")
    func resultsSingular() {
        #expect(NoteListStrings.results(1) == "1 resultado")
    }

    @Test("given three results when building results text then uses plural")
    func resultsPlural() {
        #expect(NoteListStrings.results(3) == "3 resultados")
    }

    @Test("given search text with outer spaces when building no matches text then quotes it trimmed")
    func noMatchesTrimsText() {
        #expect(NoteListStrings.noMatches("  hola ") == "No hay notas que coincidan con «hola»")
    }

    @Test("given results announcement when building its text then is the results count")
    func announcementOfResults() {
        #expect(NoteListStrings.announcement(.results(3)) == "3 resultados")
        #expect(NoteListStrings.announcement(.results(1)) == "1 resultado")
    }

    @Test("given no matches announcement when building its text then is the no matches message")
    func announcementOfNoMatches() {
        #expect(NoteListStrings.announcement(.noMatches("hola")) == "No hay notas que coincidan con «hola»")
    }

    // MARK: - Filtro por categoría (spec 009)

    @Test("given one note when building notes text then uses singular")
    func notesSingular() {
        #expect(NoteListStrings.notes(1) == "1 nota")
    }

    @Test("given three notes when building notes text then uses plural")
    func notesPlural() {
        #expect(NoteListStrings.notes(3) == "3 notas")
    }

    @Test("given zero notes when building notes text then uses plural")
    func notesZero() {
        #expect(NoteListStrings.notes(0) == "0 notas")
    }

    @Test("given work when building empty category text then names Trabajo")
    func emptyCategoryWork() {
        #expect(NoteListStrings.emptyCategory(.work) == "No tienes notas de Trabajo")
    }

    @Test("given personal when building empty category text then names Personal")
    func emptyCategoryPersonal() {
        #expect(NoteListStrings.emptyCategory(.personal) == "No tienes notas de Personal")
    }

    @Test("given notes announcement when building its text then is the notes count")
    func announcementOfNotes() {
        #expect(NoteListStrings.announcement(.notes(1)) == "1 nota")
        #expect(NoteListStrings.announcement(.notes(3)) == "3 notas")
    }

    @Test("given empty category announcement when building its text then is the empty category message")
    func announcementOfEmptyCategory() {
        #expect(NoteListStrings.announcement(.emptyCategory(.work)) == "No tienes notas de Trabajo")
        #expect(NoteListStrings.announcement(.emptyCategory(.personal)) == "No tienes notas de Personal")
    }
}
