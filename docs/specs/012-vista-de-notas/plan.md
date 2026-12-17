# Plan 012 — Vista de notas: cuadrícula o lista

**Estado:** aprobado (2026-12-16), incluida la D-1.

Implementa la [spec 012](spec.md) (aprobada el 2026-12-16). Sigue `CLAUDE.md` y `.claude/rules/`. Toca cuatro módulos (todos salvo `Common`): `Domain` (`NotesViewMode` y sus casos de uso), `Data` (ajuste en `UserDefaults` y su observación), `Presentation` (selector y tarjeta de lista en "Mis notas", fila y hoja en "Ajustes") y `NotesApp` (composición). **No hay cambio de esquema de SwiftData** ni dependencias nuevas.

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Hoja de opciones compartida | Se extrae de `ThemeSheet` una vista genérica `SettingsOptionSheet<Option>` (título, opciones, elegida, nombre e identificador de cada opción). `ThemeSheet` y la nueva `NotesViewSheet` la usan | La spec pide que la hoja sea como la de "Tema". Copiarla dejaría dos versiones que pueden separarse. **Toca código de la spec 011**, sin cambiar su aspecto ni sus identificadores: lo cubren `ThemeUITests` y sus previews |
| D-2 | Modelo | `public enum NotesViewMode: String, CaseIterable, Sendable { case grid, list }` en `Domain/Settings/`. El orden de `allCases` es el de RF-1 y RF-9 | El `rawValue` es lo que se guarda; los nombres visibles viven en `Presentation` |
| D-3 | Repositorio | `SettingsRepository` gana `var notesViewMode: NotesViewMode? { get }`, `func setNotesViewMode(_:) throws(AppError)` y `func notesViewModeUpdates() -> AsyncStream<NotesViewMode>` | Es el patrón del tema. La regla de `CLAUDE.md` manda aquí a `SettingsRepository`: hay que avisar si no se guarda (RF-44) y tratar un valor ilegible (RF-42) |
| D-4 | Casos de uso | `GetNotesViewModeUseCase()` (el vigente; `.grid` si no hay o no se puede leer), `SetNotesViewModeUseCase(_:) throws(AppError)` y `ObserveNotesViewModeUseCase()` (emite el vigente y después cada cambio) | RF-41 y RF-42 son reglas de negocio y se prueban con un fake. No hace falta un `Resolve` como en el tema: "Cuadrícula" no se guarda hasta que el usuario elige |
| D-5 | `Data` | `SettingsKey.notesViewMode`. `SettingsRepositoryImpl` sigue el mismo orden que el tema: memoria, suscriptores, escritura y relectura; si no coincide, `AppError.storageUnavailable` | RF-43: la vista queda vigente aunque falle el guardado. Se repite el patrón del tema sin refactorizarlo: son pocas líneas y así no se toca código que ya funciona |
| D-6 | Estado de "Mis notas" | `NoteListState` gana `viewMode: NotesViewMode` e `isViewSaveErrorPresented: Bool`. El ViewModel lee la vista en su `init` con `GetNotesViewModeUseCase` y tiene `observeViewMode()`, que `NoteListRoute` lanza en su propio `.task` | Leerla en el `init` hace que la primera pantalla ya salga en la vista guardada (RF-40). El stream trae los cambios hechos en "Ajustes" y en otra ventana (RF-14, caso de iPad): al volver, el `.task` se relanza y recibe primero la vista vigente |
| D-7 | Intents de "Mis notas" | `.viewModeTapped(NotesViewMode)` y `.viewSaveErrorDismissed`. Con la misma vista no hace nada (RF-4). Con otra, cambia `state.viewMode` y la guarda; si falla, enciende la alerta. No toca `searchText`, `selectedCategory`, `notes` ni el aviso de "Deshacer" | RF-3, RF-33 a RF-38, RF-43 y RF-44 se prueban en el ViewModel. Sin condición sobre carga, error o lista vacía (RF-5) |
| D-8 | Selector | Vista propia `NotesViewSelector` (no `Picker` segmentado): dos botones con icono y nombre, fondo `Palette.surface` y la opción vigente en `Palette.accent` con texto `Palette.onCard`. Va entre los filtros y "Última edición". Rasgo `.isSelected` en la vigente y 44 pt de alto como mínimo | El control segmentado del sistema no admite icono y texto apilados ni los colores del Figma (55:880, 62:311) |
| D-9 | Colocación | La lista reutiliza `AlternatingColumnsLayout` con una columna; la cuadrícula sigue usando `GridColumns`. Solo cambia la vista de la tarjeta: `NoteCardView` o `NoteListCardView`. Se mantienen los identificadores `noteList.grid` y `noteList.card` | Con una columna, el diseño actual ya da una tarjeta por fila a todo el ancho (RF-16) en el mismo orden (RF-33). Las pruebas de UI existentes siguen encontrando las tarjetas |
| D-10 | Resumen de cuatro líneas | Un solo `Text` con `.lineLimit(4)`, para que el sistema ponga los puntos suspensivos (RF-18, RF-19). Su contenido lo compone `NoteSummary`, una función pura que recorre los bloques: los une con saltos de línea, salvo entre dos tareas seguidas, que separa con un hueco; quita las imágenes | Con un `Text` por bloque no se puede repartir un límite común de líneas. Al ser pura, se prueba sin pantalla (RF-20, RF-22, RF-29) |
| D-11 | Tarea que no cabe en la línea | Dentro de una tarea que cabe en una línea, los espacios pasan a ser de no separación (U+00A0): así el sistema solo puede cortar entre tareas y la pasa entera a la línea siguiente. Una tarea más ancha que la línea conserva sus espacios y empieza en línea nueva. Para saberlo, `NoteSummary` recibe el ancho disponible y una función de medir | RF-21 y el caso límite de la tarea larga, sin reescribir el cálculo de líneas del sistema. **Es lo menos seguro del plan: se comprueba primero (paso 1)**. **Comprobado el 2026-12-16:** funciona con texto normal y muy grande. Dos detalles: entre los caracteres donde el sistema podría cortar (signos, emojis, ideogramas) va además U+2060, y una línea vacía lleva U+200B, porque sin él no salen los puntos suspensivos si la cuarta línea está en blanco |
| D-12 | Tarjeta de lista | `NoteListCardView`: imagen, título con chincheta, resumen, y pie con etiqueta y fecha. Usa los mismos tipos de letra, colores y formato que `NoteCardView` (`attributedString`, `onFill`, `fill`) | RF-17, RF-31. `NoteCardView` no cambia (RF-15) |
| D-13 | Imagen | Primera imagen de `note.blocks`, con `NoteCardImageView`, que ya respeta las proporciones y muestra "Imagen no disponible". Gana un parámetro de esquinas con el valor actual por defecto | RF-27 a RF-30. La cuadrícula no cambia |
| D-14 | Pie | `ViewThatFits`: primero etiqueta y fecha en una línea, con la fecha a la derecha; si no caben, la fecha debajo. La etiqueta es una cápsula con borde y texto en `note.color.onFill` | RF-23 a RF-26. El gris secundario (`onFillSecondary`) da 2,76:1 sobre Rosa (plan 007), así que no cumple el 4,5:1 que pide la spec para la etiqueta |
| D-15 | VoiceOver en la tarjeta | `NoteCardAccessibility.label` gana un parámetro opcional con la categoría, que solo pasa la lista. Lee: título, "Fijada", categoría, contenido completo y fecha | RF-48, RF-49. Sale de la nota, no de lo que se ve, así que incluye lo recortado. En la cuadrícula la lectura no cambia |
| D-16 | Ajustes | `SettingsState` gana `notesViewMode` e `isNotesViewSheetPresented`; `SettingsSaveError`, el caso `.notesView`; `SettingsIntent`, `.notesViewRowTapped`, `.notesViewOptionTapped(_)` y `.notesViewSheetDismissed`. Misma lógica que el tema. La fila deja de ser `disabledRow` | RF-6 a RF-13 y RF-47. La alerta ya elige su texto según `saveError` |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Imagen en la tarjeta | Pegada a los bordes superior y laterales, recortada solo por las esquinas de la tarjeta. No hay marco de Figma con imagen en lista |
| Nombre de la opción vigente en la fila | Mismo color que el valor de la fila "Tema" |
| Animación al cambiar de vista | 0,2 s, como el aviso de "Deshacer". Con "Reducir movimiento", sin animación |
| Aviso de fallo en "Mis notas" | Alerta del sistema con "Aceptar", igual que en "Ajustes" |
| Identificadores de UI | `noteList.viewOption.grid`, `noteList.viewOption.list`, `noteList.card.category`, `settings.notesViewSheet`, `settings.notesViewOption.grid` y `settings.notesViewOption.list` |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- Hecho: `feat/012-notes-view` creada desde `origin/main` (con el PR #11 fusionado).
- La spec y el plan se commitean al aprobar las tareas (`docs: add spec 012, plan and tasks`).

### Paso 1 — Comprobación del resumen (sin commit)
Prototipo desechable en el simulador para confirmar D-10 y D-11:
- Cuatro líneas en total con texto y tareas mezclados, casilla incluida.
- Puntos suspensivos también cuando la cuarta línea acaba justo en un salto de línea.
- Una tarea que no cabe pasa entera a la línea siguiente, también si contiene guiones o barras.
- Con texto muy grande.

Si algo falla, te lo digo y cambio D-10 y D-11 antes de seguir. La alternativa es calcular las líneas con TextKit.

### Paso 2 — Domain (`feat(domain)`)
- `NotesViewMode`, lo nuevo de `SettingsRepository` y los tres casos de uso (D-2 a D-4).
- `FakeSettingsRepository` en `DomainTests/Support` y `PresentationTests/Support`.
- Pruebas: orden de `allCases`; `Get` con valor, sin valor y sin escribir nada; `Set` guarda y propaga `AppError`; `Observe` emite el vigente y cada cambio.

### Paso 3 — Data (`feat(data)`)
- Clave, lectura, escritura y observación (D-5).
- Pruebas: sin valor y valor desconocido ⇒ `nil`; persiste en otra instancia; dos suscriptores reciben el cambio; cancelar uno no corta al otro.

### Paso 4 — Presentation: tarjeta de lista (`feat(presentation)`)
- `NoteSummary` (D-10, D-11), `NoteListCardView` (D-12 a D-14) y la lectura de VoiceOver (D-15).
- Previews en ambos temas: texto largo, tareas, tarea larga, texto y tareas mezclados, una y varias imágenes, sin contenido, sin título, con y sin categoría, fijada, los ocho colores y texto grande.
- Pruebas: `NoteSummary` (todas las uniones entre bloques, líneas en blanco, sin imágenes, tarea que cabe y tarea más ancha), primera imagen de la nota, lectura de VoiceOver con y sin categoría y en la cuadrícula sin cambios, y contraste de la etiqueta sobre los ocho colores en ambos temas.

### Paso 5 — Presentation: "Mis notas" (`feat(presentation)`)
- Estado, intents, ViewModel y Route (D-6, D-7); selector (D-8) y colocación (D-9).
- Textos nuevos en `Localizable.xcstrings`: "Lista" y "No se pudo guardar la vista". Se insertan solo esas claves.
- Previews de `NoteListScreen` en lista y en cuadrícula con el selector, en ambos temas, vacía, sin resultados y con la alerta.
- Pruebas del ViewModel: empieza en la vista guardada; cambiar guarda; tocar la misma no guarda; se conservan filtro, texto buscado, resultados y orden; funciona sin notas, cargando y con error; el fallo mantiene la vista y enciende la alerta; un cambio por el stream la actualiza; volver a observar tras cancelar.

### Paso 6 — Presentation: Ajustes (`feat(presentation)`)
- `SettingsOptionSheet` y `NotesViewSheet` (D-1); estado, intents, ViewModel, Route y fila (D-16).
- Previews de la fila con cada vista, la hoja en ambos temas y la alerta.
- Pruebas del ViewModel: las mismas que las del tema, para la vista.

### Paso 7 — NotesApp (`feat(app)`)
- `AppContainer` crea los tres casos de uso y `NotesAppApp` los pasa a las dos rutas.

### Paso 8 — Pruebas de UI (`test(app)`)
`NotesViewUITests`:
- El selector empieza en "Cuadrícula"; tocar "Lista" la marca y pone las tarjetas a una por fila.
- Cambiar en "Ajustes" se ve al volver, y cambiar en "Mis notas" se ve en la fila.
- La hoja marca la vigente y se cierra al elegir, también si es la misma, y al deslizarla sin cambiar nada.
- Filtro y búsqueda se conservan al cambiar de vista.
- Una tarjeta de lista abre su nota.
- Con la lista vacía, el selector responde.

Se adapta la prueba de `NoteColorUITests` que espera atenuada la fila "Vista de notas". Se ejecuta la suite de UI **completa**: el selector baja la cuadrícula y eso ya ha roto pruebas que tocan tarjetas (`MEMORY.md`).

### Paso 9 — Cierre
- `test-runner` en verde y `architecture-reviewer` sin violaciones.
- Demo manual según los criterios de finalización de la spec.
- Actualizar `MEMORY.md` y abrir el PR con `/create-pr`.

## Trazabilidad RF → prueba

| RF | Dónde se prueba |
|---|---|
| RF-1, RF-2 | UI + preview del selector |
| RF-3 a RF-5 | Unitarias del ViewModel de "Mis notas" + UI |
| RF-6 a RF-14 | Unitarias del ViewModel de Ajustes + UI |
| RF-15 | Suite de UI existente + demo |
| RF-16, RF-32 | UI |
| RF-17, RF-26 a RF-28, RF-31 | Previews + demo comparada con Figma |
| RF-18, RF-19, RF-21 | Unitarias de `NoteSummary` (lo que compone) + previews y demo (el corte lo hace el sistema) |
| RF-20, RF-22, RF-29 | Unitarias de `NoteSummary` y de la primera imagen |
| RF-23 a RF-25 | Previews + demo |
| RF-30 | Preview con una imagen que no se puede cargar |
| RF-33 a RF-38 | Unitarias del ViewModel de "Mis notas" + UI |
| RF-39 a RF-42 | Unitarias de casos de uso y de `SettingsRepositoryImpl` + demo (reinicio) |
| RF-43, RF-44 | Unitarias de los dos ViewModels con un fake que falla + previews de la alerta |
| RF-45 a RF-47 | UI (etiqueta, valor y rasgo seleccionado) + demo con VoiceOver |
| RF-48, RF-49 | Unitarias de `NoteCardAccessibility` |
| RF-50 | Previews con texto grande + demo |

## Riesgos y pendientes
- **Resumen de cuatro líneas (D-10, D-11):** depende de cómo corta el texto el sistema. Se resuelve en el paso 1, antes de construir encima.
- **Volver de "Ajustes" (RF-14):** el cambio llega por un stream al reaparecer "Mis notas". Si en la transición se llega a ver un instante la vista anterior, se lee también la vista vigente al aparecer la pantalla.
- **Fotos verticales (RF-28):** aprobado que se vean enteras. En iPad y en el Duo desplegado una sola puede ocupar más de una pantalla; se revisa en la demo.
- **Pruebas de UI intermitentes:** cuatro fallaron en la última pasada completa y pasaron al repetirlas (PR #11). Cualquier fallo se repite solo y se compara con `main` antes de darlo por intermitente.
- **Fallo de `UserDefaults` difícil de provocar:** el camino de error solo se prueba con fakes.
- **iPad:** sigue sin simulador; las dos ventanas y el ancho completo quedan sin prueba.
