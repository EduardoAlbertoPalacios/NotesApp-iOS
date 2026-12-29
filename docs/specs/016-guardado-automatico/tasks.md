# Tareas 016 — Guardado automático activable

**Estado:** aprobadas (2026-12-29).

Desglose del [plan 016](plan.md) (aprobado el 2026-12-29). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** el criterio que se comprueba antes de marcar la tarea. Si no se indica, basta con que el proyecto compile.
- **Simuladores:** mientras uses `iPhone Duo`, las pruebas van en uno temporal, que se borra al cerrar. Nunca más de dos a la vez.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-12-29) | Afecta |
|---|---|---|---|
| Spec | La app se cierra con cambios sin guardar | Se recuperan siempre, también si la cierra el usuario desde la multitarea | T-15 a T-20 |
| Spec | Eliminar con cambios sin guardar | A la papelera va la última versión guardada; si nunca se guardó, lo que se ve | T-08 |
| Spec | Nota vacía | No se puede guardar; el diálogo solo ofrece "Descartar" y "Cancelar" | T-06, T-07 |
| Spec | Botón "Guardar" | Texto, a la izquierda de Fijar | T-09 |
| D-5 | Cambiar el ajuste con una nota abierta | La nota conserva el modo con el que se abrió | T-06 |
| D-9 | Dónde se guardan los cambios pendientes | En un archivo aparte por nota; el esquema de SwiftData no cambia | T-16 |

---

## Paso 0 — Preparación

- [x] **T-00 · Rama** — *yo*
  `feat/016-autosave-setting` creada desde `origin/main` (incluye el PR #15).
- [x] **T-01 · Documentos** — *yo* · depende de tu aprobación de estas tareas
  Commit `docs: add spec 016, plan and tasks`.
  **Hecho cuando:** el commit solo contiene los tres documentos.

## Paso 1 — Domain y Data: ajuste (`feat(data)`)

- [x] **T-02 · Ajuste** — *yo* · depende de T-01 · RF-2, RF-4 a RF-7 · D-1, D-2
  `isAutosaveEnabled`, `setAutosaveEnabled(_:)` y `autosaveUpdates()` en `SettingsRepository` y su implementación; `GetAutosaveUseCase`, `SetAutosaveUseCase` y `ObserveAutosaveUseCase`.
- [x] **T-03 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-02
  - Fakes de `SettingsRepository` de los targets de prueba adaptados al protocolo nuevo.
  - Repositorio: sin valor, valor de otro tipo, leído por otra instancia, fallo al escribir (sigue vigente en la sesión) y suscriptores.
  - Casos de uso: sin valor e ilegible ⇒ activado.

  **Hecho cuando:** los tres targets en verde y commit `feat(data): store autosave setting`.

## Paso 2 — Domain: qué es un cambio (`feat(domain)`)

- [x] **T-04 · Regla de cambios** — *yo* · depende de T-03 · RF-13, RF-15, CL-2 a CL-5 · D-6
  `NoteDraft.hasChanges(from:)`, con valores limpios y normalizados. `SaveNoteUseCase` usa la misma regla.
- [x] **T-05 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-04
  - Cada campo de RF-13 por separado, y volver al valor original.
  - Espacios al final, línea vacía final del editor y nota guardada con bloques de texto seguidos: sin cambios.
  - Nota nueva vacía, vacía con color y categoría, con texto y solo con imágenes; nota existente vaciada.

  **Hecho cuando:** `DomainTests` en verde, con las pruebas existentes de `SaveNoteUseCase` sin modificar, y commit `feat(domain): detect unsaved note changes`.

## Paso 3 — Presentation: editor en modo manual (`feat(presentation)`)

- [x] **T-06 · ViewModel: estado y guardar** — *yo* · depende de T-05 · RF-9 a RF-22, RF-38, RF-39, RF-48, CL-6 a CL-8, CL-11 a CL-13, CL-23 · D-5, D-7
  Modo leído al abrir, `isManualSave`, `canSave`, estado `unsaved`, intent de guardar y anuncio del resultado. En modo manual no se programa ningún guardado.
- [x] **T-07 · ViewModel: salir** — *yo* · depende de T-06 · RF-23 a RF-33, RF-40 · D-8
  Diálogo con y sin "Guardar", y sus tres respuestas.
- [x] **T-08 · ViewModel: eliminar** — *yo* · depende de T-07 · RF-34 a RF-37, CL-14 a CL-16
  Pasa a `DeleteNoteUseCase` la última versión guardada o, si no hay, lo que se ve.
- [x] **T-09 · Pantalla** — *yo* · depende de T-08 · RF-14 a RF-17, RF-23 a RF-25, RF-47, RF-49
  Botón "Guardar", "Cambios sin guardar", diálogo, textos en `Localizable.xcstrings` (solo claves nuevas) e identificadores. Previews en ambos temas: sin cambios, con cambios, guardando, fallo, los dos diálogos, los ocho colores y texto grande.
- [x] **T-10 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-09
  - Con `ManualClock`: en modo manual pasa el tiempo y no se guarda nada; en modo automático todo sigue igual.
  - `canSave` y el estado en cada caso: deshacer hasta lo guardado, fijar y desfijar, nota vaciada, nota creada en la sesión y vaciada.
  - Guardar: doble toque, escribir mientras se guarda, fallo y reintento, fecha de edición, historial de deshacer.
  - Salir: sin cambios, nueva vacía, "Guardar" con éxito y con fallo, "Descartar" y "Cancelar".
  - Eliminar: ya guardada, nunca guardada, creada en la sesión y vaciada, y fallo.
  - Descartar conserva una imagen quitada; volver a suscribirse a `effects()`.
  - Contraste del botón y del estado sobre los ocho colores, en ambos temas.

  **Hecho cuando:** `PresentationTests` en verde, la app compila y commit `feat(presentation): add manual save to note editor`.

## Paso 4 — Fila en "Ajustes" (`feat(app)`)

- [x] **T-11 · ViewModel de "Ajustes"** — *yo* · depende de T-10 · RF-2 a RF-4, RF-7, RF-8 · D-4
  Estado del interruptor, intent, observación y alerta de fallo.
- [x] **T-12 · Fila** — *yo* · depende de T-11 · RF-1 a RF-3, RF-46 · D-3
  Toda la fila responde al toque y VoiceOver la lee como un solo interruptor. Previews activado, desactivado y con la alerta.
- [x] **T-13 · Composición** — *yo* · depende de T-12
  Casos de uso en `AppContainer`, `NotesAppApp` y el argumento `-UITestingManualSave`.
- [x] **T-14 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-13
  ViewModel: activar, desactivar, cambio desde otra ventana y fallo (sigue vigente y avisa).
  **Hecho cuando:** los tres targets en verde, la app compila y commit `feat(app): enable autosave setting row`.

## Paso 5 — Recuperar los cambios (`feat(app)`)

Un solo commit al final del paso: los borradores no se escriben nunca sin que la limpieza de imágenes los tenga en cuenta (T-17).

- [x] **T-15 · Contrato y regla de recuperación** — *yo* · depende de T-14 · RF-42 a RF-45, CL-19, CL-21 · D-11, D-12, D-14
  `NoteDraftRepository`, casos de uso para conservar y borrar un borrador, y `RecoverNoteDraftUseCase`.
- [x] **T-16 · Archivo de borradores** — *yo* · depende de T-15 · RF-42, CL-20 · D-9, D-14
  `NoteDraftFileStore` y su factoría en `DataAssembly`.
- [x] **T-17 · Limpieza de imágenes** — *yo* · depende de T-16 · CL-20 · D-15
  `PurgeUnusedNoteImagesUseCase` cuenta las imágenes de los borradores; sin poder leerlos, no borra nada.
- [x] **T-18 · Editor** — *yo* · depende de T-17 · RF-41 a RF-43, RF-45, CL-17, CL-18 · D-10, D-11
  Escribe el borrador al dejar de estar activa la app y lo borra al guardar, descartar o eliminar. Abre una nota recuperada en modo manual.
- [x] **T-19 · Apertura** — *yo* · depende de T-18 · RF-42, RF-44 · D-13
  `NoteDraftRecovery`, destino nuevo, `AppContainer`, `NotesAppApp` y el argumento `-UITestingRecoveredDraft`.
- [x] **T-20 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-19
  - Archivo: ida y vuelta con formato, tareas e imágenes; varios borradores; archivo dañado; carpeta inexistente; borrar uno que no existe.
  - Recuperar: nota igual (se borra el borrador), distinta, nueva y que ya no está en "Mis notas"; el más reciente primero.
  - Limpieza: no borra las imágenes de un borrador; un fallo de lectura la detiene; un borrador dañado no la bloquea.
  - Editor: cuándo escribe y cuándo borra; sin cambios no escribe; en modo automático, nunca.
  - Una sola recuperación por proceso, y ninguna si ya hay otra pantalla abierta.

  **Hecho cuando:** los tres targets en verde, la app compila y commit `feat(app): recover unsaved note changes`.

## Paso 6 — Pruebas de UI (`test(app)`)

- [x] **T-21 · `NoteManualSaveUITests`** — *test-writer* · depende de T-20
  - Desactivar y activar desde la fila; "Guardar" aparece o no en el editor.
  - Guardar con el botón y volver sin diálogo; "Guardar", "Descartar" y "Cancelar" en el diálogo.
  - Nota vaciada, sin "Guardar" en el diálogo; nota nueva vacía, sin diálogo.
  - Eliminar con cambios y "Deshacer".
  - Abrir con un borrador pendiente; fallo al guardar.
- [x] **T-22 · Adaptar las existentes** [P] — *test-writer* · depende de T-20
  Las que esperan atenuada la fila "Guardado automático".
- [x] **T-23 · Suite completa** — *test-runner* · depende de T-21 y T-22
  Con el simulador plegado. Una prueba que falle se repite sola y se compara con `main` antes de darla por ajena. Las 3 de `NoteSearchUITests` se arreglan en `fix/search-ui-tests`; si esa rama ya está en `main`, se incorpora antes.
  **Hecho cuando:** suite en verde, salvo las intermitentes ya conocidas, y commit `test(app): cover manual save flows`.

## Paso 7 — Cierre

- [x] **T-24 · Rendimiento y arquitectura** — *yo* + *architecture-reviewer* · depende de T-23
  Medir lo que tarda en recalcular los cambios al escribir, en una nota de 10 000 caracteres y 20 imágenes: menos de 16 ms por pulsación. El revisor responde "Sin violaciones de arquitectura".
- [ ] **T-25 · Demo manual** — *tú* (con *yo*) · depende de T-24
  Según los criterios de finalización de la spec. Lo más importante: cerrar la app desde la multitarea con cambios e imágenes nuevas, volver a abrirla y comprobar que siguen ahí.
- [ ] **T-26 · Specs anteriores** — *yo* · depende de T-25
  Anotar las specs 002, 003, 005, 011, 012, 013, 014 y 015 donde esta las sustituye. Commit `docs: note autosave changes in earlier specs`.
- [ ] **T-27 · Memoria y PR** — *yo* · depende de T-26
  Actualizar `MEMORY.md` y abrir el PR hacia `main` con `/create-pr`, cuando lo pidas.

## Cobertura de RF

| RF | Implementación | Prueba |
|---|---|---|
| RF-1 a RF-3 | T-11, T-12 | T-14, T-21 |
| RF-4 a RF-8 | T-02, T-11 | T-03, T-14, T-25 |
| RF-9 a RF-11 | T-06 | T-10, T-21 |
| RF-12 a RF-22 | T-04, T-06, T-09 | T-05, T-10, T-21 |
| RF-23 a RF-33 | T-07, T-09 | T-10, T-21 |
| RF-34 a RF-37 | T-08 | T-10, T-21 |
| RF-38 a RF-40 | T-06, T-07 | T-10, T-21 |
| RF-41 | T-18 | T-20, T-25 |
| RF-42 a RF-45 | T-15 a T-19 | T-20, T-21, T-25 |
| RF-46 | T-12 | T-21, T-25 |
| RF-47, RF-48 | T-06, T-09 | T-10, T-21, T-25 |
| RF-49 | T-09 | Previews, T-25 |
