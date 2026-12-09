# Tareas 009 — Filtrar notas por categoría

Desglose del [plan 009](plan.md) (aprobado el 2026-12-09). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** criterio que se comprueba antes de marcarla. Si no se indica, basta con que el paquete compile.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-12-09) | Afecta |
|---|---|---|---|
| D-1 | Cómo se representa el filtro | `selectedCategory: NoteCategory?` en `NoteListState`; `nil` = "Todas" | T-06, T-07 |
| D-2 | Dónde se filtra | En el ViewModel, en memoria, guardado en `categoryNotes`; la búsqueda actúa sobre `categoryNotes` | T-07 |
| D-7 | Nota nueva con categoría | `.newNote(category: NoteCategory?)` en `NotesDestination` y en `NoteEditorTarget` | T-01 a T-03 |
| D-9 | Anuncio de VoiceOver | Inmediato al cambiar de filtro; cancela el anuncio pendiente de la búsqueda | T-07, T-10 |
| D-10 | Volver arriba | `ScrollPosition` propio de `NoteListScreen` y `.onChange(of: state.selectedCategory)` | T-09 |
| D-12 | Zona táctil de 44 pt | `.padding(.vertical, 4)` fuera de la cápsula: la fila de filtros crece 8 pt (aceptado por el usuario) | T-09 |

---

## Paso 0 — Preparación

- [ ] **T-00 · Documentos** — *yo*
  La rama `feat/009-category-filter` ya existe, creada desde `main`. Commit `docs: add spec 009, plan and tasks` con `spec.md`, `plan.md` y `tasks.md`.
  **Hecho cuando:** `git status` está limpio.

## Paso 1 — Nota nueva con categoría (`feat(presentation)`)

- [x] **T-01 · Destinos con categoría** — *yo* · RF-26 a RF-28 · D-7
  `NotesDestination.newNote(category: NoteCategory?)` y `NoteEditorTarget.newNote(category: NoteCategory?)`. Actualizar las llamadas de producción: `NoteListViewModel` (de momento `.newNote(category: nil)`), `NoteEditorViewModel.init` y `NoteEditorScreen`.
- [x] **T-02 · Categoría inicial en el editor** — *yo* · depende de T-01 · RF-26, RF-27, RF-29
  `NoteEditorState.initial(for:)` usa la categoría de `.newNote(category:)`. Añadir un `#Preview` del editor nuevo con la categoría "Trabajo".
- [x] **T-03 · Raíz de la app** [P] — *yo* · depende de T-01
  `NotesAppApp`: `.newNote(let category)` ⇒ `editor(.newNote(category: category))`.
  **Hecho cuando:** la app compila.
- [x] **T-04 · Pruebas del paso 1** — *test-writer* · depende de T-02 y T-03 · RF-29 a RF-31 · D-8
  Adaptar a `.newNote(category:)` las pruebas existentes que lo usan (unas 25 llamadas en `PresentationTests`). Pruebas nuevas:
  - estado inicial con `.work`, `.personal` y `nil`;
  - cambiar en el editor la categoría asignada;
  - deshacer todos los pasos de una nota nueva conserva la categoría (RF-30);
  - una nota nueva que solo tiene categoría se descarta al salir (RF-31).
- [x] **T-05 · Cierre del paso 1** — *test-runner* + *yo*
  **Hecho cuando:** `PresentationTests` está en verde, la app compila y está hecho el commit `feat(presentation): open new note with an initial category`.

## Paso 2 — Filtro en "Mis notas" (`feat(presentation)`)

- [ ] **T-06 · Estado, intent y anuncios** — *yo* · RF-2, RF-17, RF-39 a RF-41, RF-48 a RF-50 · D-1
  `NoteListState`: `selectedCategory: NoteCategory?` (empieza en `nil`) y `categoryNotes: [Note]`. Derivados: `visibleNotes` (`results` o `categoryNotes`), `areFiltersEnabled` (cargado, sin error y con notas) e `isCategoryEmpty` (sin búsqueda, cargado, sin error, con notas, filtro de categoría y `categoryNotes` vacío). `NoteListIntent.filterTapped(NoteCategory?)`. `NoteListAnnouncement`: `.notes(Int)` y `.emptyCategory(NoteCategory)`.
- [ ] **T-07 · Filtro en `NoteListViewModel`** — *yo* · depende de T-06 · RF-3 a RF-5, RF-8 a RF-12, RF-20 a RF-28, RF-32 a RF-36, RF-42, RF-48 a RF-50, RF-52 · D-2, D-9
  - `updateResults()` calcula primero `categoryNotes` y después `results` sobre `categoryNotes`.
  - `.filterTapped` no hace nada si el filtro ya está seleccionado o si los filtros están deshabilitados. Si no, cambia `selectedCategory`, recalcula, cancela `pendingAnnouncement` y emite `.announce`:
    - `.emptyCategory` si la categoría queda vacía;
    - `.noMatches` si no hay resultados de búsqueda;
    - `.results(n)` si hay búsqueda;
    - `.notes(n)` en otro caso.
  - `.newNoteTapped` emite `.open(.newNote(category: state.selectedCategory))`.
  - En `start()`, una lista vacía también devuelve `selectedCategory` a `nil` (RF-52).
- [ ] **T-08 · Textos** [P] — *yo* · RF-15, RF-17, RF-48
  En `Localizable.xcstrings`, insertar solo las claves nuevas, sin reescribir el JSON: "%lld notas" (plural: "%lld nota" / "%lld notas"), "No tienes notas de Trabajo" y "No tienes notas de Personal". Añadir `NoteListStrings.notes(_:)` y `.emptyCategory(_:)`, y ampliar `announcement(_:)` con los casos nuevos.
- [ ] **T-09 · `NoteListScreen`** — *yo* · depende de T-06 y T-08 · RF-1, RF-6, RF-7, RF-13 a RF-19, RF-41, RF-44 a RF-47, RF-51 · D-10, D-12
  - **Chips:** pasan a ser `Button` que envían `.filterTapped`. Su aspecto depende de `state.selectedCategory`. Los títulos de "Trabajo" y "Personal" salen de `NoteCategory.title`. Llevan `.disabled(!state.areFiltersEnabled)`, `opacity 0.6` cuando están deshabilitados, el rasgo `.isSelected`, y `.padding(.vertical, 4)` y `.contentShape(Rectangle())` fuera de la cápsula.
  - **Contador:** `counter(state.categoryNotes.count)` sin búsqueda.
  - **Categoría vacía:** vista centrada con `emptyCategory`, después de `hasNoResults` en la prioridad, con el identificador nuevo `NoteListAccessibilityID.emptyCategory`.
  - **Volver arriba:** `@State` con un `ScrollPosition` en el `ScrollView` y `.onChange(of: state.selectedCategory)` que lo lleva arriba.
- [ ] **T-10 · `NoteListRoute`** [P] — *yo* · depende de T-08
  Comprobar que `.announce` publica los casos nuevos a través de `NoteListStrings.announcement`. Sin cambios en `@SceneStorage`: el filtro no se restaura (RF-37, RF-38).
- [ ] **T-11 · Previews** [P] — *yo* · depende de T-09
  Previews con estos estados:
  - "Trabajo" con notas;
  - categoría vacía en claro y oscuro;
  - búsqueda con un filtro de categoría;
  - filtros deshabilitados mientras carga y sin notas;
  - "Personal" con texto grande.
- [ ] **T-12 · Pruebas de Presentation** — *test-writer* · depende de T-07, T-08 y T-10
  ViewModel y estado:
  - cada filtro, notas sin categoría solo en "Todas", orden conservado y fijadas primero (CL-12);
  - `categoryNotes.count` para el contador, y "0 notas";
  - `isCategoryEmpty` y su prioridad frente a `isEmpty` y `hasNoResults` (CL-1, CL-2, CL-9);
  - búsqueda combinada con el filtro, cambiar de filtro con texto y vaciar el buscador con el filtro conservado (CL-8, CL-10);
  - tocar el filtro seleccionado o uno deshabilitado no cambia nada ni anuncia (CL-15);
  - `areFiltersEnabled` mientras carga, con error, sin notas y al llegar una (CL-13);
  - recalcular al llegar notas editadas, creadas, eliminadas o recuperadas (CL-3, CL-4, CL-6);
  - quedarse sin notas devuelve el filtro a "Todas" (CL-7);
  - "Nueva nota" con cada filtro;
  - los cuatro anuncios y la cancelación del anuncio pendiente de la búsqueda (con `ManualClock`);
  - re-suscribirse a `effects()`.

  Además, `NoteListStrings.notes` en singular y plural, `emptyCategory` y `announcement`.
- [ ] **T-13 · Cierre del paso 2** — *test-runner* + *yo*
  **Hecho cuando:** `PresentationTests` está en verde, la app compila y está hecho el commit `feat(presentation): filter notes by category`.

## Paso 3 — Pruebas de UI (`test(app)`)

- [ ] **T-14 · `NoteCategoryFilterUITests`** — *test-writer* · depende de T-13
  Flujos con `-UITesting`. Las notas de ejemplo no tienen categoría, así que cada prueba la asigna desde el editor:
  - "Trabajo" y "Personal" vacíos al empezar, con el mensaje y "0 notas" (CL-1);
  - asignar "Trabajo" a una nota y verla en "Todas" y en "Trabajo", no en "Personal", con el contador correcto;
  - "Nueva nota" desde "Personal" abre el editor con "Personal" seleccionado;
  - cambiar la categoría con un filtro activo y volver (CL-3);
  - buscar con filtro y cambiar de filtro sin perder el texto (CL-8, CL-10);
  - eliminar la única nota de una categoría y "Deshacer" (CL-6);
  - el filtro seleccionado tiene el rasgo "seleccionado";
  - con `-UITestingLoadFailure`, filtros deshabilitados (CL-13);
  - cambiar de filtro desde el final de la cuadrícula vuelve arriba (CL-14).
- [ ] **T-15 · Cierre del paso 3** — *test-runner* + *yo*
  **Hecho cuando:** `NotesAppUITests` completo está en verde, incluidas las pruebas de búsqueda, creación y eliminación, y está hecho el commit `test(app): cover category filter flows`.

## Paso 4 — Cierre

- [ ] **T-16 · Revisión de arquitectura** — *architecture-reviewer*
  **Hecho cuando:** responde "Sin violaciones de arquitectura" o se corrigen sus hallazgos. Además, `swift format lint` está limpio en el código nuevo.
- [ ] **T-17 · Demo manual** — *tú*
  En el iPhone, en modo claro y oscuro, los flujos de los criterios de finalización de la spec.
  - **VoiceOver:** nombre, "seleccionado" y "atenuado" de los filtros, y el anuncio al cambiar de filtro.
  - **Texto grande.**
  - **RF-38:** activar "Trabajo" y buscar, pasar la app a segundo plano, detenerla desde Xcode y volver a abrirla. Debe seguir el texto buscado con "Todas" seleccionado.
- [ ] **T-18 · Memoria y PR** — *yo*
  Actualizar `MEMORY.md`, incluida la línea pendiente sobre el simulador `iPhone Duo`: deja de recibir toques al desplegarlo. Abrir el PR hacia `main` con `/create-pr`.

## Cobertura de RF

| RF | Implementación | Prueba |
|---|---|---|
| RF-1 a RF-7 | T-06, T-07, T-09 | T-11, T-12, T-14 |
| RF-8 a RF-12 | T-07 | T-12, T-14 |
| RF-13 a RF-16 | T-08, T-09 | T-12, T-14 |
| RF-17 a RF-19 | T-06, T-09 | T-11, T-12, T-14 |
| RF-20 a RF-25 | T-07, T-09 | T-12, T-14 |
| RF-26 a RF-29 | T-01 a T-03, T-07 | T-04, T-12, T-14 |
| RF-30, RF-31 | sin cambios (D-8) | T-04 |
| RF-32 a RF-36 | T-07 | T-12, T-14 |
| RF-37 | T-06 | T-12 |
| RF-38 | T-10 | T-17 (demo manual) |
| RF-39 a RF-43 | T-06, T-07, T-09 | T-11, T-12, T-14 |
| RF-44 | T-09 | T-14 |
| RF-45 a RF-47 | T-09 | T-14, T-17 |
| RF-48 a RF-50 | T-07, T-08, T-10 | T-12, T-17 |
| RF-51 | T-09 | T-11, T-17 |
| RF-52 | T-07 | T-12 |
