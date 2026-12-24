# Tareas 014 — Papelera de notas eliminadas

**Estado:** aprobadas (2026-12-24).

Desglose del [plan 014](plan.md) (aprobado el 2026-12-24). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** el criterio que se comprueba antes de marcar la tarea. Si no se indica, basta con que el proyecto compile.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-12-24) | Afecta |
|---|---|---|---|
| D-1 | Dónde vive la papelera | En la misma nota, con `deletedAt`; esquema V3 y migración ligera | T-02 |
| D-5 | Restaurar una nota que ya no existe | Caso nuevo `AppError.notFound` | T-04, T-07 |
| D-8, D-9 | Plazo ausente, ilegible o no guardado | 30 días, "Nunca" y el anterior, respectivamente | T-05, T-06, T-08 |
| D-10 | Color sin guardar al eliminar | La papelera guarda el color del editor (corrige un fallo existente) | T-11 |
| D-16 | Limpieza de imágenes sin nota | Cuenta también las de la papelera; se hace antes de que eliminar la use | T-06, T-11 |
| D-26 | Cuándo se borran las vencidas | Al pasar la app a activa, nunca al construirla | T-24 |
| — | Confirmación al acortar el plazo | "¿Cambiar el plazo?", con "Cancelar" y "Eliminar" | T-17 |

---

## Paso 0 — Preparación

- [x] **T-00 · Rama** — *yo* · depende de tu aprobación de estas tareas
  `feat/014-trash` creada desde `origin/main` (incluye el PR #13).
- [x] **T-01 · Documentos** — *yo* · depende de T-00
  Commit `docs: add spec 014, plan and tasks`.
  **Hecho cuando:** el commit solo contiene los tres documentos.

## Paso 1 — Data: esquema V3 (`feat(data)`)

- [x] **T-02 · Esquema y migración** — *yo* · D-1
  `NotesSchemaV3` con `deletedAt: Date?`, etapa ligera V2 → V3, alias `NoteEntity` y `DataAssembly` en V3. V1 y V2 no se tocan.
- [x] **T-03 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-02
  V2 → V3 y V1 → V3 sobre el mismo archivo: se conservan contenido, imágenes, categoría, fijada, fecha y orden; `deletedAt` es `nil`.
  **Hecho cuando:** `DataTests` en verde y commit `feat(data): add notes schema v3 with deletion date`.

## Paso 2 — Domain y Data: papelera (`feat(data)`)

El protocolo y su implementación van en un solo commit, porque por separado el paquete no compila.

- [x] **T-04 · Modelos y contratos** — *yo* · RF-6, RF-49 · D-2, D-3, D-5, D-6, D-8, D-9
  `AppError.notFound`, `TrashedNote` y `TrashRetention`. `NoteRepository`: `observeTrash()`, `moveToTrash(_:at:)`, `restore(id:)` y `deleteFromTrash(ids:)`. `SettingsRepository`: `trashRetention` y `setTrashRetention(_:)`.
- [x] **T-05 · Reglas de tiempo** — *yo* · depende de T-04 · RF-23, RF-25, RF-58, RF-65, CL-12, CL-13 · D-7
  `NoteTrash`: vencida, días que faltan, orden y selección de vencidas, con `now` y `Calendar` como parámetros.
- [x] **T-06 · Casos de uso** — *yo* · depende de T-05 · RF-37, RF-44, RF-60, RF-61, RF-64, RF-66 · D-12 a D-16
  `ObserveTrashUseCase`, `DeleteTrashedNotesUseCase`, `PurgeExpiredNotesUseCase`, `GetTrashRetentionUseCase` y `SetTrashRetentionUseCase`. `PurgeUnusedNoteImagesUseCase` cuenta las imágenes de la papelera y no borra nada si falla cualquiera de las dos lecturas.
- [x] **T-07 · Repositorio de notas** — *yo* · depende de T-04 · RF-2, RF-3, RF-7, RF-8, RF-29, RF-46 · D-3, D-4
  Implementación en `NoteLocalDataSource`, `NoteRepositoryImpl` y `UnavailableNoteRepository`. `save` no toca `deletedAt`; `deleteFromTrash` comprueba dentro del actor que la nota siga en la papelera, y es un solo guardado.
- [x] **T-08 · Repositorio de ajustes** — *yo* · depende de T-04 · RF-59 a RF-62 · D-8, D-9
  `SettingsKey.trashRetention`; distingue ausente de ilegible, también si el valor es de otro tipo; repone el anterior si no se puede guardar.
- [x] **T-09 · Fakes** [P] — *test-writer* · depende de T-04
  `FakeNoteRepository` y `FakeSettingsRepository` en `DomainTests/Support` y `PresentationTests/Support`: papelera en memoria, plazo ausente o ilegible y fallos por operación.
- [x] **T-10 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-05 a T-09
  - `NoteTrash`: justo antes y justo después de vencer; 0, 1 y N días; cambio de hora; reloj atrasado y adelantado; "Nunca"; orden.
  - Casos de uso: solo se borran las imágenes de las notas borradas de verdad; un fallo de imágenes no es un error; con "Nunca" o sin poder leer no se borra nada.
  - Limpieza de imágenes: conserva las de la papelera; si falla la lectura de la papelera, no borra ninguna.
  - `Data`: `observeNotes` y `observeTrash` no se mezclan; mover una nota no guardada; un guardado tardío no la saca de la papelera; `deleteFromTrash` ignora una restaurada; `restore` de una inexistente ⇒ `.notFound`; `nextSequence` cuenta las de la papelera; el plazo persiste en otra instancia.

  **Hecho cuando:** `DomainTests` y `DataTests` en verde, la app compila y commit `feat(data): add note trash storage and use cases`.

## Paso 3 — Eliminar mueve a la papelera (`feat(presentation)`)

- [x] **T-11 · Eliminar y restaurar** — *yo* · depende de T-10 · RF-1 a RF-7, RF-9, RF-13, RF-29 · D-10, D-11
  `DeleteNoteUseCase` usa `moveToTrash`, con el color del editor; `RestoreNoteUseCase` recibe el `id`.
- [x] **T-12 · Aviso de "Mis notas"** — *yo* · depende de T-11 · RF-10 a RF-15, RF-67 · D-17
  Texto y anuncio "Nota movida a la papelera"; ocultar el aviso ya no borra nada. Se quita `deleteNoteImages` de `NoteListViewModel`, `NoteListRoute`, `AppContainer` y `NotesAppApp`, y se elimina `DeleteNoteImagesUseCase`.
- [x] **T-13 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-12
  Se adaptan las de eliminar, deshacer, aviso e imágenes. Nuevas: nota nunca guardada, vaciada y nueva vacía; color sin guardar; ocultar el aviso por cada vía conserva la nota y sus imágenes; fallo de "Deshacer".
  **Hecho cuando:** las unitarias de los tres targets en verde y commit `feat(presentation): move deleted notes to trash`.

## Paso 4 — Presentation: pantalla "Papelera" (`feat(presentation)`)

- [x] **T-14 · Comprobación de hoja y alerta** (sin commit) — *yo* · D-22
  Prototipo desechable: una alerta pedida al cerrarse una hoja aparece siempre, tanto al elegir una opción como al deslizar.
  **Hecho cuando:** confirmado en el simulador y prototipo borrado. Si falla, te lo digo y cambio D-22 antes de seguir.
- [x] **T-15 · Piezas comunes** — *yo* · RF-24, RF-25, RF-33 · D-20, D-23
  `NoteListCardView` con el tipo de pie (categoría y fecha, o días que faltan sin chincheta). Vista común para los avisos, extraída de `NoteListScreen` sin cambiar su aspecto ni sus identificadores.
- [x] **T-16 · Estado y ViewModel: lista, restaurar y eliminar** — *yo* · depende de T-10 · RF-21 a RF-23, RF-25 a RF-47, RF-65, CL-14 · D-18, D-19, D-22
  `TrashState`, `TrashIntent`, `TrashEffect` y `TrashViewModel`, con recálculo por minutos y al volver a primer plano.
- [x] **T-17 · ViewModel: plazo** — *yo* · depende de T-16 · RF-48 a RF-58, RF-62, RF-63 · D-24
  Aplicar sin preguntar si ninguna nota queda vencida; si no, confirmar, guardar y después borrar.
- [x] **T-18 · Pantalla y hojas** — *yo* · depende de T-15, T-17 · RF-22, RF-24, RF-26 a RF-28, RF-30, RF-36, RF-41 a RF-43, RF-48 a RF-50, RF-54, RF-67 a RF-70, RF-72, CL-8, CL-16 · D-18, D-21
  `TrashScreen`, `TrashActionsSheet`, hoja del plazo con `SettingsOptionSheet` y `TrashRoute`. Textos nuevos en `Localizable.xcstrings` con plurales, insertando solo esas claves.
- [x] **T-19 · Previews** — *yo* · depende de T-18
  En ambos temas: los ocho colores, imagen, tareas, sin título, título largo, "Nunca", vacía, cargando, error, las dos hojas, aviso, alertas y texto grande.
- [x] **T-20 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-18
  - Cada intent; cancelar no borra nada; cada fallo conserva la nota o el plazo y avisa.
  - Plazo igual, más largo y más corto, con y sin notas afectadas; un fallo al guardarlo no borra nada.
  - La confirmación espera al cierre de la hoja; la hoja se cierra si la nota desaparece.
  - Con `ManualClock`: cambio de día, nota que vence con la pantalla abierta y aviso de 5 s.
  - Textos en singular y plural; lectura de VoiceOver; volver a suscribirse a `effects()`.
  - Contraste del texto de los días ≥ 4,5:1 sobre los ocho colores, en ambos temas.

  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): add trash screen`.

## Paso 5 — Presentation: fila en "Ajustes" (`feat(presentation)`)

- [x] **T-21 · Fila "Papelera"** — *yo* · depende de T-10 · RF-16 a RF-20, RF-71 · D-25
  `SettingsState` con el número de notas o desconocido; intent, efecto y observación desde `.task`; fila habilitada. Se añade `NotesDestination.trash`. Previews de varias notas, una, vacía y desconocido.
- [x] **T-22 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-21
  Varias, una, ninguna, fallo de lectura, cambios con la pantalla abierta y apertura de la papelera.
  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): enable trash row in settings`. Si `NotesDestination.trash` obliga a tocar `NotesAppApp` para compilar, se adelanta lo mínimo de T-23.

## Paso 6 — NotesApp (`feat(app)`)

- [x] **T-23 · Composición y navegación** — *yo* · depende de T-20, T-22 · RF-20, RF-21
  Casos de uso en `AppContainer`, `TrashRoute` en `NotesAppApp` y vuelta a "Ajustes".
- [x] **T-24 · Borrado automático** — *yo* · depende de T-23 · RF-64, RF-66 · D-26
  `NoteTrashPurge`, llamado cuando la app pasa a activa; no lanza dos a la vez.
- [x] **T-25 · Datos para pruebas de UI** — *yo* · depende de T-23 · D-27
  `-UITestingTrash`: una nota vencida, una que vence mañana y una reciente, solo en el almacén en memoria.
- [x] **T-26 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-24
  `NoteTrashPurge`: borra las vencidas, no se solapa y reintenta en la siguiente activación tras un fallo.
  **Hecho cuando:** la app compila y arranca, unitarias en verde y commit `feat(app): wire trash and automatic deletion`.

## Paso 7 — Pruebas de UI (`test(app)`)

- [x] **T-27 · `TrashUITests`** — *test-writer* · depende de T-26 · RF-1, RF-8, RF-10 a RF-13, RF-16 a RF-22, RF-25 a RF-27, RF-30 a RF-57, RF-65, RF-68 a RF-71
  Los flujos del paso 7 del plan. Se adaptan `NoteDeletionUITests` (texto del aviso) y `NoteColorUITests` (la fila `settings.trashRow` ya no está atenuada).
- [x] **T-28 · Suite completa** — *test-runner* · depende de T-27
  Con el `iPhone Duo` plegado y sin otra carga en el Mac. Cada fallo se repite solo y, si persiste, se compara con `main`.
  **Hecho cuando:** sin fallos causados por esta spec, y commit `test(app): cover trash flows`.

## Paso 8 — Cierre

- [x] **T-29 · Arquitectura** — *architecture-reviewer* · depende de T-28
  **Hecho cuando:** responde "Sin violaciones de arquitectura".
- [ ] **T-30 · Demo manual** — *tú* (con *yo*) · depende de T-29
  Según los criterios de finalización de la spec. Además:
  - **Actualización:** instalar la versión de `main`, crear notas con imágenes e instalar encima la nueva.
  - **Imágenes:** eliminar una nota con imágenes, cerrar y abrir la app, y restaurarla con ellas.
  - VoiceOver, texto grande, y plegar y desplegar el iPhone Duo.
- [x] **T-31 · Specs anteriores** — *yo* · depende de T-30
  Anotar las specs 003, 005, 010, 011 y 012 donde esta las sustituye. Commit `docs: note trash changes in earlier specs`.
- [ ] **T-32 · Memoria y PR** — *yo* · depende de T-31
  Actualizar `MEMORY.md` y abrir el PR hacia `main` con `/create-pr`.

## Cobertura de RF

| RF | Implementación | Prueba |
|---|---|---|
| RF-1 a RF-7 | T-07, T-11 | T-10, T-13, T-27 |
| RF-8 | T-07 | T-10, T-27 |
| RF-9 | T-11 | T-13 |
| RF-10 a RF-15 | T-12 | T-13, T-27 |
| RF-16 a RF-19 | T-21 | T-22, T-27 |
| RF-20, RF-21 | T-16, T-21, T-23 | T-20, T-22, T-27 |
| RF-22, RF-24 | T-15, T-18 | T-19, T-27, T-30 |
| RF-23, RF-25 | T-05, T-16 | T-10, T-20, T-27 |
| RF-26 a RF-28 | T-16, T-18 | T-19, T-20, T-27 |
| RF-29 | T-07, T-11 | T-10, T-30 |
| RF-30 a RF-47 | T-06, T-07, T-16, T-18 | T-10, T-20, T-27 |
| RF-48 a RF-57 | T-17, T-18 | T-20, T-27 |
| RF-58 | T-05, T-17 | T-10, T-20 |
| RF-59 a RF-63 | T-06, T-08, T-17 | T-10, T-20, T-30 |
| RF-64, RF-66 | T-06, T-24 | T-10, T-26, T-30 |
| RF-65 | T-05, T-16 | T-10, T-20, T-27 |
| RF-67 a RF-71 | T-12, T-18, T-21 | T-20, T-22, T-27, T-30 |
| RF-72 | T-18 | T-19, T-30 |
