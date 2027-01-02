# Tareas 017 — Ayuda y comentarios

**Estado:** aprobadas (2027-01-01).

Desglose del [plan 017](plan.md) (aprobado el 2027-01-01). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** el criterio que se comprueba antes de marcar la tarea. Si no se indica, basta con que el proyecto compile.
- **Simuladores:** pruebas de UI en uno solo y sin paralelo. Nunca más de dos a la vez.

## Decisiones tomadas

| Id | Pregunta | Decisión (2027-01-01) | Afecta |
|---|---|---|---|
| Spec | Sección "Valora la app" | No aparece hasta que la app esté publicada | T-10 |
| Spec | Enviar comentarios | No se puede; se conservan los textos del diseño | T-10, T-12 |
| D-2 | De dónde salen las preguntas | De un repositorio: protocolo en `Domain`, implementación en `Data` | T-02, T-04 |
| Diseño | Forma del buscador | Cápsula, como en "Mis notas" | T-06 |

---

## Paso 0 — Preparación

- [x] **T-00 · Rama** — *yo* · depende de que `fix/emoji-replacement` tenga su commit
  Crear `feat/017-help` desde `origin/main`.
- [x] **T-01 · Documentos** — *yo* · depende de T-00 y de tu aprobación de estas tareas
  Commit `docs: add spec 017, plan and tasks`.
  **Hecho cuando:** el commit solo contiene los tres documentos.

## Paso 1 — Domain (`feat(domain)`)

- [x] **T-02 · Modelo, repositorio, caso de uso y búsqueda** — *yo* · depende de T-01 · RF-16 a RF-20 · D-1 a D-3
  `HelpQuestion`, `HelpRepository`, `GetHelpQuestionsUseCase` y `HelpSearch`, con la regla de coincidencia extraída de `NoteSearch`.
- [x] **T-03 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-02
  - Caso de uso con un repositorio fake: devuelve sus preguntas, en su orden.
  - `HelpSearch`: palabra en la pregunta, solo en la respuesta y repartidas entre ambas; partes de palabra; tildes, mayúsculas y "ñ"; espacios sobrantes; sin palabras; sin coincidencias; orden.

  **Hecho cuando:** `DomainTests` en verde, con las pruebas de `NoteSearch` sin modificar, y commit `feat(domain): add help questions and search`.

## Paso 2 — Data (`feat(data)`)

- [x] **T-04 · Repositorio con las preguntas** — *yo* · depende de T-03 · RF-8 · D-2, D-3
  `HelpRepositoryImpl`, catálogo de textos de `Data`, `resources` en `Package.swift` y `DataAssembly.makeHelpRepository()`.
- [x] **T-05 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-04
  12 preguntas en el orden de la spec, identificadores sin repetir y textos iguales a los de la tabla.
  **Hecho cuando:** `DataTests` en verde, la app compila y commit `feat(data): provide help questions`.

## Paso 3 — Buscador compartido (`refactor(presentation)`)

- [x] **T-06 · `SearchField`** — *yo* · depende de T-05 · RF-7, RF-22, RF-25, RF-32, RF-35 · D-7
  Vista en `DesignSystem/`, con previews vacía, con texto y deshabilitada en ambos temas. "Mis notas" pasa a usarla sin cambiar su aspecto ni sus identificadores.
- [x] **T-07 · Comprobación y cierre** — *test-runner* · depende de T-06
  **Hecho cuando:** `PresentationTests` y `NoteSearchUITests` en verde sin modificar ninguna prueba, y commit `refactor(presentation): extract shared search field`. Si falla y no se arregla sin cambiar "Mis notas", te aviso y se aplica la alternativa del plan.

## Paso 4 — Pantalla de ayuda (`feat(presentation)`)

- [x] **T-08 · ViewModel** — *yo* · depende de T-07 · RF-3, RF-10 a RF-13, RF-16, RF-20 a RF-24, RF-33, RF-34, CL-1 a CL-4 · D-4 a D-6
  Estado, intents, efectos y ViewModel, que pide las preguntas a `GetHelpQuestionsUseCase`.
- [x] **T-09 · Pruebas del ViewModel** — *test-writer* · depende de T-08 · **[P]** con T-10
  - Abrir y cerrar sin afectar a las demás; abiertas conservadas al filtrar y al borrar.
  - Búsqueda vacía, solo espacios, con resultados y sin ellos.
  - Con `ManualClock`: anuncio tras 1 s, cancelado al seguir escribiendo y al borrar.
  - Volver; volver a suscribirse a `effects()`.
- [x] **T-10 · Pantalla** — *yo* · depende de T-08 · RF-5 a RF-9, RF-14, RF-15, RF-21, RF-26, RF-31, RF-36, CL-5, CL-6 · D-8 a D-10
  `HelpRoute`, `HelpScreen`, textos en `Localizable.xcstrings` (solo claves nuevas) e identificadores. Previews en ambos temas: cerradas, una abierta, todas abiertas, con resultados, sin resultados y texto grande.
- [x] **T-11 · Cierre** — *test-runner* · depende de T-09 y T-10
  **Hecho cuando:** `PresentationTests` en verde, la app compila, las previews se han comparado con el Figma y commit `feat(presentation): add help screen`.

## Paso 5 — "Ajustes" y navegación (`feat(app)`)

- [x] **T-12 · Fila y navegación** — *yo* · depende de T-11 · RF-1, RF-2 · D-11, D-12
  Intent, efecto, `onOpenHelp`, `NotesDestination.help`, `AppContainer` y `NotesAppApp`. Se quita el código de las filas atenuadas.
- [x] **T-13 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-12
  El ViewModel de "Ajustes" pide abrir la ayuda. Se adapta la prueba de `NoteColorUITests` que espera atenuada esta fila.
  **Hecho cuando:** los tres targets en verde, la app compila, esa prueba de UI pasa y commit `feat(app): open help from settings`.

## Paso 6 — Pruebas de UI (`test(app)`)

- [x] **T-14 · `HelpUITests`** — *test-writer* · depende de T-13
  - Entrar desde "Ajustes"; volver con el botón y con el gesto; volver a entrar empieza de cero.
  - Abrir y cerrar; varias abiertas; valor "Abierta" o "Cerrada".
  - Buscar con y sin tildes, sin resultados y borrar con la "x".
  - Ocultar el teclado con "Buscar" y al desplazar.
  - Girar conserva búsqueda y preguntas abiertas.
  - Tema claro y oscuro.
  - Todas abiertas con el texto más grande: se llega a la última respuesta.
- [x] **T-15 · Suite completa** — *test-runner* · depende de T-14
  **Hecho cuando:** unitarias y UI en verde, con cualquier fallo repetido e investigado, y commit `test(app): cover help screen flows`.

## Paso 7 — Cierre

- [x] **T-16 · Arquitectura** — *architecture-reviewer* · depende de T-15
  **Hecho cuando:** sin violaciones.
- [x] **T-17 · Documentos** — *yo* · depende de T-16 · **[P]** con T-18
  Nota de cambio en las specs 005, 011, 012, 014, 015 y 016; `MEMORY.md`. Commit `docs: close spec 017 tasks`.
- [x] **T-18 · Revisión y demo** — *tú* · depende de T-15
  En ambos temas: pantalla frente al diseño, texto de las 12 respuestas, buscar con y sin tildes, sin resultados, borrar, abrir varias, girar, plegar, pasar a otra app y volver a entrar.
- [x] **T-19 · PR** — *yo* · depende de T-17, T-18 y de que lo pidas
  `/create-pr` hacia `main`.

## Trazabilidad

| Requisitos | Tareas |
|---|---|
| RF-1, RF-2 | T-12, T-13, T-14 |
| RF-3, RF-4 | T-08, T-09, T-14 |
| RF-5 a RF-9 | T-04, T-05, T-06, T-10, T-14 |
| RF-10 a RF-15 | T-08, T-09, T-10, T-14, T-18 |
| RF-16 a RF-26 | T-02, T-03, T-06, T-08, T-09, T-10, T-14 |
| RF-27 a RF-30 | T-10, T-14, T-18 |
| RF-31 a RF-36 | T-06, T-08, T-09, T-10, T-14 |
