# Tareas 005 — Color de las notas y color predeterminado

Desglose del [plan 005](plan.md) (aprobado el 2026-11-30). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** el criterio que se comprueba antes de marcar la tarea. Si no se indica, basta con que el paquete compile.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-11-30) | Afecta |
|---|---|---|---|
| D-1, D-2 | Paleta y esquema | `NoteColor` gana `plain` y `sand`, ordenados como en RF-17. Los casos existentes no se renombran y no hay `NotesSchemaV3` | T-01, T-08 |
| D-3, D-4 | Color al guardar | `NoteDraft.color`. `SaveNoteUseCase` lo usa y lo cuenta como cambio. Desaparece `newNoteColor` | T-02, T-03 |
| D-5, D-6 | Predeterminado | `SettingsRepository.defaultNoteColor` / `setDefaultNoteColor`. Casos de uso `Get…` (con Cielo por defecto) y `Set…`. En `Data`, el valor se guarda primero en memoria (`Mutex`) y luego en `UserDefaults`, comprobando la escritura | T-04, T-05, T-08 |
| D-8, D-9 | Hoja de color | Un componente sin estado, `NoteColorSheet`. La selección provisional va en el `State` de cada pantalla (`colorSheet`) | T-12, T-15, T-20 |
| D-12 | Aviso de fallo | Alerta con "Aceptar", guardada en el estado | T-20, T-21 |
| D-13, D-14 | Filas atenuadas y versión | `.disabled(true)`. "Tema" sigue `colorScheme`. La versión la pasa `AppContainer` | T-21, T-26 |
| D-16, D-17 | Contraste y botón del editor | `onFill`/`onFillSecondary` según el color. El botón muestra el color y su nombre como valor accesible | T-11, T-16 |

---

## Paso 0 — Preparación

- [x] **T-00 · Rama y documentos** — *yo*
  `git switch main && git pull` y crear `feat/005-default-note-color`. Commit `docs: add spec 005, plan and tasks` con `spec.md`, `plan.md` y `tasks.md`, más `MEMORY.md` si tiene cambios.
  **Hecho cuando:** `git status` está limpio y las pruebas unitarias y de UI existentes siguen en verde.

## Paso 1 — Domain (`feat(domain)`)

- [x] **T-01 · Paleta** — *yo* · RF-17 · D-1
  `NoteColor`: casos `plain` y `sand`. Orden de los casos: `plain, aqua, pink, yellow, lavender, mint, peach, sand`. Revisar los usos de `allCases` y de `switch` sobre `NoteColor` (`Palette.fill` necesitará los casos nuevos en T-10).
- [x] **T-02 · Color en el borrador** — *yo* · depende de T-01 · RF-43, RF-50 · D-3
  `NoteDraft.color: NoteColor`, parámetro obligatorio del `init` (sin valor por defecto, para que ningún borrador salga con un color implícito). `NoteDraft(editing:)` copia `note.color`.
- [x] **T-03 · Guardar y eliminar con el color del borrador** — *yo* · depende de T-02 · RF-46, RF-47, RF-49, RF-52 · D-4
  `SaveNoteUseCase`: usa `draft.color` y lo compara con `lastSaved.color` al decidir si hay cambios. Se elimina `newNoteColor`. `DeleteNoteUseCase`: la copia de "Deshacer" de una nota nueva sin guardar usa `draft.color`.
- [x] **T-04 · Contrato del predeterminado** — *yo* · depende de T-01 · RF-53 a RF-58 · D-5
  `SettingsRepository`: `var defaultNoteColor: NoteColor? { get }` y `func setDefaultNoteColor(_ color: NoteColor) throws(AppError)`. Documentar en el protocolo que el valor sigue vigente en la sesión aunque falle la escritura. `GetDefaultNoteColorUseCase` (síncrono, `static let fallback = NoteColor.aqua`) y `SetDefaultNoteColorUseCase` (`throws(AppError)`), los dos `public`.
- [x] **T-05 · Fakes** [P] — *test-writer* · depende de T-04
  `FakeSettingsRepository` en `DomainTests/Support` y `PresentationTests/Support`: guarda el color en memoria y tiene una opción para que la escritura falle sin perder el valor (como `Data`).
- [x] **T-06 · Pruebas de Domain** — *test-writer* · depende de T-03 a T-05
  - Orden de `allCases`.
  - Nota nueva guardada con el color del borrador.
  - Cambiar solo el color guarda y actualiza la fecha; el mismo color no hace nada.
  - Una nota nueva vacía con color no se guarda.
  - La copia de "Deshacer" de una nota nueva sin guardar lleva su color.
  - `Get…`: con valor guardado ⇒ ese color; sin valor ⇒ `aqua`.
  - `Set…`: guarda y propaga `AppError`.
  - Ajustar las pruebas existentes que usaban `newNoteColor`.
- [x] **T-07 · Cierre del paso 1** — *test-runner* + *yo*
  **Hecho cuando:** `DomainTests` en verde y commit `feat(domain): add note colors and default color use cases`. `Data` y `Presentation` pueden no compilar hasta los pasos siguientes: se compila solo `Domain`. Si eso bloquea al `test-runner`, se adelantan los cambios mínimos de compilación de T-08 y T-10.

## Paso 2 — Data (`feat(data)`)

- [x] **T-08 · Predeterminado en `SettingsRepositoryImpl`** — *yo* · depende de T-04 · RF-54 a RF-58 · D-2, D-6
  `SettingsKey.defaultNoteColor`. La lectura devuelve el valor en memoria (`Mutex<NoteColor?>`, de `Synchronization`) o, si no hay, el `rawValue` guardado. Un valor desconocido se lee como `nil`. La escritura fija el valor en memoria, lo guarda, lo relee y, si no coincide, lanza `.storageUnavailable`. Sin cambios en `NoteEntity` ni en los mappers.
- [x] **T-09 · Pruebas de Data** — *test-writer* · depende de T-08
  Con un `UserDefaults(suiteName:)` único por prueba, borrado al terminar:
  - Sin valor ⇒ `nil`.
  - Escribir y leer.
  - Un `rawValue` desconocido ⇒ `nil`.
  - Otra instancia con el mismo suite lee el valor.
  - Mappers: `plain` y `sand` van y vuelven; una entidad `"aqua"` y otra `"yellow"` siguen leyéndose igual.
  **Hecho cuando:** `DataTests` en verde y commit `feat(data): persist default note color`.

## Paso 3 — Presentation: paleta, tarjeta y hoja (`feat(presentation)`)

- [x] **T-10 · Tonos nuevos** — *yo* · RF-18, RF-21 · D-15
  Leer del Figma (`get_design_context` sobre 40:1162 y 4:1748) los tonos exactos de "Sin color" (claro y oscuro) y "Arena". Añadir `NotePlain` (con variante oscura) y `NoteSand` a `Colors.xcassets` y los casos a `NoteColor.fill`. Si se agota el límite del MCP, pedirte el marco exportado como PNG.
- [x] **T-11 · Nombres y contraste** [P] — *yo* · depende de T-01 · RF-18, RF-21 · D-15, D-16
  `NoteColor+Text.swift` con `localizedName` (los 8 nombres en `Localizable.xcstrings`, solo las claves nuevas). `onFill`/`onFillSecondary` en `Palette.swift`. `NoteCardView` los usa en lugar de `Palette.onCard`.
- [x] **T-12 · `NoteColorSheet`** — *yo* · depende de T-10 y T-11 · RF-33 a RF-37, RF-60 a RF-62, RF-65 · D-8, D-18
  `Presentation/Notes/Color/`: `NoteColorSheetState` (`selected: NoteColor`) y la vista sin estado. Recibe título, descripción, título de la vista previa, `selected`, `onSelect`, `onApply` y `onClose`. Tiene la X ("Cerrar"), dos filas de cuatro opciones (`Button` con el nombre, marca y rasgo `.isSelected`), la vista previa ("Así se verá en tus notas · %@", con una línea y "…") y "Aplicar color". Altura ajustada al contenido y asa visible. Identificadores: `colorOption(<rawValue>)`, `applyColorButton`, `closeColorSheetButton`, `colorPreview`.
- [x] **T-13 · Previews** [P] — *yo* · depende de T-12
  La hoja en claro y oscuro con "Cielo" y con "Sin color" elegidos, con texto grande y con un título largo. Tarjetas `plain` y `sand` en ambos modos.
- [x] **T-14 · Pruebas y cierre del paso 3** — *test-writer* + *test-runner* + *yo*
  Los 8 nombres; `onFill` de `plain` frente a los demás colores.
  **Hecho cuando:** `PresentationTests` en verde, la app compila y commit `feat(presentation): add note color sheet and new palette`.

## Paso 4 — Presentation: editor (`feat(presentation)`)

- [x] **T-15 · Estado e intents del editor** — *yo* · depende de T-12 · RF-28 a RF-31, RF-38 a RF-41 · D-9
  `NoteEditorState.color` y `colorSheet: NoteColorSheetState?`. `initial(for:now:defaultColor:)`. `NoteEditorIntent`: `.colorButtonTapped`, `.colorOptionTapped(NoteColor)`, `.applyColorTapped` y `.colorSheetDismissed`.
- [x] **T-16 · `NoteEditorViewModel`** — *yo* · depende de T-03, T-04 y T-15 · RF-43 a RF-52, RF-59 · D-7, D-10
  Recibe `GetDefaultNoteColorUseCase` y, con `.newNote`, usa su color. Las intents de la hoja abren la hoja con el color actual, cambian solo `colorSheet.selected` y cierran sin cambios. Al aplicar otro color, cambia `state.color` y llama a `contentChanged()`; con el mismo, solo cierra. `currentDraft()` incluye el color.
- [x] **T-17 · Vista del editor** — *yo* · depende de T-16 · RF-25 a RF-27, RF-44 · D-17
  Botón de color con un círculo de `state.color.fill` (tachado si es `plain`), etiqueta "Color de la nota" y `accessibilityValue` con el nombre. La hoja con "Color de la nota", "Dale a cada idea su propio color." y la vista previa con el título o "Sin título". `NoteEditorRoute` recibe el caso de uso. Previews: hoja abierta y botón con `plain`.
- [x] **T-18 · Pruebas y cierre del paso 4** — *test-writer* + *test-runner* + *yo*
  Con `ManualClock`:
  - Nota nueva con el predeterminado del fake.
  - La hoja abre con el color actual.
  - Tocar opciones no cambia `state.color`.
  - Cerrar y volver a abrir marca el color vigente.
  - Aplicar otro color guarda tras 1 s y actualiza `headerDate`.
  - El mismo color no programa guardado.
  - Si falla el guardado, el color se conserva.
  - Volver tras aplicar guarda el color.
  - Nota nueva vacía con color: no se guarda.
  - Ajustar las pruebas existentes al nuevo `init`.
  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): change note color from editor`.

## Paso 5 — Presentation: Ajustes (`feat(presentation)`)

- [x] **T-19 · Navegación hacia Ajustes** — *yo* · RF-1, RF-3 · D-11
  `NotesDestination.settings`. `NoteListIntent.settingsTapped` ⇒ `.open(.settings)` en `NoteListViewModel`. El botón de ajustes de `NoteListScreen` envía el intent.
- [x] **T-20 · Estado, intents y ViewModel de Ajustes** — *yo* · depende de T-04 y T-12 · RF-2, RF-16, RF-22 a RF-24, RF-32 a RF-42, RF-58, RF-59 · D-9, D-12
  `Presentation/Settings/`:
  - `SettingsState`: `defaultColor`, `colorSheet`, `isSaveErrorPresented` y `appVersion`.
  - `SettingsIntent`: `.backTapped`, `.defaultColorRowTapped`, `.colorOptionTapped`, `.applyColorTapped`, `.colorSheetDismissed` y `.saveErrorDismissed`.
  - `SettingsEffect`: `.close`.
  - `SettingsViewModel`: al aplicar, si el color es el mismo, solo cierra. Si es otro, actualiza `defaultColor`, llama a `SetDefaultNoteColorUseCase` y, si falla, mantiene el color y activa la alerta.
- [x] **T-21 · `SettingsScreen` y `SettingsRoute`** — *yo* · depende de T-20 · RF-4 a RF-16, RF-22 a RF-24, RF-59, RF-63 a RF-65 · D-13, D-14, D-18
  - Pantalla según los marcos 40:1211 y 4:1794: botón ←, tarjeta de privacidad, tres secciones, filas atenuadas con `.disabled(true)`, "Tema" con `colorScheme`, "Papelera" sin valor y el pie con la versión.
  - Hoja "Color predeterminado" con la vista previa "Nota nueva".
  - Alerta de fallo.
  - `SettingsRoute` crea el ViewModel y consume `.close`.
  - Identificadores: `defaultColorRow`, `defaultColorValue`, `themeRow`, `notesViewRow`, `autosaveRow`, `exportRow`, `trashRow`, `helpRow`, `versionLabel`, `backButton`.
- [x] **T-22 · Textos de Ajustes** [P] — *yo* · RF-4 a RF-8, RF-22, RF-59
  Solo las claves nuevas del paso 5 del plan en `Localizable.xcstrings`, comprobando antes cuáles ya existen ("Sin título" probablemente ya exista, por la spec 002).
- [x] **T-23 · Previews de Ajustes** [P] — *yo* · depende de T-21
  En claro y oscuro: con "Sin color" como predeterminado, con la hoja abierta, con la alerta de fallo y con texto grande.
- [x] **T-24 · Pruebas y cierre del paso 5** — *test-writer* + *test-runner* + *yo*
  - Ajustes: carga el predeterminado, o Cielo sin valor; abrir la hoja marca el vigente; elegir sin aplicar no cambia nada; aplicar guarda y cierra; aplicar el mismo color cierra sin llamar al caso de uso; con un fallo, el color sigue y se activa la alerta; cerrar la alerta; `.backTapped` emite `.close`; re-suscripción a `effects()`.
  - Lista: `.settingsTapped` emite `.open(.settings)` y no toca la búsqueda.
  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): add settings screen with default note color`.

## Paso 6 — NotesApp (`feat(app)`)

- [x] **T-25 · `AppContainer`** — *yo* · depende de T-04 y T-08 · RF-8, RF-50 · D-14
  `getDefaultNoteColor`, `setDefaultNoteColor` (con el mismo `settingsRepository`) y `appVersion` (`CFBundleShortVersionString`, sin `!`).
- [x] **T-26 · Navegación raíz** — *yo* · depende de T-21 y T-25 · RF-1, RF-2
  En `NotesAppApp`, `navigationDestination` envía `.settings` a `SettingsRoute` y el resto a `NoteEditorRoute`, que ahora recibe `getDefaultNoteColor`.
  **Hecho cuando:** la app compila, se abre Ajustes en el simulador y commit `feat(app): wire settings and default note color`.

## Paso 7 — Pruebas de UI (`test(app)`)

- [x] **T-27 · `NoteColorUITests`** — *test-writer* · depende de T-26
  Los siete flujos del paso 7 del plan:
  - Ajustes, filas atenuadas y volver.
  - La búsqueda se conserva al ir y volver de Ajustes.
  - Aplicar "Lavanda" ⇒ fila y nota nueva.
  - Cerrar con la X y deslizando hacia abajo.
  - "Sin color" como predeterminado.
  - Aplicar "Arena" a "Ideas sueltas" ⇒ cambia el botón y la nota sube.
  - Nota nueva solo con color ⇒ no se crea.
- [x] **T-28 · Cierre del paso 7** — *test-runner* + *yo*
  **Hecho cuando:** `NotesAppUITests` en verde (las pruebas nuevas y las existentes) y commit `test(app): cover note color flows`.

## Paso 7b — Fondo del editor (cambio del 2026-11-30)

- [x] **T-32 · Fondo con el color de la nota** — *yo* · RF-27, RF-66 a RF-69 · D-19
  `NoteEditorColors` y su uso en `NoteEditorScreen` (fondo, etiqueta y categoría elegida, casilla completada, barra inferior, esquema claro forzado con color).
- [x] **T-33 · Pruebas de `NoteEditorColors`** — *test-writer* · depende de T-32
  `plain` ⇒ colores de siempre y sin esquema forzado; cada color ⇒ su `fill` de fondo y esquema claro. Después, `PresentationTests` y `NotesAppUITests` completos en verde.

## Paso 8 — Cierre

- [x] **T-29 · Revisión de arquitectura** — *architecture-reviewer*
  **Hecho cuando:** responde "Sin violaciones de arquitectura" o se corrigen sus hallazgos.
- [x] **T-30 · Demo manual** — *tú*
  En iPhone, en claro y oscuro, los flujos de los criterios de finalización de la spec:
  - Cerrar la hoja tocando fuera.
  - Cerrar la app por completo y volver a abrirla con el color conservado.
  - VoiceOver: nombres de los colores, "seleccionado", "Cerrar" y filas atenuadas.
  - Texto grande.
  - Comparar con el Figma.
  El iPad queda pendiente mientras no haya simulador.
- [x] **T-31 · Memoria y PR** — *yo*
  Actualizar `MEMORY.md` y abrir el PR hacia `main` con `/create-pr`.

## Cobertura de RF

| RF | Implementación | Prueba |
|---|---|---|
| RF-1 a RF-3 | T-19, T-26 | T-24, T-27 |
| RF-4 a RF-15 | T-21, T-22, T-25 | T-23, T-27, T-30 |
| RF-16 | T-20, T-21 | T-24, T-27 |
| RF-17, RF-18 | T-01, T-11, T-12 | T-06, T-14 |
| RF-19, RF-20 | T-01, T-08 (sin cambio de esquema) | T-09, T-30 |
| RF-21 | T-10, T-11 | T-13, T-14 |
| RF-22 a RF-24 | T-20, T-21 | T-24, T-27 |
| RF-25 a RF-27 | T-17 | T-17 (previews), T-27 |
| RF-28 a RF-31 | T-15, T-17 | T-18 |
| RF-32 a RF-41 | T-12, T-16, T-20 | T-18, T-24, T-27, T-30 |
| RF-42 | T-03 | T-06, T-27 |
| RF-43 a RF-49 | T-03, T-16, T-17 | T-06, T-18, T-27 |
| RF-50, RF-51 | T-16, T-25 | T-18, T-27 |
| RF-52 | T-03 | T-06, T-18, T-27 |
| RF-53 a RF-57 | T-04, T-08 | T-06, T-09, T-30 |
| RF-58, RF-59 | T-04, T-08, T-20, T-21 | T-06, T-24, T-23 |
| RF-60 a RF-65 | T-12, T-17, T-21 | T-13, T-23, T-30 |
