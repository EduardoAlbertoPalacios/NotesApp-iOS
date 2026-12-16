# Tareas 012 — Vista de notas: cuadrícula o lista

**Estado:** aprobadas (2026-12-16).

Desglose del [plan 012](plan.md) (aprobado el 2026-12-16). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** el criterio que se comprueba antes de marcar la tarea. Si no se indica, basta con que el paquete compile.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-12-16) | Afecta |
|---|---|---|---|
| D-1 | Hoja de Ajustes | `SettingsOptionSheet` genérica, sacada de `ThemeSheet`; la usan las dos hojas (aprobado por el usuario) | T-18 |
| D-5 | Persistencia | Como el tema: memoria, suscriptores, escritura y relectura | T-07 |
| D-9 | Colocación | El diseño de la cuadrícula con una columna; solo cambia la tarjeta | T-14 |
| D-10, D-11 | Resumen | Un solo `Text` de cuatro líneas compuesto por `NoteSummary`; espacios de no separación dentro de cada tarea. Sujeto a T-02 | T-02, T-09 |
| — | Imagen en lista | Pegada a los bordes de la tarjeta | T-10 |

---

## Paso 0 — Preparación

- [x] **T-00 · Rama** — *yo*
  `feat/012-notes-view` creada desde `origin/main` (incluye el PR #11).
- [x] **T-01 · Documentos** — *yo* · depende de tu aprobación de estas tareas
  Commit `docs: add spec 012, plan and tasks`. Los cambios previos sin commit en `NotesApp/InfoPlist.xcstrings` y `Localizable.xcstrings` (formato de Xcode, ajenos a la spec) **no** entran en ningún commit.
  **Hecho cuando:** el commit solo contiene los tres documentos.

## Paso 1 — Comprobación del resumen (sin commit)

- [x] **T-02 · Prototipo** — *yo* · RF-18 a RF-22 · D-10, D-11
  Vista desechable en el simulador, capturada con tamaño de texto normal y muy grande:
  - cuatro líneas en total con texto, casillas y tareas mezclados;
  - puntos suspensivos también cuando la cuarta línea acaba justo en un salto de línea;
  - una tarea que no cabe pasa entera a la línea siguiente, también con guiones o barras;
  - una tarea más ancha que la línea empieza en línea nueva y se reparte por palabras.

  **Hecho cuando:** las capturas lo confirman y el prototipo está borrado. Si algo falla, te lo digo y cambio D-10 y D-11 en el plan antes de seguir. Resultado: confirmado, con los dos detalles anotados en D-11.

## Paso 2 — Domain (`feat(domain)`)

- [x] **T-03 · Modelo y contrato** — *yo* · RF-1, RF-9, RF-39 a RF-43 · D-2, D-3
  `NotesViewMode` (`grid`, `list`). `SettingsRepository`: `notesViewMode`, `setNotesViewMode(_:) throws(AppError)` y `notesViewModeUpdates()`.
- [x] **T-04 · Casos de uso** — *yo* · depende de T-03 · D-4
  `GetNotesViewModeUseCase`, `SetNotesViewModeUseCase` y `ObserveNotesViewModeUseCase`, `public` con `init` público.
- [x] **T-05 · Fakes** [P] — *test-writer* · depende de T-03
  `FakeSettingsRepository` en `DomainTests/Support` y `PresentationTests/Support`: vista en memoria, escritura que puede fallar sin perder el valor y stream de cambios.
- [x] **T-06 · Pruebas de Domain y cierre** — *test-writer* + *test-runner* · depende de T-04, T-05
  - Orden de `allCases`.
  - `Get`: la guardada; `.grid` si no hay, sin escribir nada.
  - `Set`: guarda; propaga `AppError`.
  - `Observe`: emite la vigente y después cada cambio.

  **Hecho cuando:** `DomainTests` en verde y commit `feat(domain): add notes view mode use cases`. Si `Data` no compila, se adelanta lo mínimo de T-07.

## Paso 3 — Data (`feat(data)`)

- [x] **T-07 · Repositorio** — *yo* · depende de T-03 · RF-39, RF-42, RF-43 · D-5
  `SettingsKey.notesViewMode` y su lectura, escritura y observación en `SettingsRepositoryImpl`.
- [x] **T-08 · Pruebas de Data y cierre** — *test-writer* + *test-runner* · depende de T-07
  Sin valor y valor desconocido ⇒ `nil`; escribir y leer; persiste en otra instancia; dos suscriptores reciben el cambio; cancelar uno no corta al otro.
  **Hecho cuando:** `DataTests` en verde y commit `feat(data): store and observe notes view mode`.

## Paso 4 — Presentation: tarjeta de lista (`feat(presentation)`)

- [x] **T-09 · Resumen** — *yo* · depende de T-02 · RF-18 a RF-22, RF-31 · D-10, D-11
  `NoteSummary`: compone texto y tareas, con formato, casillas y tachado; sin imágenes.
- [x] **T-10 · Tarjeta** — *yo* · depende de T-09 · RF-17, RF-23 a RF-31 · D-12 a D-14
  `NoteListCardView`: primera imagen pegada a los bordes, título con chincheta, resumen y pie con etiqueta y fecha. `NoteCardImageView` gana el parámetro de esquinas, con el valor actual por defecto.
- [x] **T-11 · VoiceOver** — *yo* · RF-48, RF-49 · D-15
  `NoteCardAccessibility.label` con la categoría opcional; la cuadrícula no la pasa.
- [x] **T-12 · Previews** — *yo* · depende de T-10
  En ambos temas: texto largo, tareas, tarea larga, mezcla, una y varias imágenes, imagen no disponible, sin contenido, sin título, con y sin categoría, fijada, los ocho colores y texto grande.
- [x] **T-13 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-09 a T-11
  - `NoteSummary`: todas las uniones entre bloques, líneas en blanco, imágenes intercaladas, tarea que cabe y más ancha que la línea.
  - Primera imagen: ninguna, una, varias, y en medio del contenido.
  - VoiceOver: contenido completo, con y sin categoría; la cuadrícula lee lo mismo que antes.
  - Contraste de la etiqueta ≥ 4,5:1 sobre los ocho colores, en ambos temas.

  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): add list note card`.

## Paso 5 — Presentation: "Mis notas" (`feat(presentation)`)

- [x] **T-14 · Estado, ViewModel y colocación** — *yo* · depende de T-04, T-10 · RF-3 a RF-5, RF-14 a RF-16, RF-32 a RF-38, RF-40, RF-43, RF-44 · D-6, D-7, D-9
  `NoteListState`: `viewMode` e `isViewSaveErrorPresented`. Intents `.viewModeTapped(_)` y `.viewSaveErrorDismissed`. `observeViewMode()` desde su propio `.task` en `NoteListRoute`. Una columna y `NoteListCardView` en lista; alerta "No se pudo guardar la vista".
- [x] **T-15 · Selector** — *yo* · depende de T-14 · RF-1, RF-2, RF-45, RF-46, RF-50 · D-8
  `NotesViewSelector` entre los filtros y "Última edición". Claves nuevas en `Localizable.xcstrings`: "Lista" y "No se pudo guardar la vista", insertando solo esas dos.
- [x] **T-16 · Previews de la pantalla** — *yo* · depende de T-15
  Lista y cuadrícula con selector, en ambos temas; vacía, sin resultados y con la alerta.
- [x] **T-17 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-14
  Empieza en la vista guardada; cambiar guarda; tocar la misma no guarda; se conservan filtro, texto, resultados y orden; funciona sin notas, cargando y con error; el fallo mantiene la vista y enciende la alerta; un cambio por el stream la actualiza; volver a observar tras cancelar.
  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): switch notes between grid and list`.

## Paso 6 — Presentation: Ajustes (`feat(presentation)`)

- [x] **T-18 · Hoja común** — *yo* · D-1
  `SettingsOptionSheet<Option>`; `ThemeSheet` pasa a usarla sin cambiar su aspecto ni sus identificadores, y se crea `NotesViewSheet`.
  **Hecho cuando:** `ThemeUITests` pasa sin tocar las pruebas.
- [x] **T-19 · Fila y lógica** — *yo* · depende de T-04, T-18 · RF-6 a RF-13, RF-43 a RF-47 · D-16
  Estado, intents, ViewModel, Route y fila "Vista de notas" habilitada; `SettingsSaveError.notesView` y su alerta. Previews de la fila con cada vista, la hoja en ambos temas y la alerta.
- [x] **T-20 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-19
  Carga la vista vigente; abrir la hoja; elegir otra la guarda y cierra; elegir la misma cierra sin guardar; cerrar sin elegir no cambia nada; fallo al guardar; cambio por el stream. Las pruebas del tema y del color siguen en verde.
  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): add notes view sheet to settings`.

## Paso 7 — NotesApp (`feat(app)`)

- [x] **T-21 · Composición** — *yo* · depende de T-17, T-20 · RF-40
  `AppContainer` crea los tres casos de uso con el mismo `SettingsRepository`; `NotesAppApp` los pasa a `NoteListRoute` y `SettingsRoute`.
  **Hecho cuando:** la app compila y arranca, y commit `feat(app): wire notes view mode`.

## Paso 8 — Pruebas de UI (`test(app)`)

- [x] **T-22 · `NotesViewUITests`** — *test-writer* · depende de T-21 · RF-1 a RF-14, RF-16, RF-32 a RF-36, RF-45 a RF-47
  Los flujos del paso 8 del plan. Se quita "Vista de notas" de las filas atenuadas en `NoteColorUITests`.
- [x] **T-23 · Suite completa** — *test-runner* · depende de T-22
  Con el `iPhone Duo` plegado y sin otra carga en el Mac. Cada fallo se repite solo y, si persiste, se compara con `main`.
  **Hecho cuando:** sin fallos causados por esta spec, y commit `test(app): cover notes view flows`.

## Paso 9 — Cierre

- [x] **T-24 · Arquitectura** — *architecture-reviewer* · depende de T-23
  **Hecho cuando:** responde "Sin violaciones de arquitectura".
- [x] **T-25 · Demo manual** — *tú* (con *yo*)
  Según los criterios de finalización de la spec. Además: fotos verticales en lista, volver de "Ajustes" sin ver un instante la vista anterior, y plegar y desplegar el iPhone Duo.
  Resultado: correcta (2026-12-16). Sin probar: iPad y VoiceOver en un iPhone real.
- [x] **T-26 · Memoria y PR** — *yo* · depende de T-25
  Actualizar `MEMORY.md` y abrir el PR hacia `main` con `/create-pr`.

## Cobertura de RF

| RF | Implementación | Prueba |
|---|---|---|
| RF-1, RF-2 | T-15 | T-16, T-22 |
| RF-3 a RF-5 | T-14 | T-17, T-22 |
| RF-6 a RF-13 | T-18, T-19 | T-20, T-22 |
| RF-14 | T-14 | T-17, T-22 |
| RF-15, RF-16 | T-14 | T-22, T-23, T-25 |
| RF-17, RF-23 a RF-31 | T-10 | T-12, T-13, T-25 |
| RF-18 a RF-22 | T-02, T-09 | T-12, T-13, T-25 |
| RF-32 a RF-38 | T-14 | T-17, T-22 |
| RF-39 a RF-42 | T-04, T-07, T-14 | T-06, T-08, T-17, T-25 |
| RF-43, RF-44 | T-07, T-14, T-19 | T-17, T-20 |
| RF-45 a RF-47 | T-15, T-19 | T-22, T-25 |
| RF-48, RF-49 | T-11 | T-13, T-25 |
| RF-50 | T-10, T-15, T-18 | T-12, T-16, T-25 |
