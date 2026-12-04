# Tareas 006 — Formato de texto en las notas

Desglose del [plan 006](plan.md) (aprobado el 2026-12-01). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** el criterio que se comprueba antes de marcar la tarea. Si no se indica, basta con que el paquete compile.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-12-01) | Afecta |
|---|---|---|---|
| D-1, D-2 | Modelo | `NoteBlock.text(NoteText)`, con runs normalizados de texto y `NoteTextStyles` (`bold`, `underline`, `strikethrough`) | T-02, T-03 |
| D-3 | Reglas | `enum NoteFormatting` en `Domain`, rangos en offsets UTF-16 | T-04 |
| D-4 | Persistencia | Sin esquema nuevo: campo opcional `styles` en el JSON de bloques | T-08 |
| D-6, D-7 | Campo de contenido | `UITextView` con `allowsEditingTextAttributes = false`, envuelto en `FormattedTextView`; el estado es la fuente de verdad | T-01, T-14 |
| D-10 | Menú | Popover anclado a "Aa", con iconos, ✓ y rasgo `.isSelected` | T-01, T-16 |
| D-12 | VoiceOver | Se decide en T-01 entre `accessibilityAttributedValue` y un valor propio con las palabras del formato | T-01, T-14 |

---

## Paso 0 — Preparación

- [x] **T-00 · Rama y documentos** — *yo*
  `feat/006-text-format` desde `main` actualizado (incluye el PR #5). Commit `docs: add spec 006, plan and tasks` con `spec.md`, `plan.md`, `tasks.md` y `MEMORY.md`.
  **Hecho cuando:** `git status` está limpio (salvo `.claude/worktrees/`).

## Paso 1 — Prueba de concepto (sin commit)

- [x] **T-01 · Validar `UITextView` y el popover** — *yo* + *tú* · D-6, D-10, D-12
  En una rama desechable, `FormattedTextView` mínimo para el contenido y el popover de "Aa".
  **Hecho cuando:** en `iPhone Duo` se confirma que (1) el menú de la selección no ofrece formato, (2) ⌘B/⌘I/⌘U no hacen nada, (3) abrir y usar el popover no quita el foco ni la selección, (4) pegar llega sin formato y con los `typingAttributes`, y (5) se anota qué anuncia VoiceOver de un tramo en negrita y se elige la opción de D-12. Si algo falla, se para y se revisa el plan contigo.

  **Resultado (2026-12-01):** puntos 1 a 4 confirmados con XCUITest en el simulador. El 5 se escucha en un iPhone físico en T-25 (D-12). Se añade RF-38 y D-15. Notas para T-14 y T-21: pegar desde el menú (⌘V con `typeKey` no es fiable); `accessibilityLabel` "Contenido" en el `UITextView`; identificadores solo en los botones del popover; las pruebas de UI que miran el `placeholderValue` del contenido necesitarán revisión.

## Paso 2 — Domain (`feat(domain)`)

- [x] **T-02 · Texto con formato** — *yo* · D-1, D-2
  `NoteTextStyles` (`OptionSet`), `NoteTextRun` y `NoteText` (`runs`, `plainText`, `init(_ plain:)`, `init(runs:)` que normaliza). Todos `public`, `Hashable`, `Sendable`.
- [x] **T-03 · Bloques con `NoteText`** — *yo* · depende de T-02 · RF-29, RF-32, RF-33 · D-5
  `NoteBlock.text(NoteText)`. Adaptar `NoteDraft+Cleaned` (blanco según `plainText`), `NoteSearch` (`plainText`), `SampleNotes` (sin formato) y los usos en `Presentation` lo justo para compilar (`plainText` en el editor y la tarjeta hasta T-11 y T-14).
- [x] **T-04 · Reglas de formato** — *yo* · depende de T-02 · RF-7, RF-9 a RF-11, RF-16, RF-17 · D-3
  `NoteFormatting.toggle(_:in:of:)`, `fullyApplied(in:of:)` y `typingStyles(at:of:)`. Rangos fuera del texto se recortan al texto, sin fallar.
- [x] **T-05 · Fakes y helpers** [P] — *test-writer* · depende de T-03
  Ajustar los fakes y builders de `DomainTests/Support` y `PresentationTests/Support` al nuevo `NoteBlock.text`.
- [x] **T-06 · Pruebas de Domain** — *test-writer* · depende de T-03 a T-05
  Normalización e igualdad; `toggle` (sin formato, mezcla, completo, saltos de línea, tres estilos combinados); `fullyApplied`; `typingStyles` (inicio, medio, tras formato); búsqueda de "reunión" partida en dos formatos; nota con solo formato vacía; `SaveNoteUseCase`: solo formato ⇒ guarda y cambia fecha, mismo formato ⇒ `skipped`; `DeleteNoteUseCase`: la copia de "Deshacer" conserva el formato.
  **Hecho cuando:** `DomainTests` en verde.
- [x] **T-07 · Commit** — *yo* · `feat(domain): add formatted note text and formatting rules`
  **Hecho cuando:** `test-runner` con `DomainTests` y `PresentationTests` en verde (los cambios de T-03 tocan `Presentation`).

## Paso 3 — Data (`feat(data)`)

- [x] **T-08 · Codificación del formato** — *yo* · depende de T-02 · RF-28, RF-29 · D-4
  `NoteBlocksCoder`: `text` con el texto plano y `styles` opcional (`start`, `length`, `styles`) solo para tramos con formato. Sin `styles` ⇒ sin formato. Tramo fuera de rango o estilo desconocido ⇒ `AppError.corruptedData`.
- [x] **T-09 · Pruebas de Data** — *test-writer* · depende de T-08
  Ida y vuelta con formato; JSON antiguo sin `styles`; tramo fuera de rango; estilo desconocido; repositorio en memoria guarda y lee una nota con formato.
  **Hecho cuando:** `DataTests` en verde.
- [x] **T-10 · Commit** — *yo* · `feat(data): persist note text formatting`

## Paso 4 — Presentation: tarjeta (`feat(presentation)`)

- [x] **T-11 · Formato visible y tarjeta** — *yo* · depende de T-03 · RF-31, RF-35 · D-11
  Conversión `NoteText` → `AttributedString` (negrita con el estilo de Dynamic Type, subrayado y tachado con el color del texto). `NoteCardView` la usa; `NoteCardAccessibility` usa `plainText`. Previews con formato en varios colores, claro y oscuro.
- [x] **T-12 · Pruebas de la tarjeta** — *test-writer* · depende de T-11
  La conversión da los atributos esperados por tramo; la etiqueta de VoiceOver no menciona el formato.
  **Hecho cuando:** `PresentationTests` en verde.
- [x] **T-13 · Commit** — *yo* · `feat(presentation): show text formatting on note cards`

## Paso 5 — Presentation: editor y menú (`feat(presentation)`)

- [x] **T-14 · `FormattedTextView`** — *yo* · depende de T-01, T-11 · RF-15, RF-18 a RF-24, RF-34 · D-6, D-7, D-12
  `UIViewRepresentable` sobre `UITextView` (`allowsEditingTextAttributes = false`, sin scroll propio, altura según contenido). Envía texto, selección y foco; aplica `typingStyles` como `typingAttributes`; solo reescribe si el estado difiere. Sustituye al `TextField` de los bloques de texto; el título sigue siendo `TextField`.
- [x] **T-15 · Estado e intents** — *yo* · depende de T-04, T-14 · RF-1 a RF-17, RF-25 a RF-28 · D-8, D-9
  `focusedField`, `selection`, `typingStyles`, `isFormatMenuPresented`, `isFormatButtonEnabled`, `formatMenuActiveStyles`. Intents `.formatButtonTapped`, `.formatOptionTapped`, `.formatMenuDismissed`, `.selectionChanged`, `.fieldFocused`, `.fieldUnfocused`; `.textBlockChanged` recibe `NoteText`.
- [x] **T-16 · Botón "Aa" y popover** — *yo* · depende de T-15 · RF-1 a RF-8, RF-36, RF-37 · D-10, D-13, D-14
  Botón habilitado según el estado. Popover con "Negrita", "Subrayado" y "Tachado", iconos, ✓ y `.isSelected`. Identificadores `formatMenu` y `formatOption(style)`. Textos nuevos en `Localizable.xcstrings`, solo las claves nuevas. Previews: contenido con formato, menú abierto con y sin selección, "Aa" deshabilitado.
- [x] **T-17 · Pruebas del editor** — *test-writer* · depende de T-15, T-16
  Las del Paso 5 del plan (RF-1 a RF-17, RF-19, RF-25 a RF-28), con `ManualClock` para el guardado automático.
  **Hecho cuando:** `PresentationTests` en verde.
- [x] **T-18 · Commit** — *yo* · `feat(presentation): format note content from the editor`

## Paso 6 — NotesApp (`feat(app)`)

- [x] ~~**T-19 · Semilla de UI**~~ (descartada el 2026-12-01: las pruebas de UI crean el formato desde la interfaz; sembrar obligaría a cambiar `SeedSampleNotesUseCase` y el número de notas de las pruebas existentes) — *yo* · depende de T-03
  Con `-UITesting`, `AppContainer` añade una nota con negrita, subrayado y tachado.
- [x] ~~**T-20 · Commit**~~ (sin T-19 no hay commit) — *yo* · `feat(app): seed a formatted note for UI tests`
  **Hecho cuando:** la app compila y las pruebas de UI existentes siguen en verde.

## Paso 7 — Pruebas de UI (`test(app)`)

- [x] **T-21 · Flujos de formato** — *test-writer* · depende de T-16, T-19
  Los flujos del Paso 7 del plan, con `-parallel-testing-enabled NO` si se cuelgan (`MEMORY.md`).
  **Hecho cuando:** `NotesAppUITests` en verde.
- [x] **T-22 · Commit** — *yo* · `test(app): cover text formatting flows`

## Paso 8 — Cierre

- [ ] **T-23 · Revisión** — *architecture-reviewer* · sin violaciones; `swift format lint --recursive Packages NotesApp` limpio.
- [ ] **T-24 · Todo en verde** — *test-runner* · pruebas unitarias y de UI completas.
- [ ] **T-25 · Demo manual** — *tú* · los criterios de finalización de la spec, en claro y oscuro, con VoiceOver y ⌘B desde el teclado del Mac.
- [ ] **T-26 · Estado del proyecto** — *yo* · actualizar `MEMORY.md` y commit `docs: update project state after spec 006`.
