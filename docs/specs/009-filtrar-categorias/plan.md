# Plan 009 — Filtrar notas por categoría

Implementa la [spec 009](spec.md) (aprobada el 2026-12-09). Sigue `CLAUDE.md` y `.claude/rules/`. Toca `Presentation` y `NotesApp`. **No toca `Domain` ni `Data`**: las notas ya llegan con su categoría por `ObserveNotesUseCase`, y el filtro es una comparación en memoria. No hay esquema nuevo ni datos guardados nuevos.

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Cómo se representa el filtro | `NoteListState.selectedCategory: NoteCategory?`: `nil` = "Todas", `.work` = "Trabajo", `.personal` = "Personal". Sin tipo nuevo | Los tres filtros corresponden uno a uno con la categoría opcional de una nota. Al comparar `note.category == selectedCategory` solo con categoría, las notas sin categoría aparecen solo en "Todas" (RF-8 a RF-11) |
| D-2 | Dónde se filtra | En el ViewModel, en memoria, sobre `state.notes`, que ya llegan ordenadas por `NoteOrdering`. El resultado se guarda en `state.categoryNotes` (todas las notas si `selectedCategory == nil`). `results` pasa a buscar sobre `categoryNotes`, no sobre `notes` | RF-12 sin volver a ordenar, y RF-20 y RF-21. Se guarda en el estado y no se calcula en la vista, por la misma razón que `results` en la spec 004 (la vista se reevalúa cada minuto). Es una comparación de igualdad, así que no justifica un tipo de reglas en `Domain` como `NoteSearch`. Con 500 notas es O(n), muy por debajo de 100 ms |
| D-3 | Cuándo se recalcula | `updateResults()` (ya existe) recalcula primero `categoryNotes` y después `results`. Se llama al llegar notas del stream, al cambiar el texto buscado y al cambiar el filtro | RF-23 y RF-33 a RF-35: editar, crear, eliminar o "Deshacer" ya hacen que el stream vuelva a emitir |
| D-4 | Derivados del estado | `visibleNotes` = `isSearching ? results : categoryNotes`. Nuevo `areFiltersEnabled` (cargado, sin error y con notas: la misma condición que `isSearchEnabled`). Nuevo `isCategoryEmpty` (sin búsqueda, cargado, sin error, con notas, filtro de categoría y `categoryNotes` vacío). `hasNoResults` no cambia: ya exige que haya notas, y ahora `results` sale de `categoryNotes` | RF-17 a RF-19, RF-25 y RF-39 a RF-41. Prioridad en la vista: error → carga → "Aún no tienes notas" → sin resultados de búsqueda → categoría vacía → cuadrícula |
| D-5 | Intent | `.filterTapped(NoteCategory?)`. No hace nada si el filtro ya está seleccionado (RF-5) o si `!areFiltersEnabled` (RF-42). Si no, cambia `selectedCategory`, llama a `updateResults()` y anuncia (D-9) | Un solo intent para los tres filtros. La guarda de habilitado duplica el `.disabled` de la vista, para que la regla también se pruebe en el ViewModel |
| D-6 | Última nota eliminada | En `start()`, donde ya se vacía `searchText` al llegar una lista vacía, también se pone `selectedCategory = nil` | RF-52, en el mismo punto que RF-33 de la spec 004 |
| D-7 | Nota nueva con categoría | `NotesDestination.newNote` y `NoteEditorTarget.newNote` pasan a `.newNote(category: NoteCategory?)`. `NoteListViewModel` emite `.open(.newNote(category: state.selectedCategory))`. `NotesAppApp` pasa la categoría de un destino al otro. `NoteEditorState.initial(for:)` la usa como categoría inicial | RF-26 a RF-29. El editor no sabe nada de filtros: solo recibe una categoría inicial. Hay que actualizar unas 30 llamadas que construyen o comparan `.newNote` (unas 25 en pruebas) |
| D-8 | Deshacer y descarte de una nota nueva | Sin cambios de código. La categoría no forma parte de las instantáneas de `NoteUndo` (D-2 de la spec 008), y `NoteDraft.isEmptyWhenCleaned` no tiene en cuenta la categoría (RF-9 de la spec 003) | RF-30 y RF-31 se cumplen ya. Se cubren con pruebas para que no se rompan |
| D-9 | Anuncio de VoiceOver | Al cambiar de filtro, el ViewModel cancela el anuncio pendiente de la búsqueda (`pendingAnnouncement`) y emite enseguida `.announce`: `.notes(Int)` sin búsqueda; `.results(Int)` con búsqueda; `.noMatches(String)` si no hay resultados; `.emptyCategory(NoteCategory)` si la categoría está vacía. `NoteListRoute` ya publica cualquier `.announce` | RF-48 a RF-50. Cancelar el anuncio pendiente evita dos anuncios seguidos si el usuario toca un filtro menos de 1 s después de escribir. El efecto se pierde si la lista no está visible, que es lo correcto para un anuncio |
| D-10 | Volver al principio | `NoteListScreen` guarda una `@State var scrollPosition = ScrollPosition(edge: .top)` en el `ScrollView` y, con `.onChange(of: state.selectedCategory)`, llama a `scrollPosition.scrollTo(edge: .top)` | RF-44. Es estado de la propia vista, como el `@FocusState` del buscador: la pantalla sigue sin estado de negocio. Como el filtro está dentro del `ScrollView`, volver arriba muestra la cabecera y el principio de la cuadrícula. Tocar el filtro ya seleccionado no cambia el estado, así que no desplaza (CL-15) |
| D-11 | Chips | Cada chip pasa a ser un `Button` que envía `.filterTapped`, con el aspecto actual según `state.selectedCategory`. Los textos de "Trabajo" y "Personal" salen de `NoteCategory.title`. `.disabled(!state.areFiltersEnabled)` y la misma atenuación que el buscador (`opacity 0.6`). Se mantiene el rasgo `.isSelected` | RF-1 a RF-7, RF-39 a RF-42, RF-45 a RF-47. VoiceOver dice "atenuado" en un botón deshabilitado, que es su forma de indicar que no está disponible |
| D-12 | Zona táctil de 44 pt | El chip mide hoy unos 36 pt de alto. Se añade `.padding(.vertical, 4)` fuera de la cápsula y `.contentShape(Rectangle())` | RNF de accesibilidad sin cambiar el aspecto de la cápsula. Coste: la fila de filtros crece 8 pt. Ver propuestas |
| D-13 | Contador | Sin búsqueda: `NoteListStrings.counter(state.categoryNotes.count)`. Con "Todas" es el total, igual que ahora. "0 notas" sale de la variante `other` del plural que ya existe | RF-13 a RF-16 sin textos nuevos |
| D-14 | Categoría vacía | Vista centrada como `noResultsView`, con `NoteListStrings.emptyCategory(_:)` e identificador `noteList.emptyCategory`. Dos claves completas, "No tienes notas de Trabajo" y "No tienes notas de Personal", sin interpolar la categoría | RF-17, RF-51. Con frases completas, otro idioma puede cambiar la preposición o la concordancia |
| D-15 | No recordar el filtro | `selectedCategory` empieza en `nil` y no va a `@SceneStorage`, a diferencia de `searchText` | RF-37 y RF-38 por defecto, sin código |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Fila de filtros 8 pt más alta (D-12) | Aceptado por el usuario el 2026-12-09 |
| Animación al cambiar de filtro | Ninguna: la cuadrícula cambia sin transición, como al buscar |
| Aviso de "Deshacer" visible al tocar un filtro | El aviso no se oculta: la spec 003 solo lo oculta al abrir otra pantalla o al pasar a segundo plano |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- Ya creada: `feat/009-category-filter` desde `main`. La spec y el plan se commitean al aprobar las tareas (`docs: add spec 009 and plan`).

### Paso 1 — Nota nueva con categoría (`feat(presentation)`)
- `NotesDestination.newNote(category:)`, `NoteEditorTarget.newNote(category:)`, `NoteEditorState.initial(for:)` y `NoteEditorViewModel.init` (D-7).
- `NotesAppApp`: pasar la categoría del destino al editor.
- `NoteListViewModel`: `.newNoteTapped` emite `.newNote(category: nil)` (todavía no hay filtro).
- `#Preview` del editor nuevo con categoría.
- `test-writer`: adaptar las llamadas a `.newNote` de las pruebas existentes. Pruebas nuevas: estado inicial con cada categoría y con `nil`; deshacer todos los pasos de una nota nueva conserva la categoría (RF-30); una nota nueva solo con categoría se descarta al salir (RF-31).

### Paso 2 — Filtro en "Mis notas" (`feat(presentation)`)
- `NoteListState`: `selectedCategory`, `categoryNotes`, `areFiltersEnabled` e `isCategoryEmpty` (D-1, D-2, D-4).
- `NoteListIntent.filterTapped(NoteCategory?)` y lógica del ViewModel (D-3, D-5, D-6, D-9). `.newNoteTapped` pasa `state.selectedCategory`.
- `NoteListAnnouncement`: `.notes(Int)` y `.emptyCategory(NoteCategory)`.
- `NoteListScreen`: chips como botones (D-11, D-12), vista de categoría vacía (D-14), contador (D-13) y vuelta arriba (D-10).
- `NoteListStrings`: `notes(_:)` ("1 nota" / "%lld notas", plural) y `emptyCategory(_:)`. Claves nuevas en `Localizable.xcstrings`, insertadas sin reescribir el JSON.
- `NoteListAccessibilityID.emptyCategory`.
- `#Preview`: "Trabajo" con notas, categoría vacía (claro y oscuro), búsqueda con filtro, filtros deshabilitados (cargando y sin notas) y texto grande.
- `test-writer`, pruebas del ViewModel y del estado:
  - filtrar con cada filtro, notas sin categoría solo en "Todas", orden conservado (RF-8 a RF-12, CL-12);
  - contador y `categoryNotes.count` (RF-13 a RF-16);
  - `isCategoryEmpty` y prioridad frente a `isEmpty` y `hasNoResults` (RF-17 a RF-19, RF-25, CL-1, CL-2, CL-9);
  - búsqueda combinada, cambiar de filtro con texto, vaciar el buscador (RF-20 a RF-24, CL-8, CL-10);
  - tocar el filtro seleccionado o uno deshabilitado no cambia nada ni anuncia (RF-5, RF-42, CL-15);
  - filtros deshabilitados al cargar, con error o sin notas, y habilitados al llegar una (RF-39 a RF-43, CL-13);
  - el stream emite tras editar, crear, eliminar o "Deshacer" (RF-33 a RF-36, CL-3, CL-4, CL-6);
  - última nota eliminada ⇒ "Todas" (RF-52, CL-7);
  - "Nueva nota" con cada filtro (RF-26 a RF-28);
  - anuncios al cambiar de filtro y cancelación del anuncio pendiente de la búsqueda (RF-48 a RF-50);
  - re-suscribirse a `effects()`;
  - `NoteListStrings.notes` y `emptyCategory`.

### Paso 3 — Pruebas de UI (`test(app)`)
- `test-writer`, en `NoteCategoryFilterUITests` (`-UITesting`). Las notas de ejemplo no tienen categoría, así que cada prueba asigna categorías desde el editor:
  - "Trabajo" y "Personal" vacíos al empezar: mensaje y "0 notas" (CL-1);
  - asignar "Trabajo" a una nota y verla solo en "Todas" y "Trabajo", con el contador correcto;
  - "Nueva nota" desde "Personal" crea una nota de Personal (RF-27);
  - cambiar la categoría con un filtro activo y volver (CL-3);
  - buscar con filtro y cambiar de filtro sin perder el texto (CL-8, CL-10);
  - eliminar la única nota de una categoría y "Deshacer" (CL-6);
  - el filtro seleccionado tiene el rasgo "seleccionado" (RF-46);
  - con `-UITestingLoadFailure`, filtros deshabilitados (CL-13);
  - cambiar de filtro desde el final de la cuadrícula vuelve arriba (CL-14).
- Comprobar que siguen en verde las pruebas de UI de búsqueda, creación y eliminación.

### Paso 4 — Cierre
- `architecture-reviewer` sin violaciones, `swift format lint` y todas las pruebas en verde.
- Demo manual de los criterios de finalización de la spec, con RF-38 (cierre del sistema: Xcode › Stop con la app en segundo plano) y VoiceOver.
- Actualizar `MEMORY.md`. Incluir la nota pendiente sobre el fallo de toques del simulador `iPhone Duo` desplegado.

## Trazabilidad RF → paso

| RF | Paso |
|---|---|
| RF-1 a RF-7 | 2, 3 |
| RF-8 a RF-25 | 2, 3 |
| RF-26 a RF-29 | 1, 2, 3 |
| RF-30, RF-31 | 1 |
| RF-32 a RF-36 | 2, 3 |
| RF-37 | 2 (estado inicial) |
| RF-38 | demo manual |
| RF-39 a RF-43 | 2, 3 |
| RF-44 | 3 |
| RF-45 a RF-47 | 2 (previews), 3 y demo manual con VoiceOver |
| RF-48 a RF-50 | 2 y demo manual con VoiceOver |
| RF-51 | previews y demo manual |
| RF-52 | 2 |
