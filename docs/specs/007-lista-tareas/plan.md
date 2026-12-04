# Plan 007 — Lista de tareas en las notas

Implementa la [spec 007](spec.md) (aprobada el 2026-12-04). Sigue `CLAUDE.md` y `.claude/rules/`. Toca cuatro módulos (todos salvo `Common`): `Domain` (contenido por líneas y reglas de tareas), `Data` (formato en las tareas), `Presentation` (editor y tarjetas) y `NotesApp` (datos semilla de las pruebas de UI). **No hay cambio de esquema de SwiftData** (D-4).

## Punto de partida

Hoy el editor pinta el contenido bloque a bloque: cada `NoteBlock.text` es un `FormattedTextView` (un `UITextView`) y cada `NoteBlock.task` es una fila de SwiftUI de solo lectura. La spec pide cosas que no caben en ese modelo:
- una selección que abarque varias líneas, tareas y texto (RF-7, RF-9);
- Intro, borrar y pegar que crean, convierten o unen tareas (RF-14 a RF-21);
- formato en el texto de las tareas (RF-33 a RF-35).

Por eso **todo el contenido pasa a editarse en un único `UITextView`**, y cada línea es texto o tarea (D-1, D-5). Es el cambio grande de este plan. Obliga a rehacer parte del editor de la 006 (de "bloque con el cursor" a "contenido con el cursor") y sus pruebas.

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Modelo de edición en `Domain` | Nuevo `NoteContent` (`Hashable`, `Sendable`) con `text: NoteText` (todo el contenido; las líneas, separadas por `\n`) y `lineKinds: [NoteLineKind]`, uno por línea. `NoteLineKind` es `.text` o `.task(isDone: Bool)`. El `init` garantiza que haya tantos tipos como líneas | Con un solo `NoteText` los offsets UTF-16 del estado coinciden con los del `UITextView`, y `NoteFormatting` de la 006 sirve tal cual para selecciones de varias líneas. Los tipos aparte evitan meter caracteres de control en el texto |
| D-2 | Conversión con bloques | `NoteContent(blocks:)` y `NoteContent.blocks`. Cada `.text` se parte por `\n`; cada `.task` es una línea. De vuelta, las líneas de texto seguidas forman un solo `.text` y cada tarea es un `.task` | `Note` y la persistencia siguen usando `[NoteBlock]` (RF-39). Dos bloques de texto seguidos de una nota antigua se leen como uno: se ve igual |
| D-3 | Tareas con formato | `NoteTask.text` pasa de `String` a `NoteText` | RF-11, RF-35, RF-45. Lo usan `NoteSearch` (`plainText`), `SampleNotes`, la tarjeta y el codificador |
| D-4 | Persistencia | Sin `NotesSchemaV3`. `NoteBlocksCoder` escribe y lee el campo opcional `styles` también en las tareas (hoy solo en el texto) | El formato ya va en el JSON de `blocksData` (plan 006, D-4). Una tarea antigua sin `styles` se lee sin formato (RF-39) |
| D-5 | Reglas de tareas | `enum NoteChecklist` en `Domain` (sin casos y con funciones `static`, la excepción que ya prevé `CLAUDE.md`): `toggleTasks(in:of:)` (RF-5 a RF-12), `toggleDone(line:of:)` (RF-23, RF-24), `applyEdit(replacing:with:in:)` (D-6) y `line(at:of:)` | Reglas puras: se prueban en `DomainTests`, sin UI |
| D-6 | Escribir, borrar y pegar | `UIKit` hace la edición. El ViewModel la recibe como "rango sustituido + texto nuevo" y la aplica a `NoteContent` con `applyEdit`, con estas reglas: **(a)** las líneas que no toca no cambian; **(b)** la línea donde empieza la edición conserva su tipo, así que el texto que se une a una tarea pasa a la tarea (RF-18); **(c)** cada línea nueva es tarea pendiente si la edición empezó en una tarea (RF-14, RF-20) o texto si empezó en texto (RF-21). Hay dos excepciones. Intro en una tarea vacía (RF-16) solo cambia el tipo de la línea, sin tocar el texto. Intro al inicio de una tarea con texto inserta encima una tarea pendiente vacía y la tarea conserva su estado (decidido el 2026-12-04; sin esta excepción, una tarea completada bajaría como pendiente). Borrar al inicio de una tarea (RF-17) no llega como edición: el `UITextView` sobrescribe `deleteBackward()` y, con el cursor al inicio de una línea, envía `.deleteBackwardAtLineStart(line:)` en lugar de borrar; si la línea no es tarea, el ViewModel borra el salto como siempre (decidido en el Paso 1, 2026-12-04) | Una sola regla cubre Intro, pegar, borrar una selección de varias líneas y autocorrección. Con `deleteBackward()` RF-17 también funciona en la primera línea, donde `UIKit` no borra nada ni avisa. Lo que difiere del `UITextView` se reescribe desde el estado (como ya hace la 006) |
| D-7 | Rango editado | `FormattedTextView` deja de leer los atributos del `UITextView`. Envía el texto plano nuevo y el cursor, y el ViewModel deduce el rango sustituido comparando con el texto anterior: **primero el sufijo común**, limitado a lo que hay detrás del cursor, y después el prefijo (Paso 1: calculando antes el prefijo, Intro al final de una tarea seguida de otra línea caía en la línea siguiente). Lo insertado toma `typingStyles` (spec 006, RF-15, RF-24) | El tachado visual de las tareas completadas (RF-29) se confundiría con el tachado guardado si se leyeran los atributos (RF-31). La comparación funciona aunque el aviso `shouldChangeTextIn` no llegue (dictado, teclados con composición); se valida en el Paso 1 |
| D-8 | Casillas en el editor | Las líneas de tarea llevan sangría (`NSParagraphStyle.headIndent`). Cada casilla es un `UIButton` superpuesto al `UITextView`, colocado en la primera línea visual de su tarea con `textLayoutManager` y recolocado al cambiar el diseño (texto, ancho, Dynamic Type). Zona táctil de 44 × 44 pt. Tocarla envía `.taskCheckboxTapped(line:)` sin hacer `becomeFirstResponder` | El texto queda sin caracteres extra (D-1). Un botón no mueve el cursor ni abre el teclado (RF-25, RF-26), y VoiceOver lo trata como botón (RF-48 a RF-50). **Alternativa:** adjuntos (`NSTextAttachmentViewProvider`), que meten un carácter en el texto y obligan a traducir offsets. Paso 1: elegidos los botones superpuestos (2026-12-04) |
| D-9 | Aspecto de las tareas | Al dibujar, las líneas de tareas completadas llevan tachado y color secundario. Son atributos solo de la vista, que nunca se leen de vuelta (D-7). Casilla: SF Symbols `square` / `checkmark.square.fill`, como hoy, con medidas y colores del Figma `4:1656` | RF-28 a RF-31, RNF de aspecto. Medidas del Figma `4:1656` (leídas el 2026-12-04): casilla de 20 pt pegada al borde, texto a 32 pt y una tarea cada 36 pt; la zona táctil sigue siendo de 44 × 44 pt |
| D-10 | Estado del editor | `NoteEditorState.blocks` pasa a `content: NoteContent`. `NoteEditorField.content(index:)` pasa a `.content`. `selection` y `typingStyles` pasan a ser de todo el contenido. Derivados nuevos: `isChecklistButtonEnabled` (igual que `isFormatButtonEnabled`: cursor en el contenido). `withTrailingTextBlock` se mantiene como "última línea de texto" | RF-2 a RF-4, RF-33. Al guardar, `currentDraft()` usa `content.blocks` |
| D-11 | Intents | `.textBlockChanged(index:…)` y `.selectionChanged(index:…)` pasan a `.contentChanged(plainText:, selection:)` y `.selectionChanged(range:)`. Nuevos: `.checklistButtonTapped`, `.taskCheckboxTapped(line:)` y `.deleteBackwardAtLineStart(line:)` (D-6). Todos los cambios de contenido llaman a `contentChanged()` (guardado automático de siempre) | RF-5 a RF-9, RF-23, RF-24, RF-36, RF-37. RF-13: convertir no cambia el texto, así que la selección sigue siendo válida |
| D-12 | Contenido vacío | `NoteDraft.cleanedBlocks`: si ningún bloque tiene texto (tareas incluidas), queda `[]`. Si no, solo se quitan los bloques de texto en blanco del final. `isBlank` del ViewModel aplica la misma regla | RF-42, RF-43. Quitar solo los del final conserva las líneas vacías entre tareas (RF-38): con D-2 una línea vacía entre dos tareas es un `.text("")`, que hoy se borraría |
| D-13 | Botón "Lista de tareas" | Deja de ser `staticIcon`: es un `Button` con `.disabled(!state.isChecklistButtonEnabled)`, con la misma etiqueta e identificador | RF-2 a RF-4. Como "Aa" en la 006, no quita el foco al contenido (se comprueba en el Paso 1) |
| D-14 | VoiceOver en el editor | Un contenedor con `accessibilityElements = [textView] + casillas en orden`. Etiqueta de cada casilla: el texto plano de la tarea. Valor: "completada"/"pendiente". Rasgo `.button`. Al cambiar el estado se anuncia con `UIAccessibility.post(.announcement)`. El `spokenText` de la 006 incluye el formato de las tareas | RF-48 a RF-52. **Riesgo:** VoiceOver lee primero todo el texto y luego las casillas. Se escucha en el Paso 1 y en la demo |
| D-15 | Tarjeta | `NoteCardView` dibuja el texto de las tareas con `attributedString` (formato) y con `.strikethrough(task.isDone)`. La etiqueta de VoiceOver usa `plainText` | RF-44 a RF-46 |
| D-16 | Textos | Sin claves nuevas previstas ("completada", "pendiente" y "Lista de tareas" ya existen). Si el Paso 1 necesita alguna, se inserta sin reescribir el JSON | RNF de idioma |

## Riesgos

- **Colocar las casillas (D-8).** Hay que recolocarlas al hacer scroll, cambiar el ancho (giro, iPad), el tamaño de texto o el texto. Si `textLayoutManager` no da posiciones estables, se pasa a adjuntos.
- **Deducir la edición (D-7).** La autocorrección o el dictado podrían cambiar texto lejos del cursor. Si la comparación anclada al cursor falla, se combina con el rango de `shouldChangeTextIn` cuando llegue.
- **Deshacer del sistema.** Reescribir el `UITextView` desde el estado (excepciones de D-6, convertir, marcar) puede vaciar la pila de deshacer de `UIKit`. Está fuera de alcance; solo se exige RF-41, que se cumple porque el estado manda y el editor siempre lo refleja.
- **Contraste de las casillas (RNF).** El borde gris (`Palette.textSecondary`) podría no llegar a 3:1 sobre algún color de nota. Se comprueba con una prueba que calcula el contraste de los ocho colores en modo claro y oscuro. Si alguno falla, te lo cuento antes de cambiar colores.
- **Rehacer el editor de la 006.** Cambian el estado, los intents y `FormattedTextView`, así que hay que adaptar las pruebas del ViewModel y de UI de la 006 que usan `textBlockChanged(index:)` o `NoteEditorAccessibilityID.task(_:)`.

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- Hecho: `feat/007-task-list` desde `main` actualizado (incluye el PR #6). La spec y el plan se commitean al aprobar el plan (`docs: add spec 007 and plan`).

### Paso 1 — Prueba de concepto (sin commit)
- En una rama aparte: un `UITextView` con líneas de tarea con sangría, casillas superpuestas (D-8), y edición por comparación (D-7). Hay que confirmar en `iPhone Duo`:
  - las casillas siguen a su línea con texto largo, Dynamic Type grande, giro y scroll;
  - tocar una casilla no mueve el cursor ni abre el teclado;
  - el botón "Lista de tareas" no quita el foco;
  - la comparación da el rango correcto con autocorrección, dictado, pegar y el teclado japonés;
  - qué lee VoiceOver y en qué orden (D-14).
- Leer en Figma el nodo `4:1656` (medidas y colores de la casilla). Si el límite del MCP está agotado, te pido el PNG.
- Si algo falla, paro y te lo cuento antes de seguir.
- **Resultado (2026-12-04, rama local `poc/007-checklist`, sin fusionar):** con pruebas de UI en `iPhone Duo` se confirmó lo siguiente:
  - la casilla con el teclado oculto marca la tarea sin abrir el teclado;
  - la casilla con el teclado abierto no mueve el cursor;
  - el botón "Lista de tareas" no quita el foco;
  - Intro crea una tarea y en una tarea vacía sale de la lista;
  - borrar al inicio convierte la tarea en texto;
  - pegar tres líneas en una tarea crea dos tareas más;
  - las casillas siguen a su línea con texto largo y con tamaño de accesibilidad grande.

  Cambios al plan: el orden de la comparación (D-7) y `deleteBackward()` para RF-17 (D-6). **Quedan para la demo manual**, porque XCUITest no los cubre: el dictado, el teclado japonés, la autocorrección, el giro de pantalla (el simulador no giró), lo que lee VoiceOver y en qué orden, y las medidas del Figma `4:1656` (sin leer aún). Con tamaño grande la casilla queda unos puntos por encima de la línea de base: se ajusta en el Paso 5.

### Paso 2 — Domain (`feat(domain)`)
- `NoteTask.text: NoteText` (D-3), con `SampleNotes` y `NoteSearch` adaptados.
- `NoteContent`, `NoteLineKind` y la conversión con bloques (D-1, D-2).
- `NoteChecklist` (D-5, D-6) y la comparación de textos de D-7.
- `NoteDraft.cleanedBlocks` (D-12).
- Pruebas:
  - ida y vuelta bloques ↔ contenido, incluidas notas antiguas y "La compra";
  - convertir una línea, varias, una selección mixta (mantiene estados) y todas tareas (las pierden);
  - convertir conserva el texto y el formato;
  - Intro al inicio, en medio y al final de una tarea, y en una tarea vacía;
  - borrar al inicio de una tarea y de una línea tras una tarea;
  - pegar varias líneas en una tarea y en texto;
  - marcar y desmarcar sin cambiar el formato;
  - nota con solo tareas vacías (con y sin título) y tarea vacía entre medias;
  - buscar por una tarea con formato;
  - "Deshacer" de una nota eliminada conserva tareas, estados y formato.

### Paso 3 — Data (`feat(data)`)
- `NoteBlocksCoder` con `styles` en las tareas (D-4).
- Pruebas:
  - ida y vuelta de una tarea con formato;
  - JSON antiguo de tarea sin `styles` ⇒ sin formato;
  - tramo de tarea fuera de rango ⇒ `corruptedData`;
  - repositorio en memoria guarda y lee tareas con formato y estado.

### Paso 4 — Presentation: tarjeta (`feat(presentation)`)
- Tareas con formato y completadas tachadas (D-15).
- Previews: tarjeta con tareas formateadas y completadas, en varios colores, en claro y oscuro.
- Pruebas: la etiqueta de VoiceOver sigue siendo texto plano con el estado.

### Paso 5 — Presentation: editor (`feat(presentation)`)
- `FormattedTextView` sobre todo el contenido, con casillas y edición por comparación (D-7, D-8, D-9, D-14).
- Estado e intents (D-10, D-11) y botón "Lista de tareas" (D-13).
- Identificadores de accesibilidad: `checklistButton` (ya existe), `content`, `taskCheckbox(line)`.
- Previews del editor: con tareas pendientes, completadas y con formato; con el botón deshabilitado; nota con color.
- Pruebas del ViewModel:
  - botón habilitado según el foco (RF-2 a RF-4);
  - convertir con cursor y con selección, y la selección se mantiene (RF-5 a RF-13);
  - cada regla de edición de D-6 a través de `.contentChanged` (RF-14 a RF-21);
  - marcar y desmarcar sin mover la selección (RF-23 a RF-27, RF-31);
  - "Tachado" del menú en una tarea completada (RF-32);
  - "Aa" habilitado en una tarea y formato en tareas (RF-33, RF-34);
  - guardado automático y fecha (RF-36, RF-37);
  - reabrir con lo mismo (RF-38);
  - nota vacía (RF-42, RF-43);
  - las pruebas de la 006 adaptadas al nuevo estado.
- Prueba de contraste de las casillas sobre los ocho colores (Riesgos).
- **Hecho (2026-12-04):** la prueba de contraste encontró tres casos por debajo de 3:1 (borde pendiente en Rosa 2,76 y Lavanda 2,95; relleno completado en "Sin color" claro 1,40). Decidido con el usuario: con color, ambas casillas usan el texto de la tarjeta; en "Sin color", el relleno completado usa el texto principal en claro y el aguamarina en oscuro. También se corrigió `NoteFormatting.fullyApplied`, que no ignoraba los `\n` sin formato entre líneas (una selección de varias líneas toda en negrita no marcaba "Negrita").

### Paso 6 — NotesApp (`feat(app)`)
- Con `-UITesting`, `AppContainer` siembra además una nota con tareas pendientes, completadas y con formato.
- **Omitido (2026-12-04):** "La compra" ya tiene tareas pendientes y completadas, y las pruebas de UI crean las tareas con formato desde el editor. Una nota más cambiaría el contador "6 notas" que comprueban otras pruebas.

### Paso 7 — Pruebas de UI (`test(app)`)
- Flujos:
  - convertir una línea y una selección de varias en tareas y volver a texto;
  - escribir una lista con Intro y salir con Intro en una tarea vacía;
  - borrar al inicio de una tarea;
  - marcar y desmarcar, y comprobar el valor de accesibilidad "completada"/"pendiente";
  - cerrar y reabrir la nota con el mismo estado;
  - botón deshabilitado en el título y sin foco;
  - tocar una casilla con el teclado oculto no lo muestra;
  - nota nueva con solo una tarea vacía no aparece en "Mis notas";
  - buscar por el texto de una tarea;
  - eliminar y "Deshacer" conserva las tareas.
- Adaptar las pruebas de UI de las specs 002 y 006 que usan los identificadores antiguos.

### Paso 8 — Cierre
- `architecture-reviewer` sin violaciones, `swift format lint` y todas las pruebas en verde.
- Comprobar "La compra" con datos guardados por la versión de `main` (instalar `main`, abrir la app y actualizar encima).
- Demo manual de los criterios de finalización de la spec (claro y oscuro, notas con color, VoiceOver).
- Actualizar `MEMORY.md`.

## Trazabilidad RF → paso

| RF | Paso |
|---|---|
| RF-1 | 2 (D-1) |
| RF-2 a RF-4 | 5, 7 |
| RF-5 a RF-13 | 2, 5, 7 |
| RF-14 a RF-21 | 1 (D-7), 2, 5, 7 |
| RF-22 a RF-27 | 1 (D-8), 5, 7 |
| RF-28 a RF-31 | 2, 5 y demo manual |
| RF-32 a RF-35 | 5 |
| RF-36 a RF-38 | 5, 7 |
| RF-39 | 3, 8 |
| RF-40 | 2, 7 |
| RF-41 | 5 (el estado manda; Riesgos) y demo manual |
| RF-42, RF-43 | 2, 5, 7 |
| RF-44 a RF-46 | 4 y demo manual |
| RF-47 | 2, 7 |
| RF-48 a RF-52 | 1, 5 y demo manual |
