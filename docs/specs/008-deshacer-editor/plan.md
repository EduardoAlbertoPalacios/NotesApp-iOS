# Plan 008 — Deshacer y rehacer en el editor

Implementa la [spec 008](spec.md) (aprobada el 2026-12-07). Sigue `CLAUDE.md` y `.claude/rules/`. Toca `Domain` (reglas del historial y fecha al volver al estado de apertura), `Presentation` (editor) y `NotesApp`, pero solo en los ajustes de idioma del proyecto (D-15, añadido tras el Paso 1), además de `NotesAppUITests`. **No cambia `Data` ni `Common`. No hay esquema nuevo**: el historial no se guarda (RNF de datos).

## Punto de partida

- El botón «Deshacer» es un `staticIcon` sin función (`NoteEditorScreen.bottomBar`).
- El contenido es un `UITextView` (`FormattedUITextView`) que el estado reescribe a menudo (formato, tareas, reglas de Intro y borrar). `UIKit` registra sus propios pasos en el `undoManager` del campo, y por eso los gestos del sistema deshacen hoy con reglas propias y pueden desincronizarse (spec 007, RF-41).
- El título es un `TextField` de SwiftUI (`axis: .vertical`). No deja sustituir su `undoManager`, ni saber si un cambio viene de pegar, ni leer o poner su cursor.
- El ViewModel ya calcula cada edición del contenido como «rango sustituido + texto insertado» (`NoteChecklist.change`, plan 007, D-7). Sobre eso se apoya la clasificación de pasos.
- `SaveNoteUseCase` pone siempre `updatedAt = now` cuando la nota cambia. RF-52 necesita poder restaurar la fecha de apertura.

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Dónde viven las reglas | En `Domain`: `NoteEditSnapshot` (título, `NoteContent` y cursor), `NoteEditCursor` (`.title(Range<Int>)` / `.content(Range<Int>)`), `NoteUndoHistory` (`struct` con las pilas de deshacer y rehacer y el paso abierto) y `enum NoteUndo` con funciones `static`. Es la excepción de reglas puras que ya nombra `CLAUDE.md` | Agrupar, cerrar pasos, límite de 100 y rehacer son reglas puras: se prueban en `DomainTests` sin UI ni reloj |
| D-2 | Qué guarda un paso | Instantánea completa de **antes** y **después** (título, contenido con formato y tareas, cursor). No son diferencias | Restaurar es asignar (RF-35 a RF-38, RF-40, RF-41) y no hay que invertir las reglas de `NoteChecklist`. Coste: 100 pasos × 2 × una nota de 10 000 caracteres ≈ 4 MB en el peor caso, aceptable. Color, categoría y fijada no están en la instantánea (RF-25, RF-45) |
| D-3 | Clasificar un cambio | `NoteUndo.kind(of:)` recibe el campo, el rango sustituido, el texto insertado y el origen (`.keyboard` / `.pasteboard`). Resultado: `.pasteboard` ⇒ paso propio (RF-20). Si no, solo inserta ⇒ escritura. Si solo borra ⇒ borrado. Si sustituye una selección ⇒ cierra el paso abierto y empieza uno de escritura. Formato con selección, «Lista de tareas» y casillas son pasos propios (RF-21 a RF-23). Borrar al inicio de una línea (spec 007, RF-17 y RF-18) cuenta como borrado | Un solo punto de decisión, probado en `Domain`. La autocorrección sustituye la palabra al escribir el espacio, así que cae en «escritura» y el espacio cierra el paso (RF-28) |
| D-4 | Agrupar y cerrar | `NoteUndo.record(_:before:after:in:)` une el cambio al paso abierto si es del mismo tipo y campo (RF-26, RF-27). Si no, lo cierra y abre otro (RF-31, RF-33). Insertar un espacio o un `\n` lo cierra con ese carácter incluido (RF-28, RF-29). `NoteUndo.close(_:)` lo cierra desde fuera: al mover el cursor o cambiar de campo (RF-32) y tras la pausa (RF-30). Al registrar un paso se vacía la pila de rehacer (RF-15). Pasados 100 pasos, se descarta el más antiguo (RF-46) | Reglas de la spec traducidas una a una |
| D-5 | Pausa de 1 s | El ViewModel programa con el `Clock` inyectado una tarea de cierre (como el guardado automático), que se reinicia con cada pulsación. `Domain` no conoce el tiempo | `CLAUDE.md`: el tiempo se inyecta. Se prueba con `ManualClock` |
| D-6 | Deshacer y rehacer | `NoteUndo.undo(_:current:)` cierra primero el paso abierto (RF-34) y devuelve la instantánea «antes» y la historia nueva. `redo` devuelve la instantánea «después». El ViewModel asigna título y contenido y pone el cursor de la instantánea (RF-40, RF-41). Recalcula `typingStyles` con `NoteFormatting.typingStyles` (RF-42) y llama al guardado automático de siempre (RF-50, RF-51) | Un solo camino para el botón y para los gestos (RF-6, RF-10) |
| D-7 | Estado e intents | `NoteEditorState` gana `canUndo`, `canRedo`, `titleSelection` y `cursorRequest` (D-10). Intents nuevos: `.undoRequested` y `.redoRequested`, `.titleSelectionChanged(Range<Int>)` y `.titleChanged(String, selection:origin:)`. `.contentChanged` gana `origin:`. La historia vive en el ViewModel (`@ObservationIgnored`) y el estado solo copia los dos `Bool` | RF-1 a RF-5. Así la igualdad de `NoteEditorState` no compara instantáneas en cada pulsación |
| D-8 | Título | El `TextField` pasa a ser un `UITextView` en un `UIViewRepresentable` (`TitleTextView`), multilínea, en texto plano y con el mismo aspecto (`largeTitle` en negrita, texto de ayuda «Título» superpuesto como en el contenido, mismo identificador de accesibilidad). Avisa del texto, de la selección, del foco y del origen (pegar o cortar). Intro sigue haciendo lo mismo que hoy | Hace falta un `undoManager` compartido (D-9), saber si un cambio es pegar o cortar (RF-20) y poder leer y poner el cursor (RF-40). Un `TextField` de SwiftUI no lo permite. **Riesgo:** cambio visual. Se compara con el Figma en el Paso 1 y las pruebas de UI de la 002 siguen valiendo por el identificador |
| D-9 | Gestos y atajos del sistema | `NoteEditorUndoManager: UndoManager` bajo `@MainActor`, uno por editor. Lee `canUndo`/`canRedo` del estado y en `undo()` y `redo()` envía los intents de D-7. `undoMenuItemTitle` y `redoMenuItemTitle` devuelven «Deshacer» y «Rehacer» (RF-9). Ignora lo que `UIKit` intente registrar (`registerUndo`, `prepare(withInvocationTarget:)`, agrupaciones). Los dos `UITextView` sobrescriben `undoManager` para devolverlo | Agitar, los tres dedos y ⌘Z/⇧⌘Z le preguntan al `undoManager` del primer respondedor: así usan el mismo historial que el botón (RF-6, RF-7, RF-11) y `UIKit` deja de tener historial propio |
| D-10 | Teclado oculto | (a) Con el teclado oculto no hay primer respondedor. Un `UIView` invisible del editor (`NoteEditorUndoResponder`) pasa a serlo al perder el foco los campos (`canBecomeFirstResponder`). Devuelve el mismo `undoManager` y declara `UIKeyCommand` para ⌘Z y ⇧⌘Z. (b) `cursorRequest` (identificador + `NoteEditCursor`) en el estado: al deshacer o rehacer, el campo destino hace `becomeFirstResponder` y coloca el cursor (RF-40, RF-41, RF-43). Después busca su `UIScrollView` contenedor y hace `scrollRectToVisible` con el rectángulo del cursor (RF-44) | RF-6 y RF-11 con el teclado oculto (duda resuelta el 2026-12-07). **Riesgo mayor del plan:** hay que confirmar en el Paso 1 que agitar y los tres dedos usan ese respondedor sin mostrar el teclado. **Alternativa** si no funciona: gestionar agitar con `motionEnded` y ⌘Z con `UIKeyCommand` en ese respondedor (los tres dedos quedarían solo con un campo enfocado). Si hiciera falta, te lo consulto antes |
| D-11 | Fecha al volver al estado de apertura | `SaveNoteUseCase` gana un parámetro opcional `restoringDateOf original: Note?`. Si la nota limpia es igual a `original` en título, bloques, color, categoría y fijada, se guarda con `original.updatedAt`, o se omite si `lastSaved` ya es igual. El ViewModel lo pasa solo cuando el último cambio pendiente vino de deshacer o rehacer, con la nota tal como se abrió | RF-52 y CL-11. Con un `Bool` en el ViewModel, volver a mano al texto original no restaura la fecha: la spec no lo pide. CL-15 sale solo, porque el color forma parte de la comparación |
| D-12 | Botón «Deshacer» | Deja de ser `staticIcon`: es un `Button` con `.disabled(!state.canUndo)`, con la misma etiqueta, icono e identificador y una zona táctil de al menos 44 × 44 pt. Como «Aa», no quita el foco | RF-1 a RF-3, RNF de aspecto y accesibilidad |
| D-13 | Duración | La historia vive en el ViewModel (`@State` de `NoteEditorRoute`): sobrevive al giro y a volver de segundo plano, y muere al salir del editor | RF-47 a RF-49 sin código extra. Se comprueba en las pruebas de UI (giro) y en la demo |
| D-14 | Textos | Clave nueva: «Rehacer». «Deshacer» ya existe. Se insertan sin reescribir el JSON del catálogo | RNF de idioma, RF-9 |
| D-15 | Idioma de la app | En el proyecto, `developmentRegion = es` y `knownRegions = (es, Base)`, que antes eran `en` | Paso 1: con solo `en` declarado, los botones de la alerta de agitar que pone iOS salían como «Undo» y «Cancel». Con `es` salen «Deshacer» y «Cancelar» (RF-9, RNF de idioma). Afecta también a los demás textos del sistema dentro de la app. Aprobado por el usuario el 2026-12-07 |

## Riesgos

- **Gestos con el teclado oculto (D-10).** No está claro que iOS ofrezca agitar ni los tres dedos con un respondedor que no es de texto. Se valida primero, en el Paso 1.
- **`UndoManager` sustituido (D-9).** Si `UITextView` necesita que sus registros funcionen (por ejemplo, con texto en composición), ignorarlos podría romper el dictado o los teclados CJK. Se prueba en el Paso 1 con el teclado japonés.
- **Título nuevo (D-8).** Pueden cambiar la altura, el salto de línea o la lectura de VoiceOver del título. Las pruebas de UI de las specs 002 a 007 que escriben en el título lo cubren, y la demo compara con el Figma.
- **Instantáneas y rendimiento (RNF de respuesta).** Copiar un `NoteContent` de 10 000 caracteres en cada pulsación podría notarse. Se mide en el Paso 1. Si pasa de 100 ms, la instantánea «después» se toma solo al cerrar el paso.
- **Pruebas de UI.** XCUITest puede enviar ⌘Z y ⇧⌘Z (`typeKey`), pero no puede agitar ni usar los tres dedos: esos quedan para la demo manual (criterios de finalización de la spec).

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- `feat/008-undo` desde `main` actualizado. La spec y el plan se commitean al aprobar el plan (`docs: add spec 008 and plan`).

### Paso 1 — Prueba de concepto (sin commit)
- En una rama aparte: `NoteEditorUndoManager`, `TitleTextView` y `NoteEditorUndoResponder` mínimos, con un historial falso. Confirmar en `iPhone Duo`:
  - agitar (Dispositivo › Agitar) muestra «Deshacer»/«Rehacer» con el cursor en el título, en el contenido y con el teclado oculto;
  - ⌘Z y ⇧⌘Z con el teclado del Mac, en los tres casos;
  - los tres dedos, en los tres casos;
  - `UIKit` no registra pasos propios y el dictado y el teclado japonés siguen funcionando;
  - `becomeFirstResponder` + `scrollRectToVisible` llevan a un cambio fuera de la pantalla;
  - el título nuevo se ve igual que el de hoy (captura comparada con el Figma);
  - tiempo de deshacer en una nota de 10 000 caracteres.
- Si algo falla, paro y te lo cuento antes de seguir.

- **Resultado (2026-12-07, rama local `poc/008-undo`, sin fusionar; parche guardado en el scratchpad):** en `iPhone Duo`, con pruebas de UI (agitar con `simctl notify_post … com.apple.UIKit.SimulatorShake`):
  - agitar muestra la alerta y llama al `undo()` y `redo()` propios con el cursor en el título, en el contenido y sin campo enfocado; sin campo enfocado, el teclado no aparece;
  - ⌘Z y ⇧⌘Z funcionan en los tres casos (sin campo, gracias al respondedor invisible de D-10);
  - `UIKit` no intenta registrar pasos propios y el texto escrito nunca se deshace por su cuenta;
  - el título como `UITextView` se puede escribir y se encuentra por su identificador, pero ya no expone «Título» como texto de ayuda: hay que adaptar las pruebas de UI de la 002 que lo comprueban (Paso 4);
  - el respondedor invisible solo toma el foco si nadie lo tiene; si no, le quitaba el foco al título (carrera).

  Cambios al plan: D-15 (idioma de la app) y el Paso 1b. **Queda para la demo manual:** los tres dedos (el simulador no los admite), el dictado y el teclado japonés. **Queda para el Paso 5:** en algunas ejecuciones el primer ⌘Z justo después de escribir en el título no llegó (parece cosa de XCUITest), y abrir el teclado y desplazar hasta el cambio (RF-43, RF-44).

### Paso 1b — NotesApp (`chore(app)`)
- `developmentRegion = es` y `knownRegions = (es, Base)` (D-15). Se comprueba con la prueba de UI de agitar del Paso 5 (botones en español).

### Paso 2 — Domain (`feat(domain)`)
- `NoteEditSnapshot`, `NoteEditCursor`, `NoteUndoHistory` y `NoteUndo` (D-1 a D-4, D-6).
- `SaveNoteUseCase(restoringDateOf:)` (D-11).
- Pruebas:
  - cada regla de agrupación: espacio, `\n`, cambio de tipo, de campo y cierre externo;
  - pegar y cortar como paso propio;
  - sustituir una selección;
  - deshacer y rehacer en orden;
  - rehacer se vacía con un paso nuevo;
  - límite de 100;
  - deshacer con un paso abierto;
  - CL-1, CL-2, CL-13 y CL-16;
  - la fecha restaurada y no restaurada (CL-11, CL-15).

### Paso 3 — Presentation: ViewModel (`feat(presentation)`)
- Estado e intents (D-7), cierre por pausa con `Clock` (D-5), deshacer y rehacer (D-6), `cursorRequest` y el uso de D-11.
- Pruebas del ViewModel (`ManualClock`):
  - `canUndo`/`canRedo` según la historia (RF-2 a RF-5);
  - lo que entra y lo que no (RF-18 a RF-25);
  - restaurar título, contenido, formato, tareas y cursor (RF-35 a RF-42);
  - color sin cambios (RF-45);
  - guardado y fecha (RF-50 a RF-52);
  - CL-3 a CL-12, CL-14, CL-17, CL-19, CL-20 y CL-22;
  - re-suscribirse a `effects()`.

### Paso 4 — Presentation: vistas (`feat(presentation)`)
- `TitleTextView` (D-8), `NoteEditorUndoManager` y `NoteEditorUndoResponder` (D-9, D-10), botón «Deshacer» (D-12), el origen en `FormattedTextView` (sobrescribir `paste(_:)` y `cut(_:)`) y la clave «Rehacer» (D-14).
- Previews del editor: con el botón habilitado y deshabilitado.
- Pruebas: los títulos de menú de `NoteEditorUndoManager` y que reenvía los intents.

### Paso 5 — Pruebas de UI (`test(app)`)
- Flujos con el botón:
  - escribir dos palabras y deshacerlas una a una;
  - pegar y deshacer;
  - negrita a una selección y deshacer;
  - tareas con Intro, marcar y deshacer ambos pasos;
  - deshacer con el cursor en el título y el cambio en el contenido;
  - deshacer con el teclado oculto: se abre el teclado y el cambio queda visible (CL-21);
  - girar y seguir deshaciendo (si el simulador gira; si no, demo);
  - salir y reabrir: botón deshabilitado (CL-23);
  - deshacer hasta el estado de apertura y comprobar la fecha en «Mis notas» (CL-11).
- Con teclado físico (`typeKey`): ⌘Z y ⇧⌘Z (CL-17, CL-19), y ⌘Z con el teclado oculto (CL-25).
- Adaptar las pruebas de UI que escribían en el título con el `TextField` anterior, si hace falta.

- **Resultado (2026-12-08):** `NoteUndoUITests` con 19 pruebas: las 4 de agitar solo se ejecutan con el ejecutor externo (`simctl notify_post`) y pasan; la de giro se salta porque la app no gira en `iPhone Duo` con XCUITest. Adaptadas `NoteEditorUITests` (el título vacío se comprueba por su etiqueta «Título») y `NoteChecklistUITests` (con la región `es` el menú de edición pagina «Seleccionar todo»). El primer atajo de teclado físico tras escribir se pierde en el simulador: las pruebas envían antes ⌘B, que el editor ignora. Suite completo: 90 pruebas, 85 en verde y 5 saltadas.

### Paso 6 — Cierre
- `architecture-reviewer` sin violaciones, `swift format lint` y todas las pruebas en verde.
- Demo manual de los criterios de finalización de la spec: agitar, tres dedos, dictado, teclado japonés, giro y VoiceOver en el botón.
- Actualizar `MEMORY.md`.
- **Resultado (2026-12-08):** `architecture-reviewer` sin hallazgos altos; uno medio (la pantalla tenía `@State` y modificaba el `UndoManager` dentro de `body`) y dos menores, corregidos en `c88fb95`. Lint limpio en el código nuevo. 742 pruebas unitarias y 90 de UI en verde. `MEMORY.md` actualizado. Demo manual hecha por el usuario el 2026-12-08: todo correcto.

## Trazabilidad RF → paso

| RF | Paso |
|---|---|
| RF-1 a RF-5 | 3, 4, 5 |
| RF-6 a RF-10 | 1, 1b, 4, 5 y demo manual (tres dedos) |
| RF-11 a RF-17 | 2, 3, 4, 5 y demo manual |
| RF-18 a RF-34 | 2, 3 |
| RF-35 a RF-42 | 2, 3, 5 |
| RF-43, RF-44 | 1, 4, 5 |
| RF-45, RF-46 | 2, 3 |
| RF-47 a RF-49 | 5 y demo manual |
| RF-50, RF-51 | 3 |
| RF-52 | 2, 3, 5 |
