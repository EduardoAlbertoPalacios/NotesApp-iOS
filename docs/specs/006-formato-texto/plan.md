# Plan 006 — Formato de texto en las notas

Implementa la [spec 006](spec.md) (aprobada el 2026-12-01). Sigue `CLAUDE.md` y `.claude/rules/`. Toca cuatro módulos (todos salvo `Common`): `Domain` (texto con formato y sus reglas), `Data` (codificación del formato), `Presentation` (editor, menú, tarjetas) y `NotesApp` (datos semilla de las pruebas de UI). **No hay cambio de esquema de SwiftData** (ver D-4).

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Modelo en `Domain` | `NoteBlock.text(String)` pasa a `NoteBlock.text(NoteText)`. `NoteText` es un `struct` (`Hashable`, `Sendable`) con `runs: [NoteTextRun]`; cada run tiene `text: String` y `styles: NoteTextStyles` (`OptionSet`: `bold`, `underline`, `strikethrough`). `NoteText` expone `plainText` y un `init(_ plain: String)` sin formato | `Domain` solo usa Foundation y no conoce `AttributedString` de SwiftUI/UIKit. Un modelo propio es fácil de comparar, codificar y probar. Los tres estilos son un conjunto cerrado (Fuera de alcance: cursiva, colores…) |
| D-2 | Forma canónica | `NoteText` siempre está normalizado: sin runs vacíos y sin dos runs seguidos con los mismos estilos (se fusionan). Lo garantiza su `init` | Dos textos que se ven igual son iguales (`==`). `SaveNoteUseCase` decide "hay cambios" comparando bloques (RF-25, RF-26), así que activar un formato sin escribir no cambia nada (RF-27) |
| D-3 | Reglas de formato | `enum NoteFormatting` en `Domain` (sin casos, funciones `static`, la excepción ya prevista en `CLAUDE.md`): `toggle(_:in:of:)` aplica o quita un estilo a un rango según si lo tiene en todos sus caracteres (RF-9 a RF-11); `fullyApplied(in:of:)` da los estilos activos de una selección (RF-7); `typingStyles(at:of:)` da los del carácter anterior al cursor, o ninguno al inicio (RF-16, RF-17). Rangos en offsets UTF-16 | Son reglas de negocio puras: se prueban en `DomainTests` sin UI. UTF-16 porque es la unidad de las selecciones del texto en iOS (`NSRange`), y así no hay conversiones en el ViewModel |
| D-4 | Persistencia | Sin `NotesSchemaV3`. `NoteBlocksCoder` sigue guardando `text` con el texto plano y añade un campo opcional `styles: [{start, length, styles}]` solo con los tramos con formato. Si falta, el texto no tiene formato. Un tramo fuera de rango o con un estilo desconocido ⇒ `AppError.corruptedData` | El `@Model` no cambia: el formato va dentro de `blocksData` (JSON), igual que las tareas. Las notas antiguas y las de ejemplo se leen igual, sin formato (RF-29, RNF de datos) |
| D-5 | Búsqueda, vacío y "Deshacer" | `NoteSearch`, `NoteDraft.cleanedBlocks` y la etiqueta de VoiceOver de la tarjeta usan `plainText`. `DeleteNoteUseCase` ya copia los bloques del borrador, así que la copia de "Deshacer" lleva el formato | RF-30, RF-32, RF-33, RF-35. La búsqueda sobre el texto plano encuentra "reunión" aunque mezcle formatos |
| D-6 | Campo de contenido | Cada bloque de texto del editor pasa de `TextField` a `FormattedTextView`, un `UIViewRepresentable` sobre `UITextView` en `Presentation/Notes/Editor/`, con `allowsEditingTextAttributes = false` | Con eso iOS **no ofrece** Negrita/Cursiva/Subrayado en el menú de la selección (RF-21), **ignora** ⌘B/⌘I/⌘U (RF-22) y **pega sin formato** aplicando los `typingAttributes` (RF-23, RF-24), sin código propio. El `TextEditor` de SwiftUI con `AttributedString` no permite quitar esas opciones del sistema (ver Riesgos) |
| D-7 | Flujo de datos del campo | La vista solo traduce: `textViewDidChange` ⇒ `.textBlockChanged(index:, text: NoteText)`; `textViewDidChangeSelection` ⇒ `.selectionChanged(index:, range:)`; foco ⇒ `.fieldFocused(NoteEditorField)` / `.fieldUnfocused(NoteEditorField)` (dos intents: UIKit y SwiftUI no garantizan el orden de los avisos al pasar de un campo a otro). Desde el estado recibe el texto, la selección y `typingStyles`, que aplica como `typingAttributes`. Solo reescribe el `UITextView` cuando el estado difiere de lo que ya muestra | `NoteEditorState` sigue siendo la única fuente de verdad. No reescribir en cada pulsación evita perder el cursor y romper el texto en composición (dictado, teclados japonés/chino) |
| D-8 | Estado del editor | `NoteEditorState` gana `focusedField: NoteEditorField?` (`.title`, `.content(index)`), `selection: Range<Int>?` del bloque enfocado, `typingStyles: NoteTextStyles` e `isFormatMenuPresented`. Derivados: `isFormatButtonEnabled` (solo con foco en el contenido) y `formatMenuActiveStyles` (de la selección o de `typingStyles`) | RF-1 a RF-3, RF-7, RF-8 se prueban en el ViewModel |
| D-9 | Intents nuevos | `.formatButtonTapped`, `.formatOptionTapped(NoteTextStyle)`, `.formatMenuDismissed`, `.selectionChanged`, `.fieldFocused`, `.fieldUnfocused`. Con selección: `NoteFormatting.toggle`, misma selección, `contentChanged()` (guardado automático de siempre). Sin selección: solo cambia `typingStyles`, sin `contentChanged()` | RF-5, RF-6, RF-9 a RF-15, RF-25 a RF-27. `typingStyles` se recalcula con `NoteFormatting.typingStyles` al cambiar la selección (RF-16, RF-17), pero no al escribir: lo escrito hereda `typingStyles` (RF-15) |
| D-10 | Menú de formato | Popover anclado al botón "Aa" (`.popover(…, arrowEdge: .bottom)` con `presentationCompactAdaptation(.popover)`, para que salga por encima y no tape la línea que se edita; T-01), con tres filas "Negrita", "Subrayado" y "Tachado", cada una con su icono SF Symbol (`bold`, `underline`, `strikethrough`) y una marca ✓ si está activa. Cada fila es un `Button` con el rasgo `.isSelected` si está activa | RF-4 a RF-8, RF-36, RF-37. Un popover, a diferencia de `Menu`, no quita el foco al campo de contenido, así que la selección se mantiene (lo valida el Paso 1). Iconos + ✓: el estado no depende solo del color (RNF) |
| D-11 | Atributos visibles | Una función de `Presentation` traduce `NoteText` a `AttributedString` con negrita (`inlinePresentationIntent = .stronglyEmphasized` en la tarjeta, que respeta el estilo y el tamaño de Dynamic Type de la vista; en el `UITextView`, la fuente en negrita del estilo de texto), `.underlineStyle` y `.strikethroughStyle`, ambos con el color del texto. La usan el editor y `NoteCardView` | RF-31 y los RNF de apariencia: el subrayado y el tachado usan el color del texto, que ya se lee sobre los ocho colores de nota (spec 005, D-16, D-19). La fuente escala con Dynamic Type |
| D-12 | VoiceOver en el editor | `accessibilityValue` propio que antepone "negrita", "subrayado" o "tachado" a cada tramo con formato (decidido el 2026-12-01 tras T-01) | RF-34. T-01 comprobó que `UITextView` solo expone atributos de UIKit, sin nada de accesibilidad. Riesgo: el valor ya no coincide letra a letra con el texto; se escucha en un iPhone físico en T-25 y, si el cursor de VoiceOver falla, las palabras se anuncian solo fuera de edición |
| D-13 | Botón "Aa" | Deja de ser `staticIcon`: es un `Button` con `.disabled(!state.isFormatButtonEnabled)` y la misma etiqueta "Formato de texto" | RF-1 a RF-3. `.disabled` hace que VoiceOver diga "atenuado" |
| D-15 | Escribir sobre una selección | Con selección, `typingStyles` son los del primer carácter seleccionado (`NoteFormatting.typingStyles(replacing:of:)`). `FormattedTextView` vuelve a fijar los `typingAttributes` del estado en `textViewDidChangeSelection`, porque UIKit los recalcula a su manera al mover la selección (T-01) | RF-38 |
| D-14 | Textos | Claves nuevas en `Localizable.xcstrings` ("Negrita", "Subrayado", "Tachado" y las palabras de D-12), insertadas sin reescribir el JSON | RNF de idioma. Ver "Errores a evitar" de `MEMORY.md` |

## Riesgos

- **`UITextView` dentro del `ScrollView` del editor.** Debe crecer con su contenido sin scroll propio (`isScrollEnabled = false` + `sizeThatFits`). Hoy el foco del contenido se gestiona con `@FocusState` y `.onScrollPhaseChange` (`MEMORY.md`): con UIKit hay que replicarlo con `becomeFirstResponder`/`resignFirstResponder` desde `focusedField`.
- **Pruebas de UI.** XCUITest no lee atributos de texto: las pruebas comprueban el formato con el estado del menú (✓ de cada opción) y con el valor de accesibilidad de D-12, no con la apariencia.
- **Alternativa descartada:** `TextEditor` + `AttributedString` (iOS 26+). Es SwiftUI puro, pero el sistema añade sus propias opciones de formato y atajos, que la spec deja fuera (RF-21, RF-22).

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- Hecho: `feat/006-text-format` desde `main` actualizado (incluye el PR #5). La spec y el plan se commitean al aprobar las tareas (`docs: add spec 006 and plan`).

### Paso 1 — Prueba de concepto (sin commit)
- En una rama aparte, `FormattedTextView` mínimo en el editor y el popover de "Aa", para confirmar en `iPhone Duo`:
  - el menú de la selección no ofrece formato y ⌘B no hace nada;
  - abrir y usar el popover no quita el foco ni la selección;
  - pegar llega sin formato y con los `typingAttributes`;
  - qué anuncia VoiceOver de un tramo en negrita (decide D-12).
- Si algo falla, paro y te lo cuento antes de seguir.

### Paso 2 — Domain (`feat(domain)`)
- `NoteText`, `NoteTextRun`, `NoteTextStyles` (D-1, D-2) y `NoteBlock.text(NoteText)`.
- `NoteFormatting` (D-3).
- `NoteSearch`, `NoteDraft+Cleaned`, `SampleNotes` y `SaveNoteUseCase` adaptados al nuevo `NoteText` (D-5).
- Pruebas: normalización e igualdad; `toggle` con selección sin formato, parcial (CL mezcla), completa, con saltos de línea y con tres estilos; `fullyApplied`; `typingStyles` al inicio, en medio y tras un tramo con formato; búsqueda de "reunión" partida en dos formatos; nota con solo formato y sin texto se considera vacía; cambiar solo el formato guarda y cambia la fecha; mismo formato no cambia nada; "Deshacer" de una nota con formato lo conserva.

### Paso 3 — Data (`feat(data)`)
- `NoteBlocksCoder` con el campo opcional `styles` (D-4).
- Pruebas: ida y vuelta con formato; JSON antiguo sin `styles` ⇒ sin formato; tramo fuera de rango o estilo desconocido ⇒ `corruptedData`; repositorio con `ModelContainer` en memoria guarda y lee una nota con formato.

### Paso 4 — Presentation: tarjeta (`feat(presentation)`)
- `NoteText` → `AttributedString` (D-11). `NoteCardView` muestra el formato (RF-31). La etiqueta de VoiceOver sigue siendo texto plano (RF-35).
- Previews de la tarjeta con formato en varios colores, claro y oscuro.
- Pruebas: la conversión da los atributos esperados; la etiqueta de accesibilidad no menciona el formato.

### Paso 5 — Presentation: editor y menú (`feat(presentation)`)
- `FormattedTextView` (D-6, D-7, D-12), estado e intents (D-8, D-9), popover (D-10), botón "Aa" (D-13), textos (D-14).
- Identificadores de accesibilidad: `formatButton` (ya existe), `formatMenu`, `formatOption(style)`.
- Previews del editor: con contenido formateado, con el menú abierto con selección y sin ella, con "Aa" deshabilitado.
- Pruebas del ViewModel: habilitado según foco (RF-1 a RF-3); abrir/cerrar el menú (RF-4 a RF-6); estilos activos con selección y sin ella (RF-7, RF-8); aplicar/quitar con selección y conservar selección (RF-9 a RF-12); activar/desactivar sin selección (RF-13, RF-14); lo escrito hereda `typingStyles` (RF-15); mover el cursor recalcula (RF-16, RF-17); el título nunca tiene formato (RF-19); guardado automático tras aplicar y nada tras solo activar (RF-25 a RF-27); reabrir con formato (RF-28).

### Paso 6 — NotesApp (`feat(app)`)
- Con `-UITesting`, `AppContainer` siembra además una nota con negrita, subrayado y tachado para las pruebas de UI.

### Paso 7 — Pruebas de UI (`test(app)`)
- Flujos: seleccionar y aplicar cada formato, comprobar ✓ en el menú; activar Negrita, escribir, reabrir el menú y ver ✓; cerrar y reabrir la nota y ver el formato (por el menú y el valor de accesibilidad); "Aa" deshabilitado al abrir una nota y con el cursor en el título; tocar fuera cierra el menú sin cambios; el menú de la selección no muestra "Negrita"; buscar una palabra con formato la encuentra; eliminar y "Deshacer" conserva el formato.

### Paso 8 — Cierre
- `architecture-reviewer` sin violaciones, `swift format lint`, todas las pruebas en verde.
- Demo manual de los criterios de finalización de la spec (claro y oscuro, VoiceOver, ⌘B con teclado del Mac en el simulador).
- Actualizar `MEMORY.md`.

## Trazabilidad RF → paso

| RF | Paso |
|---|---|
| RF-1 a RF-3, RF-13 a RF-17 | 2 (`NoteFormatting`), 5, 7 |
| RF-4 a RF-12 | 2, 5, 7 |
| RF-18 a RF-20 | 5 (solo los bloques de texto usan `FormattedTextView`) |
| RF-21 a RF-24 | 1, 5 (D-6), 7 y demo manual |
| RF-25 a RF-28 | 2, 5, 7 |
| RF-29 | 3 |
| RF-30 | 2, 7 |
| RF-31 | 4 y demo manual |
| RF-32, RF-33 | 2, 7 |
| RF-34 | 1, 5 y demo manual |
| RF-35 | 4 |
| RF-36, RF-37 | 5, 7 |
