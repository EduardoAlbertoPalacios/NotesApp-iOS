# Plan 017 — Ayuda y comentarios

**Estado:** aprobado (2027-01-01), con las preguntas suministradas por un repositorio.

Implementa la [spec 017](spec.md) (aprobada el 2027-01-01). Sigue `CLAUDE.md` y `.claude/rules/`. Toca cuatro módulos (todos salvo `Common`): `Domain` (modelo, repositorio, caso de uso y regla de búsqueda), `Data` (repositorio con las preguntas), `Presentation` (pantalla nueva y fila de "Ajustes") y `NotesApp` (composición y navegación). Las preguntas siguen el recorrido de las demás funciones: repositorio → caso de uso → ViewModel → pantalla. No se guarda nada, no cambia el esquema de SwiftData y no hay dependencias nuevas.

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Regla de búsqueda | `NoteSearch` gana una función que compara un texto cualquiera con las palabras buscadas, extraída de la que ya usa con las notas. `HelpSearch.filter(_:query:)`, en `Domain/Help/`, la aplica a la pregunta y su respuesta. El ViewModel usa `HelpSearch` directamente | RF-17 y RF-18 piden las mismas reglas que "Mis notas", cuyo comportamiento no cambia. Es una regla pura y sin estado, como `NoteSearch` (excepción de `CLAUDE.md`) |
| D-2 | Repositorio | En `Domain/Help/`: `struct HelpQuestion` (`Identifiable`, `Hashable`, `Sendable`; `id`, `question`, `answer`) y `protocol HelpRepository: Sendable { func questions() -> [HelpQuestion] }`. En `Data/Help/`: `HelpRepositoryImpl` (`internal`), expuesto con `DataAssembly.makeHelpRepository()` | La pantalla no sabe de dónde salen las preguntas. Si un día vienen de un servidor, cambia `Data`; el contrato ganaría entonces `async` y errores. Hoy van dentro de la app y no pueden fallar, así que no se añaden |
| D-3 | Caso de uso y textos | `GetHelpQuestionsUseCase`, el único acceso del ViewModel a las preguntas. Los textos van en un `Localizable.xcstrings` propio de `Data` (`Data/Resources/`), y `Package.swift` declara esa carpeta con `resources: [.process("Resources")]` | Regla de `CLAUDE.md`: los ViewModels dependen de casos de uso, nunca de repositorios. Los textos visibles van en un catálogo; `Data` no puede leer el de `Presentation`, y hoy no tiene ninguno |
| D-4 | Estado | `HelpState`: `questions` (del caso de uso, en el `init` del ViewModel), `searchText` y `expandedIDs: Set<HelpQuestion.ID>`. `results`, `isSearching` y `hasNoResults` se calculan a partir de ellos | Las abiertas se guardan por identificador, aparte de los resultados: así se conservan al filtrar (RF-24, CL-4). Con 12 preguntas, calcular al vuelo no cuesta |
| D-5 | Intents y efectos | `HelpIntent`: `.backTapped`, `.searchTextChanged(String)`, `.clearSearchTapped`, `.questionTapped(id)`. `HelpEffect`: `.close` y `.announce(HelpAnnouncement)`, con `.results(Int)` y `.noMatches(String)` | Patrón de las demás pantallas |
| D-6 | Anuncio de resultados | El ViewModel espera 1 s con un `Clock` inyectado y cancela la espera en cada cambio, como "Mis notas" | RF-33 y RF-34, probados con `ManualClock` sin esperas reales |
| D-7 | Buscador compartido | Se extrae de `NoteListScreen` una vista `SearchField` a `DesignSystem/` (texto, ayuda, foco, identificadores y acciones). La usan "Mis notas" y la ayuda | Lupa, "x", tecla "Buscar" y VoiceOver salen iguales en las dos pantallas. **Toca código de la spec 004**, sin cambiar su aspecto ni sus identificadores: lo cubre `NoteSearchUITests` |
| D-8 | Fila de pregunta | Botón a todo el ancho con la pregunta y la flecha; la respuesta, debajo y fuera del botón. No se usa `DisclosureGroup` | Su flecha no es la del diseño (derecha cerrada, arriba abierta; RF-14, RF-15). La respuesta es un elemento aparte para VoiceOver |
| D-9 | VoiceOver en la pregunta | `accessibilityValue` "Abierta" o "Cerrada" | RF-31. Se puede comprobar con XCUITest |
| D-10 | Conservar el estado | El ViewModel vive en `@State` de `HelpRoute`. No se usa `@SceneStorage` | Sobrevive a girar, plegar y pasar a segundo plano (RF-27 a RF-29); al volver a entrar se crea otro (RF-30); al cerrar el sistema la app se pierde, como pide CL-7 |
| D-11 | Navegación | `NotesDestination.help`; `SettingsIntent.helpRowTapped`, `SettingsEffect.openHelp` y `onOpenHelp` en `SettingsRoute` | Igual que "Papelera" y "Exportar notas" |
| D-12 | "Ajustes" | La fila usa el mismo botón que "Exportar notas" y conserva su identificador. Se quitan `disabledRow` y `disabledOpacity` | RF-1. Era la última fila atenuada, así que ese código queda sin uso |
| D-13 | Gesto de volver | `swipeBackEnabled()`, en `DesignSystem/`, reactiva el gesto del sistema mientras la ayuda está visible y lo deja como estaba al salir. **Añadida el 2027-01-01, después de aprobar el plan** | RF-4. Ocultar la barra de navegación lo desactiva, lo que ya pasaba en "Ajustes" y "Papelera". El editor lo necesita desactivado |

### Diseño
Comparado con los marcos 102:2 (claro) y 102:68 (oscuro):

| Tema | Propuesta |
|---|---|
| Forma del buscador | Cápsula, como en "Mis notas" y en la captura de Android. **El Figma lo dibuja como rectángulo redondeado** |
| "x" del buscador | La de "Mis notas", dentro de un círculo. El Figma no la dibuja |
| Primera pregunta | El Figma la muestra abierta como ejemplo; al entrar salen todas cerradas (RF-10) |
| "Valora la app" | Está en el Figma y no se implementa (fuera de alcance) |
| Colores | Los de `Palette` ya existentes. Texto secundario calculado: 4,74:1 sobre el bloque en claro y 5,49:1 en oscuro; cumple 4,5:1 |
| Sin resultados | Mensaje dentro de un bloque como el de las preguntas, bajo el título de la sección (captura de Android) |
| Animación al abrir y cerrar | 0,2 s. Con "Reducir movimiento", sin animación |
| Identificadores de UI | `help.screen`, `help.backButton`, `help.searchField`, `help.searchClearButton`, `help.question.<id>`, `help.answer.<id>`, `help.noResults` |

## Pasos

Las pruebas las escribe el agente `test-writer`. Cada paso termina con las pruebas de los módulos tocados en verde y un commit.

### Paso 0 — Rama
- Cerrar antes `fix/emoji-replacement`, que tiene cambios sin commit.
- Crear `feat/017-help` desde `origin/main` y commitear spec, plan y tareas (`docs: add spec 017, plan and tasks`).

### Paso 1 — Domain (`feat(domain)`)
- Modelo, protocolo, caso de uso y búsqueda (D-1 a D-3).
- Pruebas: el caso de uso devuelve lo que da un repositorio fake, en su orden. `HelpSearch`: una y varias palabras, repartidas entre pregunta y respuesta, tildes, mayúsculas, "ñ", orden y sin palabras. Las de `NoteSearch` siguen en verde sin tocarlas.

### Paso 2 — Data (`feat(data)`)
- `HelpRepositoryImpl`, catálogo de textos, `Package.swift` y `DataAssembly` (D-2, D-3).
- Pruebas: 12 preguntas en el orden de la spec, identificadores sin repetir y textos iguales a los de la tabla.

### Paso 3 — Buscador compartido (`refactor(presentation)`)
- D-7.
- Pruebas: `NoteSearchUITests` completa, sin modificarla.

### Paso 4 — Pantalla de ayuda (`feat(presentation)`)
- Carpeta `Help/`: estado, intents, efectos, ViewModel, Route, Screen, textos de la pantalla e identificadores (D-4 a D-6, D-8 a D-10).
- En el `Localizable.xcstrings` de `Presentation`, insertar solo las claves nuevas.
- Previews en ambos temas: cerradas, una abierta, todas abiertas, con resultados, sin resultados y texto grande.
- Pruebas del ViewModel, con un `HelpRepository` fake: abrir y cerrar sin afectar a las demás; buscar en pregunta y en respuesta; orden; solo espacios; sin resultados; borrar; abiertas conservadas al filtrar; anuncios tras 1 s y cancelados al seguir escribiendo; volver; suscribirse otra vez a los efectos.

### Paso 5 — "Ajustes" y navegación (`feat(presentation)`, `feat(app)`)
- D-11 y D-12. `AppContainer` crea el repositorio y el caso de uso, y `NotesAppApp` lo pasa a `HelpRoute`.
- Pruebas: el intent emite `.openHelp`.

### Paso 6 — Pruebas de UI (`test(app)`)
`HelpUITests`:
- Abrir desde "Ajustes" y volver con el botón y con el gesto.
- Abrir y cerrar preguntas; varias abiertas a la vez.
- Buscar con y sin tildes, sin resultados y borrar con la "x".
- Ocultar el teclado con "Buscar" y al desplazar.
- Girar conserva búsqueda y preguntas abiertas; volver a entrar empieza de cero.
- Entrar en tema claro y en oscuro.
- Con todas abiertas y el texto más grande se llega a la última respuesta.

Se adapta la prueba de `NoteColorUITests` que espera atenuada esta fila. Después, suite de UI completa, en un solo simulador.

### Paso 7 — Cierre
- `architecture-reviewer` sin violaciones y `test-runner` en verde.
- Nota de cambio en las specs 005, 011, 012, 014, 015 y 016.
- Revisión contigo de la pantalla y de las 12 respuestas; demo manual.
- Actualizar `MEMORY.md` y, cuando lo pidas, abrir el PR.

## Trazabilidad RF → prueba

| RF | Dónde se prueba |
|---|---|
| RF-1, RF-2 | Unitaria de "Ajustes" + UI |
| RF-3, RF-4 | Unitaria del ViewModel (botón) + UI |
| RF-5 a RF-7 | UI + previews |
| RF-8 | Unitarias del repositorio y del caso de uso + UI |
| RF-9 | UI en ambos temas + previews comparadas con Figma |
| RF-10 a RF-13 | Unitarias del ViewModel + UI |
| RF-14, RF-15 | Previews + demo |
| RF-16 a RF-21 | Unitarias de `HelpSearch` y del ViewModel + UI |
| RF-22 a RF-24 | Unitarias del ViewModel + UI |
| RF-25, RF-26 | UI |
| RF-27, RF-28 | UI al girar; plegar y desplegar, a mano |
| RF-29 | UI o demo, según lo estable que sea pasar a otra app en el simulador |
| RF-30 | UI |
| RF-31, RF-32, RF-35 | UI (etiqueta y valor) |
| RF-33, RF-34 | Unitarias con `ManualClock` |
| RF-36 | UI con texto grande + previews |

## Riesgos y pendientes
- **Extraer el buscador (D-7):** el foco y el cierre del teclado de "Mis notas" ya dieron problemas (PR #16). Si `NoteSearchUITests` falla por la extracción y no se arregla sin cambiar su comportamiento, se deja "Mis notas" como estaba y la ayuda lleva su propio buscador; te avisaría.
- **Respuestas que describen botones sin texto:** "Fijar nota", "Compartir nota" y "Color de la nota" son iconos; quien ve la pantalla no lee esos nombres. Se revisa contigo en el paso 7.
- **iPad y VoiceOver real:** sin simulador de iPad ni iPhone físico, quedan sin comprobar.
