import Domain
import Testing
@testable import Data

struct HelpRepositoryTests {
    private struct Row {
        let question: String
        let answer: String
    }

    /// Copia literal de la tabla "Preguntas frecuentes" de la spec 017, en su orden.
    private static let specTable = [
        Row(
            question: "¿Dónde se guardan mis notas?",
            answer: """
                Tus notas se guardan en este dispositivo. Para tener una copia en PDF, ve a Ajustes → \
                Exportar notas.
                """
        ),
        Row(
            question: "¿Cómo recupero una nota eliminada?",
            answer: """
                Al eliminar una nota, pasa a la papelera. Toca «Deshacer» en el aviso que aparece, o ve a \
                Ajustes → Papelera, toca la nota y elige «Restaurar». Las notas de la papelera se eliminan \
                definitivamente cuando se cumple el plazo de «Vaciar automáticamente» (30 días si no lo \
                cambias).
                """
        ),
        Row(
            question: "¿Cómo cambio el color de mis notas?",
            answer: """
                En la nota, toca «Color de la nota» en la barra inferior, elige un color y toca «Aplicar \
                color». Para elegir el color de las notas nuevas, ve a Ajustes → Color predeterminado.
                """
        ),
        Row(
            question: "¿Cómo organizo mis notas por categoría?",
            answer: """
                En la nota, elige Trabajo o Personal en la sección «Categoría». En Mis notas, usa los \
                filtros Todas, Trabajo y Personal.
                """
        ),
        Row(
            question: "¿Cómo fijo una nota?",
            answer: """
                En la nota, toca «Fijar nota» en la barra superior. Para dejar de fijarla, toca el mismo \
                botón otra vez.
                """
        ),
        Row(
            question: "¿Cómo creo una lista de tareas?",
            answer: """
                Con el cursor en el contenido de la nota, toca «Lista de tareas» en la barra inferior. Toca \
                la casilla de una tarea para marcarla como hecha.
                """
        ),
        Row(
            question: "¿Cómo doy formato al texto?",
            answer: """
                Selecciona el texto en el contenido de la nota, toca «Aa» en la barra inferior y elige \
                negrita, subrayado o tachado.
                """
        ),
        Row(
            question: "¿Puedo deshacer un cambio?",
            answer: """
                Sí. En la nota, toca «Deshacer» en la barra inferior o desliza tres dedos hacia la \
                izquierda. Para rehacer, desliza tres dedos hacia la derecha. Los cambios que puedes \
                deshacer se pierden al salir de la nota.
                """
        ),
        Row(
            question: "¿Se guardan mis cambios automáticamente?",
            answer: """
                Sí, mientras el guardado automático esté activado, que es lo predeterminado. Si lo \
                desactivas en Ajustes → Guardado automático, toca «Guardar» en la nota. Si sales con cambios \
                sin guardar, la app te preguntará qué hacer.
                """
        ),
        Row(
            question: "¿Cómo comparto una nota?",
            answer: """
                En la nota, toca «Compartir nota» en la barra superior y elige la app con la que \
                compartirla. Se comparten el título, el texto y las imágenes.
                """
        ),
        Row(
            question: "¿Cómo exporto mis notas?",
            answer: """
                Ve a Ajustes → Exportar notas, elige las notas y toca «Exportar». Una sola nota se guarda \
                como PDF; si eliges varias, se guarda un archivo .zip con un PDF por nota. Después eliges \
                dónde guardarlo.
                """
        ),
        Row(
            question: "¿Cómo cambio entre tema claro y oscuro?",
            answer: "Ve a Ajustes → Tema y elige Claro u Oscuro."
        ),
    ]

    private func makeSut() -> any HelpRepository {
        DataAssembly.makeHelpRepository()
    }

    @Test("given help repository when getting questions then returns 12")
    func returnsTwelveQuestions() {
        #expect(makeSut().questions().count == 12)
    }

    @Test("given help repository when getting questions then follow the order of the spec table (RF-8)")
    func questionsFollowSpecOrder() {
        #expect(makeSut().questions().map(\.question) == Self.specTable.map(\.question))
    }

    @Test("given each row of the spec table when getting questions then texts are identical", arguments: 0..<12)
    func textsMatchSpec(index: Int) throws {
        let questions = makeSut().questions()
        try #require(questions.indices.contains(index))

        #expect(questions[index].question == Self.specTable[index].question)
        #expect(questions[index].answer == Self.specTable[index].answer)
    }

    @Test("given help repository when getting questions then identifiers are unique and not empty")
    func identifiersAreUnique() {
        let ids = makeSut().questions().map(\.id)

        #expect(Set(ids).count == ids.count)
        #expect(!ids.contains(""))
    }
}
