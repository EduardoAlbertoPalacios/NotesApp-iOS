# Plan 005 — Color de las notas y color predeterminado

Implementa la [spec 005](spec.md) (aprobada el 2026-11-30). Sigue `CLAUDE.md` y `.claude/rules/`. Toca cuatro módulos (todos salvo `Common`): `Domain` (paleta, color en el borrador, casos de uso del predeterminado), `Data` (ajuste en `UserDefaults`), `Presentation` (Ajustes, hoja de color, editor, tarjetas) y `NotesApp` (navegación y composición). **No hay cambio de esquema de SwiftData** (ver D-2).

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Paleta | `NoteColor` gana dos casos: `plain` ("Sin color", `rawValue` `"plain"`) y `sand` ("Arena", `"sand"`). Se reordenan los casos para que `allCases` siga el orden de RF-17: `plain, aqua, pink, yellow, lavender, mint, peach, sand`. **No se renombran** los casos existentes (`aqua` sigue siendo `aqua`) | RF-17, RF-19, RF-20. Los `rawValue` ya están guardados en el almacén; renombrarlos obligaría a migrar datos sin beneficio. Los nombres visibles ("Cielo", "Vainilla"…) viven en `Presentation` |
| D-2 | Esquema | Sin `NotesSchemaV3`. El color se guarda como `String` (`colorRawValue`), y los valores nuevos caben en la misma columna | `CLAUDE.md` exige un esquema nuevo por cada cambio en un `@Model`, y aquí el `@Model` no cambia. Las notas guardadas con `"aqua"`, `"yellow"`… se siguen leyendo igual (RF-19, RF-20) |
| D-3 | Color en el borrador | `NoteDraft` gana `color: NoteColor`. `NoteDraft(editing:)` copia el de la nota | El color pasa a ser algo que el usuario edita, como la categoría |
| D-4 | Guardado | `SaveNoteUseCase` usa `draft.color` (desaparece `newNoteColor`) y cuenta el color al decidir si hay cambios: con el mismo color no se toca la fecha; con otro, sí | RF-46, RF-47, RF-49. Una nota nueva vacía con color se sigue descartando (RF-52), porque la regla de vacía solo mira título y contenido. `DeleteNoteUseCase` usa `draft.color` en lugar de `newNoteColor` para la copia de "Deshacer" de una nota nueva sin guardar |
| D-5 | Predeterminado en `Domain` | `SettingsRepository` gana `var defaultNoteColor: NoteColor? { get }` (`nil` si no hay valor o no se puede leer) y `func setDefaultNoteColor(_:) throws(AppError)`. Dos casos de uso: `GetDefaultNoteColorUseCase` (síncrono, devuelve el guardado o `NoteColor.aqua`, la constante `fallback`) y `SetDefaultNoteColorUseCase` (`throws(AppError)`) | RF-54 a RF-57. La regla "Cielo si no hay o no se puede leer" es de negocio y queda en `Domain`, probada con un fake. Es síncrono porque `UserDefaults` lo es, igual que `hasSeededSampleNotes`; así el editor tiene el color desde el primer fotograma (RF-25) |
| D-6 | Predeterminado en `Data` | `SettingsKey.defaultNoteColor`. `SettingsRepositoryImpl` guarda el `rawValue`; un valor desconocido se lee como `nil`. Al escribir, primero fija el valor en memoria (`Mutex<NoteColor?>` de `Synchronization`) y después lo persiste; comprueba la escritura releyendo la clave y, si no coincide, lanza `AppError.storageUnavailable`. La lectura devuelve antes el valor en memoria | RF-57 (ilegible ⇒ `nil` ⇒ Cielo). RF-58: si persistir falla, el color sigue vigente hasta cerrar la app porque vive en memoria. El repositorio sigue siendo `Sendable` sin `@unchecked`: `Mutex` es `Sendable` y `defaults` ya está justificado con `nonisolated(unsafe)` |
| D-7 | Color de una nota nueva | El editor recibe `GetDefaultNoteColorUseCase` y, con `.newNote`, inicia el estado con ese color | RF-50. No se añade el color a `NotesDestination.newNote`: la lista no necesita conocer el predeterminado |
| D-8 | Hoja de color (componente) | Una sola vista sin estado, `NoteColorSheet` en `Presentation/Notes/Color/`, que recibe título, descripción, título de la vista previa, color elegido y callbacks (`onSelect`, `onApply`, `onClose`). La usan Ajustes y el editor | RF-33 a RF-41: el mismo comportamiento y diseño en las dos hojas. Solo cambian los textos (RF-22, RF-24, RF-28, RF-30, RF-31) |
| D-9 | Estado de la hoja | Cada pantalla guarda en su `State` `colorSheet: NoteColorSheetState?` (`nil` = cerrada; si está abierta, lleva el color `selected`). Intents comunes en cada feature: `.colorButtonTapped` / `.defaultColorRowTapped`, `.colorOptionTapped(NoteColor)`, `.applyColorTapped` y `.colorSheetDismissed` | La selección provisional es estado de pantalla, no de la vista: así RF-38 (no aplicar hasta pulsar) y RF-41 (al reabrir se marca el vigente) se prueban en el ViewModel. La hoja se presenta con `.sheet(isPresented:)` ligado a `colorSheet != nil`; cerrarla por cualquier vía (la X, deslizar o tocar fuera) envía `.colorSheetDismissed` (RF-40) |
| D-10 | Aplicar en el editor | `.applyColorTapped` con el mismo color solo cierra la hoja. Con otro color, cambia `state.color` y llama a `contentChanged()`: guardado automático tras 1 s, como cualquier cambio | RF-43, RF-45, RF-49. La fecha se actualiza al guardar (RF-46, D-4) |
| D-11 | Pantalla de Ajustes | Feature nueva `Presentation/Settings/` con `SettingsState`, `SettingsIntent`, `SettingsEffect` (`.close`), `SettingsViewModel` (depende de `GetDefaultNoteColorUseCase` y `SetDefaultNoteColorUseCase`), `SettingsRoute`, `SettingsScreen`, `SettingsAccessibilityID` y `SettingsStrings` | La estructura MVI de `CLAUDE.md`. Navegación: `NotesDestination.settings`. El botón de ajustes de "Mis notas" envía `.settingsTapped` y emite `.open(.settings)`, el mismo camino que usa "Nueva nota" |
| D-12 | Fallo al guardar el predeterminado | `SettingsViewModel` pone `state.defaultColor` al color aplicado aunque falle (en memoria sigue vigente, D-6) y activa `state.isSaveErrorPresented`. La pantalla muestra una alerta "No se pudo guardar el color predeterminado" con "Aceptar" | RF-58, RF-59. Va en el estado y no como efecto: si el usuario sale mientras tanto, la alerta no se pierde a medias |
| D-13 | Filas atenuadas | Filas con `.disabled(true)`. "Tema" lee `@Environment(\.colorScheme)` en la vista para mostrar "Claro" u "Oscuro". "Vista de notas" y el interruptor son fijos. "Papelera", sin valor | RF-11 a RF-15. Es un dato visual, no de negocio: está bien en la vista. `.disabled` hace que VoiceOver diga "atenuado" (RF-64) |
| D-14 | Versión de la app | `AppContainer` lee `CFBundleShortVersionString` de `Bundle.main` y se la pasa a `SettingsRoute` como `appVersion: String` | RF-8. `Presentation` no lee `Bundle.main`, así que la versión se puede fijar en previews y pruebas |
| D-15 | Nombres y tonos | `NoteColor+Text.swift` en `Presentation` con `localizedName` ("Sin color", "Cielo", "Rosa", "Vainilla", "Lavanda", "Menta", "Melocotón", "Arena"). Dos colores nuevos en `Colors.xcassets`: `NoteSand` (igual en claro y oscuro) y `NotePlain` (gris claro / gris oscuro), con los valores exactos que se lean del Figma (`get_design_context` sobre el selector 40:1162 y 4:1748) | RF-18, RF-21. Los demás colores ya coinciden con el Figma |
| D-16 | Texto sobre la tarjeta | `NoteColor` gana en `Presentation` `onFill` y `onFillSecondary`: `Palette.textPrimary`/`textSecondary` para `plain` (cambian con el modo) y `Palette.onCard`/`onCardSecondary` para el resto. `NoteCardView` y la vista previa de la hoja los usan | Con `plain` en modo oscuro, el texto oscuro fijo actual no se leería sobre el gris oscuro |
| D-17 | Botón de color del editor | El botón existente (`NoteEditorAccessibilityID.colorButton`) dibuja un círculo con `state.color.fill`; con `plain`, el mismo círculo tachado que la opción "Sin color" del selector. Etiqueta "Color de la nota" y `accessibilityValue` con el nombre del color | RF-25 a RF-27, RF-44. El valor permite comprobar el color en las pruebas de UI, que no pueden leer colores |
| D-18 | Accesibilidad de la hoja | Cada opción es un `Button` con la etiqueta del nombre del color y el rasgo `.isSelected` si está elegida. La X lleva la etiqueta "Cerrar". La fila "Color predeterminado" agrupa título, descripción y valor en un solo elemento. Los textos usan estilos de Dynamic Type | RF-60 a RF-65 |
| D-19 | Fondo del editor (cambio del 2026-11-30) | `NoteEditorColors(for: NoteColor)` en `Presentation/Notes/Editor/`. Con `plain`, los colores de siempre. Con color, el pastel de fondo y el contenido dibujado con el esquema claro (`.environment(\.colorScheme, .light)`) para que texto, ayuda y cursor salgan oscuros como en la tarjeta. Lo elegido (etiqueta y categoría seleccionada, casilla completada) usa `onCard` de fondo y el pastel de texto; la barra inferior y las categorías sin elegir, blanco al 45 %. El pastel llega a todos los bordes también en modo oscuro, y la barra de estado pasa a texto oscuro (cambio del 2026-12-15: antes el pastel no llegaba bajo ella, y en el iPhone Duo plegado, con la hora en el lateral, quedaba una franja negra). Se anima 0,25 s al cambiar `state.color` | RF-27, RF-66 a RF-69. `state.color` solo cambia al aplicar, así que el fondo no se mueve mientras la hoja está abierta. Las alertas y la hoja quedan fuera del esquema forzado y siguen el modo del dispositivo |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Aviso de fallo (RF-59) | Alerta del sistema con "Aceptar", no un aviso temporal: es accesible sin trabajo extra y no caduca con VoiceOver |
| Tamaño de la hoja | Altura ajustada al contenido (`presentationDetents` con la altura medida) y el asa visible, como en el Figma |
| Volver de Ajustes | Botón ← propio, como en el Figma, con la barra de navegación oculta. El gesto de deslizar desde el borde también vuelve |
| Vista previa con título largo | Una línea, cortada con "…" |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- `git switch main && git pull` (el PR #4 de la spec 004 ya está fusionado) y crear `feat/005-default-note-color` desde `main`.
- La spec y el plan se commitean al aprobar las tareas (`docs: add spec 005 and plan`).

### Paso 1 — Domain (`feat(domain)`)
- `NoteColor`: casos `plain` y `sand`, en el orden de D-1.
- `NoteDraft.color` (D-3). `SaveNoteUseCase` y `DeleteNoteUseCase` usan el color del borrador (D-4).
- `SettingsRepository`: `defaultNoteColor` y `setDefaultNoteColor(_:)` (D-5).
- `GetDefaultNoteColorUseCase` y `SetDefaultNoteColorUseCase`.
- Actualizar los fakes de `Support/` (`FakeSettingsRepository` en `DomainTests` y `PresentationTests`), con una opción para que falle la escritura.
- Pruebas:
  - `NoteColor.allCases` en el orden de RF-17.
  - Guardar una nota nueva con el color del borrador.
  - Cambiar solo el color guarda y actualiza la fecha; el mismo color no la cambia.
  - Una nota nueva vacía con color no se guarda.
  - La copia de "Deshacer" de una nota nueva sin guardar lleva su color.
  - `GetDefaultNoteColorUseCase`: guardado ⇒ ese color; `nil` ⇒ `aqua`.
  - `SetDefaultNoteColorUseCase`: guarda; propaga `AppError`.

### Paso 2 — Data (`feat(data)`)
- `SettingsKey.defaultNoteColor` y su lectura y escritura en `SettingsRepositoryImpl` (D-6).
- Pruebas con un `UserDefaults(suiteName:)` propio de cada prueba:
  - Sin valor ⇒ `nil`.
  - Escribir y leer.
  - Un `rawValue` desconocido ⇒ `nil`.
  - El valor persiste en otra instancia con el mismo suite.
  - Mappers: `plain` y `sand` van y vuelven; una entidad con `"aqua"` sigue leyéndose como `aqua`.

### Paso 3 — Presentation: paleta, tarjeta y hoja (`feat(presentation)`)
- `NoteColor+Text` (nombres), `NotePlain` y `NoteSand` en `Colors.xcassets`, `fill`, `onFill` y `onFillSecondary` (D-15, D-16).
- `NoteCardView` con `onFill`.
- `NoteColorSheetState` y `NoteColorSheet` (D-8, D-9).
- `#Preview` de la hoja en claro y oscuro, con cada texto y con texto grande. Previews de tarjetas `plain` y `sand` en claro y oscuro.
- Pruebas: nombres de los 8 colores; `onFill` de `plain` frente al resto.

### Paso 4 — Presentation: editor (`feat(presentation)`)
- `NoteEditorState.color` y `colorSheet`; el estado inicial de `.newNote` recibe el color predeterminado (D-7).
- `NoteEditorIntent`: `.colorButtonTapped`, `.colorOptionTapped`, `.applyColorTapped` y `.colorSheetDismissed` (D-9, D-10).
- `NoteEditorViewModel`: recibe `GetDefaultNoteColorUseCase` y envía `color` en el borrador.
- `NoteEditorScreen`: botón de color (D-17) y hoja "Color de la nota". `NoteEditorRoute` recibe el caso de uso nuevo.
- `#Preview`: hoja abierta y botón con `plain`.
- Pruebas del ViewModel con `ManualClock`:
  - Nota nueva con el predeterminado.
  - La hoja abre con el color actual.
  - Tocar opciones no cambia `state.color`.
  - Cerrar sin aplicar y volver a abrir marca el color vigente.
  - Aplicar otro color lo guarda tras 1 s y actualiza la fecha de cabecera.
  - Aplicar el mismo color no programa guardado.
  - Si falla el guardado, el color elegido se conserva.
  - Volver tras aplicar guarda el color.

### Paso 5 — Presentation: Ajustes y botón de "Mis notas" (`feat(presentation)`)
- Feature `Settings/` completa (D-11 a D-14, D-18).
- `NotesDestination.settings`. En `NoteListIntent`, `.settingsTapped`, que emite `.open(.settings)`, y conexión del botón en `NoteListScreen`.
- Textos nuevos en `Localizable.xcstrings`:
  - Encabezados: "Ajustes", "Tus ideas, solo tuyas", "Tus notas se guardan en este dispositivo.", "Apariencia", "Tus notas", "Acerca de".
  - Filas y descripciones: "Tema", "Claro", "Oscuro", "Un espacio cómodo para escribir", "Color predeterminado", "Para tus nuevas notas", "Vista de notas", "Cuadrícula", "Organiza tu pantalla de inicio", "Guardado automático", "Guarda mientras escribes", "Exportar notas", "Crea una copia de tus ideas", "Papelera", "Las notas se conservan 30 días", "Ayuda y comentarios", "Nos encanta escucharte".
  - Pie y hojas: "Notas · Versión %@", "Color de la nota", "Dale a cada idea su propio color.", "Nota nueva", "Sin título", "Así se verá en tus notas · %@", "Aplicar color", "Cerrar".
  - Aviso de fallo: "No se pudo guardar el color predeterminado", "Aceptar".
  - Los 8 nombres de color.
  - Antes de añadir cada texto, se comprueba si ya existe; solo se insertan las claves nuevas.
- `#Preview` de `SettingsScreen`: claro y oscuro, con "Sin color" como predeterminado, la hoja abierta, la alerta de fallo y texto grande.
- Pruebas del ViewModel de Ajustes:
  - Carga el predeterminado (o Cielo).
  - Abrir la hoja marca el vigente.
  - Elegir sin aplicar no cambia nada.
  - Aplicar guarda y cierra.
  - Aplicar el mismo color cierra sin cambios.
  - Si el guardado falla, el color sigue vigente y se activa la alerta.
  - Cerrar la alerta.
  - Volver emite `.close`.
  - Re-suscribirse a `effects()`.
- Prueba del ViewModel de la lista: `.settingsTapped` emite `.open(.settings)`.

### Paso 6 — NotesApp (`feat(app)`)
- `AppContainer`: `getDefaultNoteColor`, `setDefaultNoteColor` y `appVersion` (D-14).
- `NotesAppApp`: `navigationDestination` distingue `.settings` (→ `SettingsRoute`) del editor.
- Con `-UITesting`, los ajustes ya empiezan vacíos (suite propio que se borra), así que el predeterminado de partida es Cielo.

### Paso 7 — Pruebas de UI (`test(app)`)
`NoteColorUITests` en `NotesAppUITests`, con las notas de ejemplo:
- Abrir Ajustes ⇒ fila "Color predeterminado" con "Cielo"; filas atenuadas deshabilitadas; volver ⇒ "Mis notas".
- Buscar, abrir Ajustes y volver ⇒ la búsqueda sigue.
- Elegir "Lavanda", aplicar ⇒ la fila muestra "Lavanda"; "Nueva nota" ⇒ el botón de color tiene el valor "Lavanda".
- Elegir un color y cerrar con la X ⇒ la fila no cambia; reabrir ⇒ marcado el vigente. Lo mismo deslizando la hoja hacia abajo.
- "Sin color" como predeterminado ⇒ la fila muestra "Sin color".
- En el editor de "Ideas sueltas", aplicar "Arena" ⇒ el botón tiene el valor "Arena"; al volver, "Ideas sueltas" pasa a ser la primera nota sin fijar.
- Nota nueva, aplicar un color y volver sin escribir ⇒ el contador sigue en 6 notas.

### Paso 8 — Cierre
- `test-runner` con todo en verde y `architecture-reviewer` sin violaciones.
- Demo manual en iPhone (claro y oscuro, VoiceOver y texto grande) según los criterios de finalización. Incluye el reinicio de la app y la comparación con el Figma.
- Actualizar `MEMORY.md` y abrir el PR con `/create-pr`.

## Trazabilidad RF → prueba

| RF | Dónde se prueba |
|---|---|
| RF-1 a RF-3 | Unitaria del ViewModel de la lista + UI |
| RF-4 a RF-15 | Previews + UI (filas y estado deshabilitado) + demo manual (comparación con el Figma, "Claro"/"Oscuro") |
| RF-16 | Unitaria del ViewModel de Ajustes + UI |
| RF-17, RF-18 | Unitaria (`allCases`, nombres) + preview de la hoja |
| RF-19, RF-20 | Unitaria de mappers (`aqua` y el resto siguen leyéndose) + demo manual |
| RF-21 | Unitaria (`onFill`) + preview de la tarjeta `plain` en ambos modos |
| RF-22 a RF-24 | Unitaria del ViewModel de Ajustes + preview + UI |
| RF-25 a RF-27 | Preview del editor + UI (valor del botón) |
| RF-28 a RF-31 | Unitaria del ViewModel del editor + preview |
| RF-32 a RF-41 | Unitarias de los dos ViewModels + UI (X y deslizar) + demo manual (tocar fuera) |
| RF-42 | Unitaria de `SaveNoteUseCase` (las notas guardadas no cambian) + UI |
| RF-43 a RF-49 | Unitarias de `SaveNoteUseCase` y del ViewModel del editor + UI |
| RF-50, RF-51 | Unitaria del ViewModel del editor + UI |
| RF-52 | Unitaria de `SaveNoteUseCase` + UI |
| RF-53 a RF-57 | Unitarias de los casos de uso y de `SettingsRepositoryImpl` + demo manual (reinicio) |
| RF-58, RF-59 | Unitaria del ViewModel de Ajustes con un fake que falla + preview de la alerta |
| RF-60 a RF-65 | Previews (texto grande) + demo manual con VoiceOver |

## Riesgos y pendientes
- **Fallo de `UserDefaults` difícil de provocar:** en la práctica no falla. La comprobación por relectura (D-6) cumple el contrato, pero el camino de error solo se prueba con fakes en `Domain` y `Presentation`.
- **Tonos de "Sin color" y "Arena":** se leen del Figma en el paso 3. El plan Starter limita las llamadas al MCP; si se agotan, se pide el marco exportado como PNG (ver `MEMORY.md`).
- **Tocar fuera de la hoja:** con una altura media, iOS cierra la hoja al tocar fuera, pero XCUITest no lo hace de forma fiable. Se cubre en la demo manual.
- **Orden de los casos de `NoteColor`:** cambiarlo no afecta a los datos guardados (se guardan por `rawValue`), pero cualquier prueba existente que dependa de `allCases` se revisa en el paso 1.
- **iPad:** sigue sin simulador; la demo en iPad queda pendiente.
