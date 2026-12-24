# Plan 014 — Papelera de notas eliminadas

**Estado:** aprobado (2026-12-24).

Implementa la [spec 014](spec.md) (aprobada el 2026-12-24). Sigue `CLAUDE.md` y `.claude/rules/`. Toca los cinco módulos: `Common` (un caso de error), `Domain` (papelera, plazo y casos de uso), `Data` (**esquema V3 de SwiftData con migración**, papelera y ajuste del plazo), `Presentation` (pantalla "Papelera", aviso de "Mis notas" y fila de "Ajustes") y `NotesApp` (composición, navegación y borrado automático). Sin dependencias, módulos ni targets nuevos.

## Decisiones técnicas

### Datos y reglas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Esquema | `NotesSchemaV3` añade a `NoteEntity` `deletedAt: Date?`; `nil` es una nota que no está en la papelera. Etapa ligera V2 → V3; el alias `NoteEntity` y `DataAssembly` pasan a V3. V1 y V2 no se tocan | La nota no cambia de sitio: eliminar y restaurar son un solo cambio y conservan todo (RF-29). Las notas existentes quedan fuera de la papelera |
| D-2 | Modelo | `public struct TrashedNote { let note: Note; let deletedAt: Date }`. `Note` no cambia | El editor, la búsqueda y las tarjetas no tienen que saber de la papelera, y no se puede pasar por error una nota eliminada a "Mis notas" |
| D-3 | Repositorio | `NoteRepository` gana `observeTrash()`, `moveToTrash(_ note: Note, at: Date)`, `restore(id:)` y `deleteFromTrash(ids:) -> Set<UUID>` (las que borró de verdad). `observeNotes()` solo emite notas con `deletedAt == nil`. `delete(id:)` queda solo para descartar una nota nueva vacía | `moveToTrash` guarda contenido y fecha en una sola operación, exista o no la nota (RF-2, RF-3, RF-6). Vaciar es un solo guardado: o se borran todas o ninguna (RF-46) |
| D-4 | Carreras entre ventanas y borrado automático | `deleteFromTrash` comprueba dentro del actor que la nota siga en la papelera. `save(_:)` no toca `deletedAt` | Una nota restaurada mientras se calculaban las vencidas no se borra. Un guardado tardío desde otra ventana no saca la nota de la papelera |
| D-5 | Nota que ya no existe | `restore(id:)` lanza un caso nuevo, `AppError.notFound` | Sin él, "Restaurar" parecería haber funcionado sobre una nota borrada en otra ventana. Se trata como RF-14, RF-15, RF-34 y RF-35 |
| D-6 | Plazo | `enum TrashRetention: String, CaseIterable { case days7, days30, days90, never }`, en el orden de RF-49 | El `rawValue` es lo que se guarda; los nombres visibles viven en `Presentation` |
| D-7 | Reglas de tiempo | `enum NoteTrash` puro, con `isExpired`, `daysLeft`, `sorted` y `expired(in:)`, que reciben `now` y `Calendar`. El vencimiento es `deletedAt` más N días de calendario; `daysLeft` va de 0 a N | RF-23, RF-25, RF-58 y RF-65, CL-12 y CL-13 se prueban con fechas fijas. Sumar días de calendario evita errores en los cambios de hora |
| D-8 | Leer el plazo | `SettingsRepository` gana `trashRetention: TrashRetention? { get throws(AppError) }`: `nil` si no hay ninguno, `.corruptedData` si hay algo ilegible. `GetTrashRetentionUseCase` lo convierte en "30 días" y "Nunca" | RF-60 y RF-61 piden resultados distintos; el `nil` que usan los demás ajustes los confundiría y podría borrar notas |
| D-9 | Guardar el plazo | `setTrashRetention(_:)` escribe y relee; si no coincide, repone el valor anterior y lanza. **No** queda en memoria como el tema y la vista | RF-62: si no se guarda, manda el anterior |

### Casos de uso

| # | Caso de uso | Qué hace |
|---|---|---|
| D-10 | `DeleteNoteUseCase` (existente) | Llama a `moveToTrash` en lugar de `delete`, también con una nota que nunca se guardó. Conserva sus reglas para notas vacías (RF-4, RF-5). **Corrige un detalle:** la copia lleva el color del editor, no el último guardado; hoy, cambiar el color y eliminar antes de que se guarde lo pierde, en contra del caso límite de la spec 005 |
| D-11 | `RestoreNoteUseCase` (existente) | Pasa a recibir el `id` y llama a `restore(id:)`. Lo usan "Deshacer" y "Restaurar" |
| D-12 | `ObserveTrashUseCase` | Emite las notas de la papelera ordenadas; la exclusión de las vencidas la aplica `NoteTrash` con la hora y el plazo del momento |
| D-13 | `DeleteTrashedNotesUseCase` | Borra las notas indicadas y después las imágenes de las que se borraron de verdad. Lo usan eliminar una, vaciar y las vencidas. Si fallan solo las imágenes, no es un error: las recoge la limpieza de huérfanos (plan 010, D-24) |
| D-14 | `PurgeExpiredNotesUseCase` | Lee el plazo y la papelera, y borra las vencidas (RF-64). Con "Nunca" no hace nada |
| D-15 | `GetTrashRetentionUseCase` y `SetTrashRetentionUseCase` | Leer y guardar el plazo (D-8, D-9) |
| D-16 | `PurgeUnusedNoteImagesUseCase` (existente) | Cuenta como usadas también las imágenes de la papelera; si no puede leer las notas **o** la papelera, no borra nada. **Es el punto más delicado:** sin este cambio, el siguiente arranque borraría las imágenes de las notas de la papelera |

`DeleteNoteImagesUseCase` deja de usarse y se elimina: su trabajo pasa a D-13.

### Presentación y app

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-17 | "Mis notas" | `NoteListViewModel` pierde `deleteNoteImages`: ocultar el aviso ya no borra nada. Cambian el texto y el anuncio a "Nota movida a la papelera". El resto del aviso no cambia; ya se oculta al abrir "Ajustes" (RF-12) | RF-10 a RF-15 |
| D-18 | Pantalla | Carpeta `Trash/` con `TrashState`, `TrashIntent`, `TrashEffect`, `TrashViewModel`, `TrashRoute` y `TrashScreen`. Destino nuevo `NotesDestination.trash` | Estructura MVI de `CLAUDE.md` |
| D-19 | Paso del tiempo | El ViewModel guarda las notas recibidas y recalcula visibles y días que faltan al recibir notas, al cambiar el plazo, al volver a primer plano y cada minuto con el `Clock` inyectado | RF-25 y RF-65 con la pantalla abierta a medianoche; se prueba con `ManualClock`. Si la nota de la hoja desaparece, la hoja se cierra (CL-14) |
| D-20 | Tarjeta | `NoteListCardView` recibe el tipo de pie: categoría y fecha, como hoy, o el texto de los días que faltan. El segundo oculta la chincheta y usa `onFill` | Una sola vista garantiza el mismo aspecto (RF-24). El gris secundario no llega a 4,5:1 sobre Rosa (plan 012, D-14) |
| D-21 | Hojas | La del plazo reutiliza `SettingsOptionSheet`. La de acciones es nueva, `TrashActionsSheet`, con el mismo estilo | RF-30, RF-49 y RF-50 |
| D-22 | Hoja seguida de confirmación | El ViewModel guarda la confirmación pendiente y la muestra cuando la hoja avisa de que se ha cerrado (`onDismiss`) | SwiftUI puede descartar una alerta presentada mientras se cierra una hoja |
| D-23 | Avisos | "Nota restaurada" y los fallos usan el mismo estilo que el aviso de "Mis notas", extraído a una vista común (`NoteBanner`), y duran 5 s. VoiceOver lee los dos. **Cambio (2026-12-24, T-14):** los fallos iban a ser alertas, pero SwiftUI descarta la que se presenta mientras se cierra la de confirmación, y el usuario no se enteraba | RF-33, RF-35, RF-40, RF-47, RF-63 y RF-67. Van en el estado, para que no se pierdan |
| D-24 | Cambio de plazo | Primero se guarda el plazo y después se borran las vencidas. Si falla el borrado, quedan ocultas y se reintenta (RF-65, RF-66) | Nunca se borra nada con un plazo que no se guardó (RF-62) |
| D-25 | "Ajustes" | `SettingsViewModel` observa la papelera y guarda el número de notas, o "desconocido" si falla la lectura. La fila deja de ser `disabledRow` | RF-16 a RF-19 y RF-71 |
| D-26 | Borrado automático | `NoteTrashPurge`, `@MainActor`, creado por `AppContainer`. `NotesAppApp` lo llama cuando `scenePhase` pasa a `.active`; si ya hay uno en curso, no lanza otro | Cubre abrir y volver a primer plano (RF-64). Solo con la app activa, nunca al construirla: así no se leen ajustes con el dispositivo bloqueado, cuando el plazo podría parecer no elegido |
| D-27 | Pruebas de UI | Argumento `-UITestingTrash`: el almacén en memoria arranca con una nota vencida, una que vence mañana y una reciente | XCUITest no puede cambiar la fecha del dispositivo |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Icono del botón del plazo | `timer` de SF Symbols, como el cronómetro de Android |
| Título de la confirmación del plazo | "¿Cambiar el plazo?", con "Cancelar" y "Eliminar" |
| "Eliminar" y "Vaciar" en las alertas | En rojo, con el estilo destructivo del sistema. En la hoja, "Eliminar definitivamente" va en color normal, como en la captura |
| Papelera cargando | Sin contador ni mensaje de vacía hasta la primera lectura |
| Identificadores de UI | `trash.card`, `trash.retentionButton`, `trash.retentionOption.<plazo>`, `trash.emptyButton`, `trash.action.restore`, `trash.action.delete`, `trash.banner` |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit. Los pasos 2 y 3 cambian protocolos y constructores: cada uno adapta también quien los usa, para que la app compile al final de cada commit.

### Paso 0 — Rama
- `feat/014-trash` desde `origin/main` (el PR #13 ya está fusionado).
- Commit de la spec, el plan y las tareas (`docs: add spec 014, plan and tasks`).

### Paso 1 — Data: esquema V3 (`feat(data)`)
- `NotesSchemaV3`, etapa de migración y alias (D-1). Va solo, sin cambiar el comportamiento.
- Pruebas: V2 → V3 y V1 → V3 con el mismo archivo abierto dos veces; se conservan contenido, imágenes del JSON, categoría, fijada, fecha y orden; `deletedAt` queda en `nil`.

### Paso 2 — Domain y Data: papelera (`feat(data)`)
- `AppError.notFound`, `TrashedNote`, `TrashRetention`, `NoteTrash`, repositorios y casos de uso nuevos (D-2 a D-9, D-12 a D-15).
- `PurgeUnusedNoteImagesUseCase` cuenta ya las imágenes de la papelera (D-16). Va **antes** de que eliminar use la papelera.
- Pruebas de `NoteTrash`: vencida justo antes y justo después; 0, 1 y N días; cambio de hora; reloj atrasado y adelantado; "Nunca"; orden.
- Pruebas de casos de uso: plazo ausente, ilegible y guardado; solo se borran las imágenes de las notas borradas; un fallo en la papelera impide limpiar imágenes.
- Pruebas de `Data`: `observeNotes` y `observeTrash` no se mezclan; mover una nota no guardada; `save` no la saca de la papelera; `deleteFromTrash` ignora una restaurada; `restore` de una inexistente; plazo con valor desconocido o de otro tipo.

### Paso 3 — Eliminar mueve a la papelera (`feat(domain)`, `feat(presentation)`)
- D-10, D-11 y D-17, con sus cambios en `AppContainer` y `NotesAppApp`. Se elimina `DeleteNoteImagesUseCase`.
- Pruebas: se adaptan las de eliminar, deshacer, aviso e imágenes. La que comprueba que ocultar el aviso borra las imágenes pasa a comprobar lo contrario.
- **No se publica por separado:** hasta el paso 6 las notas eliminadas no se ven ni se borran.

### Paso 4 — Presentation: pantalla "Papelera" (`feat(presentation)`)
- D-18 a D-24 y los textos nuevos en `Localizable.xcstrings`, insertando solo esas claves, con plurales.
- Previews en ambos temas: con notas de los ocho colores, imagen, tareas, sin título, plazo "Nunca", vacía, cargando, error, las dos hojas, aviso, alertas y texto grande.
- Pruebas del ViewModel: cada intent; cancelar no borra nada; cada fallo mantiene la nota o el plazo; plazo igual, más largo y más corto con y sin notas afectadas; la confirmación espera al cierre de la hoja; el paso de los minutos; cierre de la hoja si la nota desaparece; volver a suscribirse a `effects()`.
- Prueba de contraste del texto de los días sobre los ocho colores en ambos temas.

### Paso 5 — Presentation: fila en "Ajustes" (`feat(presentation)`)
- D-25, con previews de varias notas, una, vacía y desconocido.
- Pruebas del ViewModel: número, vacía, error y cambios mientras está abierta.

### Paso 6 — NotesApp (`feat(app)`)
- Destino `.trash`, casos de uso en `AppContainer`, borrado automático (D-26) y `-UITestingTrash` (D-27).

### Paso 7 — Pruebas de UI (`test(app)`)
`TrashUITests`:
- Eliminar una nota, verla en la papelera y restaurarla.
- Cancelar y confirmar "Eliminar definitivamente" y "Vaciar papelera".
- Descripción de la fila de "Ajustes" con varias notas, una y ninguna.
- Con `-UITestingTrash`: la vencida no aparece, otra dice "Se eliminará mañana", y acortar el plazo pide confirmación solo si afecta a alguna nota.
- La lista sigue en una columna con "Mis notas" en cuadrícula.

Se adaptan `NoteDeletionUITests` (texto del aviso) y las pruebas que esperan atenuada la fila "Papelera". Se ejecuta la suite de UI **completa**.

### Paso 8 — Cierre
- `test-runner` en verde y `architecture-reviewer` sin violaciones.
- Demo manual según la spec. La actualización se prueba instalando la versión de `main`, creando notas con imágenes e instalando encima la nueva.
- Anotar las specs 003, 005, 010, 011 y 012 donde esta las sustituye.
- Actualizar `MEMORY.md` y abrir el PR con `/create-pr`.

## Trazabilidad RF → prueba

| RF | Dónde se prueba |
|---|---|
| RF-1 a RF-7 | Unitarias de `DeleteNoteUseCase` y del repositorio + UI |
| RF-8 | Unitarias del repositorio + UI |
| RF-9 | Unitarias del ViewModel del editor (existentes) |
| RF-10 a RF-15 | Unitarias del ViewModel de "Mis notas" + UI |
| RF-16 a RF-21 | Unitarias del ViewModel de "Ajustes" + UI |
| RF-22, RF-24 | Previews + UI + demo |
| RF-23, RF-25, RF-58, RF-65 | Unitarias de `NoteTrash` y del ViewModel + UI |
| RF-26 a RF-28 | Unitarias del ViewModel + previews |
| RF-29 | Unitarias del repositorio + demo con imágenes |
| RF-30 a RF-47 | Unitarias del ViewModel + UI; los fallos, con fakes |
| RF-48 a RF-57 | Unitarias del ViewModel + UI |
| RF-59 | Unitarias de `SettingsRepositoryImpl` (otra instancia) + demo |
| RF-60 a RF-63 | Unitarias de casos de uso, repositorio y ViewModel |
| RF-64, RF-66 | Unitarias de `PurgeExpiredNotesUseCase` y `NoteTrashPurge` + demo |
| RF-67 a RF-71 | Unitarias de los textos + UI (etiquetas) + demo con VoiceOver |
| RF-72 | Previews con texto grande + demo |

## Riesgos y pendientes
- **Borrar imágenes de la papelera por error:** lo evita D-16, que se implementa antes de que eliminar use la papelera, con prueba propia y demo tras reiniciar la app.
- **Migración:** si el almacén no se pudiera abrir, la app muestra el error de carga actual; nunca se borra ni se recrea.
- **Nota ilegible:** hoy, una sola nota con datos corruptos hace fallar toda la lectura. La papelera hereda ese comportamiento, y mientras dure no se borra nada automáticamente. No se cambia en esta spec.
- **Volver a una versión anterior de la app:** no está previsto abrir el esquema V3 con una versión V2.
- **Adelantar el reloj del dispositivo** borra las notas que resulten vencidas (aceptado en la spec, CL-13).
- **Hoja y alerta seguidas (D-22):** se comprueba en el simulador al empezar el paso 4.
- **iPad:** sigue sin simulador; dos ventanas quedan cubiertas solo por pruebas unitarias.
