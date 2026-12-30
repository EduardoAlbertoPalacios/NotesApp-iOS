# Plan 016 — Guardado automático activable

**Estado:** aprobado (2026-12-29), con el cambio de RF-44.

Implementa la [spec 016](spec.md) (aprobada el 2026-12-29). Sigue `CLAUDE.md` y `.claude/rules/`. Toca `Domain` (ajuste, reglas de cambios y borradores), `Data` (ajuste y archivo de borradores), `Presentation` (editor y "Ajustes") y `NotesApp` (composición y recuperación). **No cambia el esquema de SwiftData.** Sin dependencias, módulos ni targets nuevos.

## Cambio en la spec: RF-44

La spec pedía recuperar los cambios si iOS cierra la app (RF-42) y descartarlos si la cierra el usuario desde la multitarea (RF-44). Se comprobó con una app mínima, en un simulador `iPhone Duo` con iOS 27.1, abriéndola después desde su icono:

| Cómo se cerró | Veces | iOS restauró el estado (`@SceneStorage`) |
|---|---|---|
| La app se cierra de golpe en segundo plano, sin aviso, como cuando iOS libera memoria | 3 | 3 |
| El usuario la desliza en la multitarea | 3 | 3 |

En ninguno de los cierres desde la multitarea se recibió `applicationWillTerminate` ni `didDiscardSceneSessions`. Por tanto, no se ha encontrado ninguna señal fiable para cumplir RF-42 y RF-44 a la vez. No se probó en un iPhone real, donde podría ser distinto; aun así, un requisito que puede perder trabajo no debería depender de ello.

**Decidido con el usuario (2026-12-29):** recuperar los cambios siempre, sin importar quién cerró la app. La spec ya lo recoge:
- **RF-42** vale para cualquier cierre en segundo plano.
- **RF-44** pide ahora recuperarlos también tras cerrar la app desde la multitarea. Para descartarlos queda "Descartar" en el diálogo (RF-28).
- **"Fuera de alcance"** deja de incluir el cierre desde la multitarea y el reinicio del dispositivo. Sigue fuera un cierre inesperado con la app en pantalla.
- **"Diferencias con la versión Android"** recoge esta diferencia.

## Decisiones técnicas

### Ajuste

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Repositorio | `SettingsRepository` gana `isAutosaveEnabled: Bool?`, `setAutosaveEnabled(_:) throws(AppError)` y `autosaveUpdates()`, con el mismo patrón que el tema y la vista: primero en memoria, luego se escribe y se relee | RF-4 y RF-7. `nil` si falta o tiene otro tipo |
| D-2 | Casos de uso | `GetAutosaveUseCase` (`nil` ⇒ activado), `SetAutosaveUseCase` y `ObserveAutosaveUseCase` | RF-5 y RF-6. Observar mantiene la fila al día con dos ventanas en iPad (RF-2) |
| D-3 | Fila | Botón a todo el ancho con el interruptor dibujado, sin toques propios. Para VoiceOver es un solo elemento, con el rasgo de interruptor y el valor "Activado" o "Desactivado" | RF-3 y RF-46: un `Toggle` normal solo responde en el interruptor, no en toda la fila |
| D-4 | Fallo | Caso nuevo `SettingsSaveError.autosave`, en la alerta que ya usan los demás ajustes | RF-8 |

### Editor

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-5 | Modo | El ViewModel lee el ajuste al crearse y lo conserva hasta cerrarse. Una nota recuperada se abre siempre en modo manual | RF-9, RF-43 y CL-23 |
| D-6 | Qué es un cambio | Regla pura en `Domain`, `NoteDraft.hasChanges(from: Note?)`: compara los valores ya limpios y normalizados. `SaveNoteUseCase` usa la misma | CL-2 y CL-3 salen solos. Sin normalizar, una nota guardada con dos bloques de texto seguidos parecería modificada al abrirla |
| D-7 | Estado | `NoteEditorState` gana `isManualSave`, `canSave` (hay cambios, la nota no está vacía y no se está guardando) y `NoteEditorSaveStatus.unsaved`. En modo manual se recalcula en cada cambio y no se programa ningún guardado | RF-12 a RF-17 y CL-13. Tras un fallo, su mensaje sustituye a "Cambios sin guardar" hasta que un guardado funcione o ya no queden cambios |
| D-8 | Salir | Diálogo propio (`leaveDialog`, con o sin "Guardar"), distinto del de "No se pudieron guardar los cambios", que sigue solo en modo automático. Si falla el guardado del diálogo, se ve el mensaje del editor y no otra alerta | RF-23 a RF-33 y RF-40. SwiftUI descarta una alerta presentada mientras se cierra otra (plan 014, D-23) |

**Eliminar (RF-34 a RF-37):** `DeleteNoteUseCase` no cambia. En modo manual, si la nota ya se guardó, el ViewModel le pasa la última versión guardada como nota existente; si no, lo que se ve. Así se cubre también CL-14 con una nota creada en la misma sesión, que hoy se borraría sin pasar por la papelera.

**Imágenes (RF-29):** quitar una imagen en el editor no borra su archivo, así que descartar no necesita nada más. Las añadidas y descartadas las recoge la limpieza de imágenes sin nota.

### Recuperación

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-9 | Dónde | Un archivo JSON por nota en `Application Support/NoteDrafts`, escrito de forma atómica y excluido de la copia de seguridad. `NoteDraftFileStore` (`Data`) implementa `NoteDraftRepository` (`Domain`) y reutiliza la codificación de bloques de las notas | No cambia el esquema ni mezcla cambios sin guardar con las notas guardadas (RF-12, CL-22). `@SceneStorage` no está pensado para contenido grande |
| D-10 | Cuándo se escribe | Al dejar de estar activa la app, si hay cambios sin guardar; si no los hay, se borra el archivo | RF-42. Hay tiempo antes de que iOS suspenda la app |
| D-11 | Cuándo se borra | Tras guardar, descartar o eliminar | RF-45. Si el borrado falla tras guardar, al abrir la app se ve que no hay cambios y se borra entonces |
| D-12 | Recuperar | `RecoverNoteDraftUseCase` lee el archivo más reciente y lo compara con la nota guardada ahora: sin cambios, lo borra; con cambios, devuelve el borrador y esa nota. Si la nota ya no está en "Mis notas", el borrador se abre como nota nueva | RF-42, RF-43. No se pierde lo escrito ni se guarda dentro de la papelera sin que se vea |
| D-13 | Quién lo abre | `NoteDraftRecovery`, `@MainActor`, creado por `AppContainer`: una vez por proceso, en la primera ventana y solo si no hay otra pantalla abierta. Destino nuevo `NotesDestination.recoveredNote` y caso nuevo en `NoteEditorTarget` | Dos ventanas no abren el mismo borrador |
| D-14 | Archivo ilegible | Se borra y la app se abre en "Mis notas" | CL-21 |
| D-15 | Limpieza de imágenes | `PurgeUnusedNoteImagesUseCase` cuenta también las imágenes de los borradores, leídos antes que las notas; si no puede leerlos, no borra nada. **Es el punto más delicado:** sin esto, el arranque borraría las imágenes de los cambios recuperados | CL-20 |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Botón "Guardar" | Mismo color y altura que los iconos, en seminegrita; deshabilitado, atenuado. Con texto muy grande se queda en una línea y se reduce lo justo para no tapar los demás (RF-49) |
| Orden del diálogo | "Guardar", "Descartar" (en rojo, destructivo) y "Cancelar" |
| "Cambios sin guardar" | Mismo estilo que "Todos los cambios guardados", sin la marca de verificación |
| Al abrir con cambios recuperados | Se entra directamente en el editor, sin animación ni aviso; se ve "Cambios sin guardar" |
| Identificadores de UI | `noteEditor.saveButton`, `noteEditor.unsavedStatus`, `noteEditor.leave.save`, `noteEditor.leave.discard`, `noteEditor.leave.cancel` |
| Pruebas de UI | Con `-UITesting`: `-UITestingManualSave` arranca con el ajuste desactivado y `-UITestingRecoveredDraft`, con un borrador pendiente |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- `feat/016-autosave-setting` desde `origin/main` (creada, con el PR #15 ya fusionado).
- Commit de la spec, el plan y las tareas (`docs: add spec 016, plan and tasks`).

### Paso 1 — Domain y Data: ajuste (`feat(data)`)
- D-1 y D-2.
- Pruebas: sin valor, valor de otro tipo, guardado leído por otra instancia, fallo al escribir y suscriptores.

### Paso 2 — Domain: qué es un cambio (`feat(domain)`)
- D-6.
- Pruebas: cada campo de RF-13; volver al valor original; espacios al final; bloques sin normalizar; nota nueva vacía, con texto y solo con imágenes; nota vaciada. Las de `SaveNoteUseCase` siguen en verde sin cambios.

### Paso 3 — Presentation: editor en modo manual (`feat(presentation)`)
- D-5, D-7 y D-8, y eliminar. El ajuste aún no se puede cambiar desde la app.
- Previews en ambos temas y sobre los ocho colores: sin cambios, con cambios, guardando, fallo, los dos diálogos y texto grande.
- Pruebas del ViewModel: nada se guarda al pasar el tiempo (`ManualClock`); cada camino de salida; fallos; escribir mientras se guarda; doble toque; historial de deshacer; eliminar en los tres casos; y que el modo automático no cambia.
- Prueba de contraste del botón y del estado sobre los ocho colores.

### Paso 4 — Presentation y NotesApp: fila en "Ajustes" (`feat(app)`)
- D-3, D-4 y casos de uso en `AppContainer`, con `-UITestingManualSave`.
- **No se publica por separado:** hasta el paso 5 los cambios no se recuperan.

### Paso 5 — Recuperación (`feat(data)`, `feat(app)`)
- D-9 a D-15 y `-UITestingRecoveredDraft`.
- D-15 va en el mismo commit que la escritura de borradores, nunca después.
- Pruebas de `Data`: ida y vuelta con formato, tareas e imágenes; varios archivos; archivo dañado; carpeta inexistente.
- Pruebas de `Domain`: nota igual, distinta, nueva y ausente; las imágenes de un borrador no se borran; un fallo de lectura impide limpiar.
- Pruebas de `Presentation`: cuándo se escribe y se borra, una sola recuperación por proceso.

### Paso 6 — Pruebas de UI (`test(app)`)
`NoteManualSaveUITests`:
- Desactivar y activar desde la fila; el editor muestra o no "Guardar".
- Guardar con el botón y volver sin diálogo.
- "Guardar", "Descartar" y "Cancelar" en el diálogo; nota vaciada, sin "Guardar"; nota nueva vacía, sin diálogo.
- Eliminar con cambios y "Deshacer".
- Abrir con un borrador pendiente; fallo al guardar.

Se adaptan las pruebas que esperan atenuada la fila y se ejecuta la suite de UI **completa**.

### Paso 7 — Cierre
- `test-runner` en verde y `architecture-reviewer` sin violaciones.
- Medir que recalcular los cambios al escribir no se nota en una nota larga (10 000 caracteres y 20 imágenes).
- Demo manual según la spec, con cierre desde la multitarea y cierre forzado.
- Anotar las specs 002, 003, 005, 011, 012, 013, 014 y 015 donde esta las sustituye.
- Actualizar `MEMORY.md` y abrir el PR con `/create-pr`.

## Trazabilidad RF → prueba

| RF | Dónde se prueba |
|---|---|
| RF-1 a RF-3 | Unitarias del ViewModel de "Ajustes" + UI |
| RF-4 a RF-8 | Unitarias del repositorio, de los casos de uso y del ViewModel + demo |
| RF-9 a RF-11 | Unitarias del ViewModel del editor + UI |
| RF-12, RF-13 | Unitarias de `NoteDraft.hasChanges` y del ViewModel |
| RF-14 a RF-22 | Unitarias del ViewModel + previews + UI |
| RF-23 a RF-33 | Unitarias del ViewModel + UI |
| RF-34 a RF-37 | Unitarias del ViewModel + UI |
| RF-38 a RF-40 | Unitarias del ViewModel + UI |
| RF-41 | Unitarias del ViewModel + demo |
| RF-42 a RF-45 | Unitarias de `Domain`, `Data` y `Presentation` + UI + demo |
| RF-46 a RF-48 | Unitarias (textos y efectos) + UI (etiquetas) + demo con VoiceOver |
| RF-49 | Previews con texto grande + demo |

## Riesgos y pendientes
- **Borrar imágenes de cambios recuperados:** lo evita D-15, con prueba propia y demo.
- **Cambiar el guardado automático sin querer:** el editor comparte código entre los dos modos. Las pruebas actuales del editor no se modifican, salvo para crear el ViewModel.
- **La app se cierra antes de escribir el borrador:** poco probable, porque se escribe al dejar de estar activa, pero no se puede descartar.
- **Cierre inesperado tras volver del segundo plano:** se recuperaría el último borrador escrito, no lo tecleado después. La spec lo deja fuera.
- **iPad con dos ventanas:** sin simulador. Si hay varios borradores, se abre el más reciente y los demás en aperturas posteriores. Un borrador de una nota eliminada en la otra ventana podría perder sus imágenes si se vacía la papelera.
- **Buscador de "Mis notas":** la spec 004 (RF-31) también da por hecho que iOS descarta el texto si el usuario cierra la app, y la prueba anterior indica que no siempre es así. No se cambia aquí.
