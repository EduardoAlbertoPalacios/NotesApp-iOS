# MEMORY.md — Estado del proyecto

> Registro breve (máx. ~50 líneas) del estado y las decisiones. Las reglas permanentes van en `CLAUDE.md`.
> No confundir con la memoria automática de Claude Code (`~/.claude/projects/.../memory/`).

_Última actualización: 2026-12-09_

## Estado actual

- La app muestra la pantalla "Mis notas" (spec 001). Compila y corre en el simulador `iPhone Duo`.
- `CLAUDE.md` define la arquitectura objetivo (Clean Architecture + MVI, paquete local `NotesKit` con `Presentation`, `Domain`, `Data`, `Common`).
- **Specs 001 ("Mis notas" en cuadrícula, Figma `JyeMmyDAEO1Y52QnwKwgGH`) y 002 (crear/editar) fusionadas en `main`** (PR #1). Decisiones de la 002: color de nota nueva aguamarina, notas de ejemplo sin categoría. Pendiente de la 001: orden de VoiceOver de las tarjetas (hoy, posición vertical).
- **Spec 003 (eliminar notas) implementada y fusionada en `main`** (PR #2, 2026-11-27): 201 pruebas unitarias + 31 de UI, `architecture-reviewer` sin violaciones y demo manual hecha. También se quitó el `catch` genérico del guardado automático del editor (spec 002). Pendiente: las pruebas de UI de "Deshacer" fallan a veces en ejecución paralela (el aviso de 5 s caduca antes del toque); propuesta: argumento de lanzamiento que alargue el aviso solo en pruebas de UI.
- **Spec 004 (buscar notas) fusionada en `main`** (PR #4): 293 pruebas unitarias + 41 de UI, `architecture-reviewer` sin violaciones y demo manual hecha. Basada en la spec de Android; los filtros siguen sin función. RF-30/RF-31 (restaurar la búsqueda con `@SceneStorage`) solo se comprueban a mano.
- **Spec 005 (color de las notas y predeterminado) fusionada en `main`** (PR #5): Ajustes del Figma (solo "Color predeterminado" funciona), paleta de 8 colores (`aqua` se muestra "Cielo"; nuevos `plain` "Sin color" y `sand` "Arena"), hoja de color en Ajustes y en el editor, y fondo del editor con el color de la nota (añadido tras implementar: RF-66 a RF-69). 355 pruebas unitarias + 49 de UI, `architecture-reviewer` sin violaciones y demo manual hecha. Sin esquema nuevo: el color se guarda como `rawValue`. El editor recibe `NoteEditorTarget`, no `NotesDestination`.
- **Spec 006 (formato de texto) fusionada en `main`** (PR #6): negrita, subrayado y tachado solo desde «Aa» (popover que no quita el foco); `UITextView` con `allowsEditingTextAttributes = false` (sin menú de formato, ⌘B/⌘I/⌘U inertes, pega sin formato); `NoteText` con tramos normalizados y reglas puras en `NoteFormatting` (offsets UTF-16, rango ampliado a caracteres completos); formato en el JSON de bloques (`styles`), sin esquema nuevo; escribir sobre una selección toma el formato de su primer carácter (RF-38). 507 pruebas unitarias en verde y 25 de UI de editor y formato; `architecture-reviewer` con arreglos aplicados (`eb930d9`). Pendiente: lint de longitud de línea en `NoteBlocksCoderFormattingTests` (6 avisos), ejecución completa de `test-runner` (T-24) y demo manual (T-25): escuchar VoiceOver en un iPhone físico y decidir si separar tramos contiguos (hoy se leen pegados: «mañananegrita, …»).
- **Spec 007 (lista de tareas) fusionada en `main`** (PR #7, 2026-12-07): el contenido es un solo `UITextView` (`NoteContent` = un `NoteText` + tipo por línea) con casillas `UIButton` superpuestas; las ediciones se deducen comparando texto (sufijo primero, acotado por el cursor) y las reglas viven en `NoteChecklist`. Sin esquema nuevo: las tareas guardan `styles` en el JSON. Decisiones: las tareas admiten formato; Intro al inicio de una tarea con texto inserta encima una vacía y la tarea conserva su estado; solo tareas vacías = nota vacía; casillas con el texto de la tarjeta (contraste ≥ 3:1). 647 pruebas unitarias + 71 de UI en verde. Hallazgo medio del `architecture-reviewer` corregido (el editor usa `NoteDraft.isEmptyWhenCleaned` de Domain); quedan 3 menores. Pendiente: demo manual (VoiceOver, dictado, teclado japonés, giro) y rama local `poc/007-checklist` por borrar. La prueba de menú de edición de la 006 que fallaba pasó en las dos ejecuciones completas de la rama 008.
- **Spec 008 (deshacer y rehacer) fusionada en `main`** (PR #8): historial puro en `Domain` (`NoteUndo`, instantáneas de título + contenido + cursor, límite 100); el ViewModel agrupa (espacio, `\n`, 1 s con `Clock`) y restaura; `NoteEditorUndoManager` une botón, agitar, tres dedos y ⌘Z/⇧⌘Z; el título es un `UITextView` (`TitleTextView`); la app declara `es` como región. Demo manual correcta (2026-12-08).
- **Spec 009 (filtrar por categoría) en `feat/009-category-filter`** (PR #9): los chips "Todas"/"Trabajo"/"Personal" filtran en memoria en el ViewModel (`selectedCategory: NoteCategory?`, `nil` = Todas; `categoryNotes` solo con categoría y `notesInFilter` calculado). Se combina con la búsqueda; "Nueva nota" abre con la categoría del filtro (`.newNote(category:)` en `NotesDestination` y `NoteEditorTarget`); el filtro no se guarda y vuelve a "Todas" al quedarse sin notas. Chips con zona táctil de 44 pt (la fila crece 8 pt, aceptado). 817 pruebas unitarias + 99 de UI (5 saltadas) en verde; las de UI que tocaban tarjetas usan `tapOnScreen` (f90c9dd). La prueba del menú de edición de la 006 sigue siendo intermitente (falló 1 de 2 suites completas, pasa aislada). Demo manual hecha y correcta (2026-12-09).
- **Pendiente de crear:** `docs/constitution.md`.

## Decisiones

- **El documento se ajusta al proyecto, no al revés:** iOS 27.0 como mínimo y Swift 5 + `MainActor` por defecto en el target de la app. Los targets de `NotesKit` usan el modo Swift 6 estricto que trae `swift-tools-version` 6.x.
  _Por qué:_ es la configuración que ya tenía el `.xcodeproj`; se evita migrar el target de la app.
- **Efectos MVI con `func effects()`, que crea un stream nuevo por suscripción**, en lugar de un `let effects` creado en el `init`.
  _Por qué:_ un `AsyncStream` se cierra para siempre cuando se cancela el `.task` que lo consume (por ejemplo al hacer push de otra pantalla), y después ya no llegan efectos.
- **Pruebas del paquete con `xcodebuild test` en simulador**, no con `swift test`.
  _Por qué:_ los targets son iOS 27 y `swift test` compila para macOS.
- **Helpers y fakes de pruebas en `Support/` dentro de cada target de pruebas**, no en `Common`.
- **Errores esperables con typed throws** (`async throws(SaveNoteError)`), no con `Result`.
  _Por qué:_ en Swift el tipo de error queda en la firma y el compilador obliga a manejarlo; encaja con "escrituras `async throws`" ya documentado.
- **Persistencia solo con SwiftData** (`VersionedSchema` + `MigrationStage`, nunca Room ni guías de Android). La skill `room-migration` está desactivada en `.claude/settings.json`.

## Errores a evitar

- Agentes con `isolation: worktree`: el worktree nace en `main`, no en la rama actual. Pedirles `git reset --hard <hash>` al empezar y no usar `git stash` (la pila se comparte entre worktrees). Para trabajar en paralelo, un simulador clonado por agente (`simctl create "iPhone Duo X" …`); que devuelvan sus pruebas como parche en el scratchpad y aplicarlo con `git apply`.
- `xcodebuild -scheme NotesKit-Package -only-testing:X` compila todos los targets de prueba: si uno no compila, nada corre. Esquema temporal con solo ese target en `.swiftpm/xcode/xcshareddata/xcschemes/` (ignorado por git).
- "La app se detiene" al ejecutar desde Xcode: revisar primero puntos de interrupción del usuario (`xcuserdata/.../Breakpoints_v2.xcbkptlist`).
- Pruebas de UI con el aviso "Deshacer" (5 s): cada consulta de XCUITest tarda ~1 s; esperar el aviso nada más volver a la lista y agrupar comprobaciones en un `app.snapshot()`.
- `@SceneStorage` no se prueba con XCUITest: pasar a segundo plano y relanzar a veces restaura y a veces no (iOS no siempre guarda antes de que XCUITest termine la app).
- Si las pruebas de UI se cuelgan ("unable to connect to deviceservice", "Timed out while loading Accessibility"): `xcrun simctl shutdown all`, arrancar `iPhone Duo` y ejecutar con `-parallel-testing-enabled NO`; si sigue (Xcode abierto muchas horas), reiniciar el Mac. `timeout` no existe en macOS.
- Swift 6 estricto en pruebas: no pasar un `AsyncStream.Iterator` como `inout` a un helper `async` (error de data race); llamar a `next()` en la propia prueba.
- Solo existe y se admite el simulador `iPhone Duo` (runtime iOS 27.1): ni `iPhone 16`/`17` ni iPads ("Incompatible device"). La demo y las pruebas de UI en iPad de la spec 001 no se pueden ejecutar por ahora.
- Simulador `iPhone Duo`: tras desplegarlo deja de entregar toques a la app abierta (también a Ajustes: no es la app). Plegar y desplegar otra vez, o abrir la app ya desplegado.
- XCUITest toca el centro de una tarjeta aunque esté bajo "Nueva nota" o el aviso "Deshacer" (flotantes): el toque deshace o crea una nota. Usar `tapOnScreen` (desplaza y toca el borde superior). Si un cambio mueve la cuadrícula de "Mis notas", ejecutar `NotesAppUITests` completo.
- No editar `project.pbxproj` para agregar archivos (*synchronized groups*).
- El Figma MCP (plan Starter) tiene un límite de llamadas: si se agota, pedir al usuario el marco exportado como PNG.
- Lógica con espera (guardado automático): probar con `ManualClock` + `waitUntil` de `PresentationTests/Support`, nunca con esperas reales.
- Al editar `Localizable.xcstrings` con un script, insertar solo las claves nuevas: reescribir el JSON entero cambia el formato de las existentes.
- `-only-testing` de una sola prueba de Swift Testing lleva paréntesis: `'DomainTests/<Suite>/<funcion>()'`. Sin ellos `xcodebuild` ejecuta 0 pruebas y aun así dice `** TEST SUCCEEDED **`.
- `Date.FormatStyle` en `es` con 12 h separa "p. m." con U+202F (espacio fino de no separación), no con espacios normales: en pruebas compara con `\u{202F}`. Se acepta tal cual, sin normalizar.
- Con la región `es`, el menú de edición compacto pagina: «Seleccionar todo» y «Autorrellenar» pasan a «Página siguiente». En XCUITest, buscar opciones por etiqueta en cualquier tipo de elemento y pasar de página.
- Simulador: el primer atajo de teclado físico tras escribir con el teclado en pantalla se pierde (XCUITest). Enviar antes un atajo inerte (⌘B). Agitar: `xcrun simctl notify_post booted com.apple.UIKit.SimulatorShake`.
- `UndoManager` propio: desactivar el registro en `init`, no sobrescribir los métodos de registro (la variante con bloque lanza excepción). `swift format lint` fuera del repo no lee `.swift-format`; en zsh un glob sin coincidencias corta la cadena `&&`.
- `String(localized:defaultValue:)` no admite interpolación en la clave (pide `StaticString`): usar `String(localized: "\(a): \(b)", bundle: .module)`, que genera la clave `%@: %@`.
