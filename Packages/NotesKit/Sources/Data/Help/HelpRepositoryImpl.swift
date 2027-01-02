import Domain
import Foundation

/// Preguntas frecuentes que van dentro de la app (spec 017). Las respuestas describen la app tal como
/// funciona hoy: la spec que cambie una función actualiza también su respuesta (CL-8).
struct HelpRepositoryImpl: HelpRepository {
    func questions() -> [HelpQuestion] {
        [
            HelpQuestion(
                id: "storage",
                question: String(localized: "¿Dónde se guardan mis notas?", bundle: .module),
                answer: String(
                    localized: """
                        Tus notas se guardan en este dispositivo. Para tener una copia en PDF, ve a Ajustes → \
                        Exportar notas.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "trash",
                question: String(localized: "¿Cómo recupero una nota eliminada?", bundle: .module),
                answer: String(
                    localized: """
                        Al eliminar una nota, pasa a la papelera. Toca «Deshacer» en el aviso que aparece, o ve a \
                        Ajustes → Papelera, toca la nota y elige «Restaurar». Las notas de la papelera se \
                        eliminan definitivamente cuando se cumple el plazo de «Vaciar automáticamente» (30 días \
                        si no lo cambias).
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "color",
                question: String(localized: "¿Cómo cambio el color de mis notas?", bundle: .module),
                answer: String(
                    localized: """
                        En la nota, toca «Color de la nota» en la barra inferior, elige un color y toca «Aplicar \
                        color». Para elegir el color de las notas nuevas, ve a Ajustes → Color predeterminado.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "categories",
                question: String(localized: "¿Cómo organizo mis notas por categoría?", bundle: .module),
                answer: String(
                    localized: """
                        En la nota, elige Trabajo o Personal en la sección «Categoría». En Mis notas, usa los \
                        filtros Todas, Trabajo y Personal.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "pin",
                question: String(localized: "¿Cómo fijo una nota?", bundle: .module),
                answer: String(
                    localized: """
                        En la nota, toca «Fijar nota» en la barra superior. Para dejar de fijarla, toca el mismo \
                        botón otra vez.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "checklist",
                question: String(localized: "¿Cómo creo una lista de tareas?", bundle: .module),
                answer: String(
                    localized: """
                        Con el cursor en el contenido de la nota, toca «Lista de tareas» en la barra inferior. \
                        Toca la casilla de una tarea para marcarla como hecha.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "formatting",
                question: String(localized: "¿Cómo doy formato al texto?", bundle: .module),
                answer: String(
                    localized: """
                        Selecciona el texto en el contenido de la nota, toca «Aa» en la barra inferior y elige \
                        negrita, subrayado o tachado.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "undo",
                question: String(localized: "¿Puedo deshacer un cambio?", bundle: .module),
                answer: String(
                    localized: """
                        Sí. En la nota, toca «Deshacer» en la barra inferior o desliza tres dedos hacia la \
                        izquierda. Para rehacer, desliza tres dedos hacia la derecha. Los cambios que puedes \
                        deshacer se pierden al salir de la nota.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "autosave",
                question: String(localized: "¿Se guardan mis cambios automáticamente?", bundle: .module),
                answer: String(
                    localized: """
                        Sí, mientras el guardado automático esté activado, que es lo predeterminado. Si lo \
                        desactivas en Ajustes → Guardado automático, toca «Guardar» en la nota. Si sales con \
                        cambios sin guardar, la app te preguntará qué hacer.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "share",
                question: String(localized: "¿Cómo comparto una nota?", bundle: .module),
                answer: String(
                    localized: """
                        En la nota, toca «Compartir nota» en la barra superior y elige la app con la que \
                        compartirla. Se comparten el título, el texto y las imágenes.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "export",
                question: String(localized: "¿Cómo exporto mis notas?", bundle: .module),
                answer: String(
                    localized: """
                        Ve a Ajustes → Exportar notas, elige las notas y toca «Exportar». Una sola nota se guarda \
                        como PDF; si eliges varias, se guarda un archivo .zip con un PDF por nota. Después eliges \
                        dónde guardarlo.
                        """, bundle: .module)
            ),
            HelpQuestion(
                id: "theme",
                question: String(localized: "¿Cómo cambio entre tema claro y oscuro?", bundle: .module),
                answer: String(
                    localized: """
                        Ve a Ajustes → Tema y elige Claro u Oscuro.
                        """, bundle: .module)
            ),
        ]
    }
}
