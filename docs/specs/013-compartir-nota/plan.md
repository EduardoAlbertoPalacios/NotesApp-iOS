# Plan 013 — Compartir una nota

**Estado:** aprobado (2026-12-22).

Implementa la [spec 013](spec.md) (aprobada el 2026-12-22). Sigue `CLAUDE.md` y `.claude/rules/`. Toca tres módulos: `Domain` (regla pura que compone el texto), `Presentation` (botón, ViewModel del editor y menú de compartir) y `NotesApp` (pasar al editor el caso de uso que ya existe para leer imágenes). **No toca `Data` ni `Common`, no hay cambio de esquema de SwiftData ni dependencias nuevas.**

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Texto compartido | `public enum NoteSharing` en `Domain/Notes/`, sin casos y con funciones `static`: `text(title:content:) -> String?` y `subject(title:) -> String?`. Recorre las líneas de `NoteContent`: las de texto van tal cual en texto plano, las tareas con "☐ " o "☑ " delante y las de imagen se omiten. Título y contenido se unen con una línea en blanco; devuelve `nil` si no queda nada | RF-11 a RF-19. Es una regla pura como `NoteChecklist` o `NoteFormatting`: el ViewModel la usa directamente (excepción de `CLAUDE.md`) y se prueba sin pantalla. Usar el texto plano de `NoteText` descarta el formato (RF-16) |
| D-2 | Qué cuenta como vacío | Título vacío si solo tiene espacios o saltos de línea. En el contenido se quitan las líneas en blanco del principio y del final (las de en medio se conservan) y se descartan las de imagen. Una tarea cuenta aunque esté vacía, como ya hace `isContentEmpty` | Casos límite de la spec ("solo espacios", "tarea vacía"). Ver propuesta sobre líneas en blanco |
| D-3 | Botón habilitado | `NoteEditorState.canShare`: título no vacío, contenido no vacío (D-2) o alguna línea de imagen. Propiedad calculada, sin guardar nada nuevo | RF-2, RF-3. Se recalcula con cada cambio, también con lo que aún no se ha guardado |
| D-4 | Lo que se comparte | Sale de `state.title` y `state.content` en el momento del toque, nunca de la nota guardada | RF-6, RF-22, RF-23: lo que se ve en el editor ya incluye las imágenes insertadas y no incluye las quitadas. Las insertadas ya tienen su archivo desde que se insertan (spec 010), así que se pueden leer aunque la nota no se haya guardado |
| D-5 | Imágenes | El ViewModel recibe `LoadNoteImageDataUseCase` (ya existe y lo usa `NoteImageLoader`) y lee los bytes de cada imagen del contenido, en orden. Las que fallan (`NoteImageError`) se cuentan y se omiten | RF-20, RF-21, RF-24. Los bytes originales mantienen la calidad; no se reducen como en pantalla |
| D-6 | Flujo del toque | `.shareTapped` lanza una tarea que compone el texto (D-1), lee las imágenes (D-5) y deja el resultado en `state.share: NoteSharePayload?` (texto, asunto, imágenes y si faltó alguna). Si no queda nada que compartir, no hay payload y se muestra "No se pudo compartir la nota". Mientras se prepara, otros toques se ignoran. La cancelación termina en silencio | RF-4, RF-26, RF-27 y la regla de `CancellationError` de `.claude/rules/manejo-de-errores.md`. Es estado y no efecto: si el usuario sale mientras se leen las imágenes, no queda nada pendiente |
| D-7 | Sin guardar ni deshacer | `.shareTapped` y `.shareDismissed` no llaman a `scheduleSave()`, no cambian `headerDate` ni registran pasos en `NoteEditorUndoManager` | RF-7 a RF-9. Las pruebas comprueban que el fake de `SaveNoteUseCase` no recibe llamadas y que `canUndo` no cambia |
| D-8 | Menú del sistema | `NoteShareSheet`: un `UIViewControllerRepresentable` colocado detrás del botón Compartir que presenta un `UIActivityViewController` cuando hay payload. En iPad su `popoverPresentationController` apunta al botón. Al cerrarse (`completionWithItemsHandler`, se haya elegido app o no) envía `.shareDismissed` | `ShareLink` de SwiftUI necesita los elementos antes del toque y no avisa al cerrarse; aquí las imágenes se leen después del toque y hace falta saber cuándo mostrar el aviso. RF-5, RF-10. El tema lo hereda de la ventana (`AppThemeRoot`, spec 011, RF-19) |
| D-9 | Elementos del menú | El texto va en un `UIActivityItemSource` que también da el asunto (`subjectForActivityType`). Cada imagen va en un `NSItemProvider` con sus bytes y su tipo, que se deduce de los bytes con ImageIO | RF-19. Las apps de destino reciben una copia: no tienen acceso a la carpeta de imágenes ni a otras notas (privacidad). **Es lo menos seguro del plan: se comprueba primero (paso 1)** |
| D-10 | Avisos | `NoteEditorState.shareAlert: NoteShareMessage?` con dos casos: `.someImagesFailed` ("Algunas imágenes no se pudieron compartir") y `.nothingToShare` ("No se pudo compartir la nota"). Alerta del sistema con "Aceptar", como las demás del editor. `.someImagesFailed` se muestra al cerrar el menú | RF-25, RF-27. El usuario nunca ve el error técnico. Mostrar una alerta encima del menú de compartir no es posible: la alerta va antes o después, y antes retrasaría el menú |
| D-11 | Botón | El `staticIcon` de Compartir pasa a ser un `Button` que envía `.shareTapped`, con `.disabled(!state.canShare)`, la etiqueta "Compartir nota" y el mismo identificador `noteEditor.shareButton`. Zona táctil de 44 × 44 pt como mínimo | RF-1, RF-28, RF-29 y el aspecto del Figma. `.disabled` hace que VoiceOver lo anuncie atenuado |
| D-12 | Inyección | `NoteEditorRoute` y `NoteEditorViewModel` ganan el parámetro `loadImageData: LoadNoteImageDataUseCase`. `AppContainer` guarda en una propiedad el caso de uso que hoy solo pasa a `NoteImageLoader`, y `NotesAppApp.editor(_:)` lo pasa | Los ViewModels solo dependen de casos de uso. No se crea uno nuevo porque el que hay hace justo esto |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Líneas en blanco al principio o al final del contenido | Se quitan; las de en medio se conservan. Así, si se quita la línea de una imagen, no quedan huecos al principio |
| Retraso al leer muchas imágenes | No se muestra indicador de carga. Leer los bytes es local y rápido; si en la demo se nota un retraso, se propone un indicador aparte |
| Teclado abierto al tocar Compartir | No se cambia el foco: el menú del sistema se pone encima y, al cerrarse, el editor queda igual |
| Aspecto del botón deshabilitado | El mismo atenuado que "Aa" y "Lista de tareas" sin cursor en el contenido |
| Identificadores de UI | Se mantiene `noteEditor.shareButton`. Las alertas se buscan por su título |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- `feat/013-share-note` desde `main` actualizado.
- Hoy hay cambios sin commitear en `NotesApp/InfoPlist.xcstrings` y `Localizable.xcstrings` que no son de esta spec: antes de crear la rama te pregunto qué hacer con ellos.
- La spec y el plan se commitean al aprobar el plan (`docs: add spec 013 and plan`).

### Paso 1 — Comprobación del menú de compartir (sin commit)
Prototipo desechable en el simulador para confirmar D-8 y D-9:
- Texto e imágenes (JPEG, PNG y HEIC) llegan juntos con "Copiar", Mensajes y "Guardar imagen".
- El asunto llega a Mail, si el simulador lo tiene; si no, queda para la demo en un dispositivo.
- `completionWithItemsHandler` avisa tanto al elegir una app como al cerrar sin elegir.
- El menú sigue el tema de la app.

Si algo falla, te lo digo y cambio D-8 y D-9 antes de seguir. La alternativa para las imágenes es compartir copias en archivos temporales.

### Paso 2 — Domain (`feat(domain)`)
- `NoteSharing` (D-1, D-2).
- Pruebas: título y contenido; solo título; solo contenido (sin "Sin título"); título y contenido solo con espacios; tareas pendientes y hechas, también vacías; formato descartado; líneas de imagen omitidas al principio, en medio y al final; líneas en blanco de los extremos quitadas y las de en medio conservadas; asunto con y sin título; nada que compartir ⇒ `nil`.

### Paso 3 — Presentation (`feat(presentation)`)
- `canShare`, `share`, `shareAlert`, `NoteShareMessage`, intents `.shareTapped`, `.shareDismissed` y `.shareAlertDismissed`, y la lectura de imágenes en el ViewModel (D-3 a D-7, D-10, D-12).
- `NoteShareSheet` (D-8, D-9) y el botón (D-11).
- Textos nuevos en `Localizable.xcstrings`, insertando solo esas claves: "Compartir nota", "Algunas imágenes no se pudieron compartir" y "No se pudo compartir la nota". La etiqueta antigua "Compartir" se quita si ya no la usa nada.
- Previews de `NoteEditorScreen` en ambos temas: botón deshabilitado (nota vacía) y habilitado, y las dos alertas.
- Pruebas del ViewModel con fakes: `canShare` en cada combinación de título, contenido, tarea vacía e imagen; el payload usa los cambios sin guardar, las imágenes insertadas y no las quitadas, en orden; una imagen que falla se omite y enciende el aviso al cerrar el menú; sin texto y con todas las imágenes fallando, no hay payload y sale "No se pudo compartir la nota"; tocar dos veces mientras se prepara no lanza dos tareas; cancelar no cambia el estado; nada de esto guarda, cambia la fecha ni `canUndo`; cerrar el menú deja la nota igual.

### Paso 4 — NotesApp (`feat(app)`)
- `AppContainer` y `NotesAppApp` pasan `LoadNoteImageDataUseCase` al editor (D-12).

### Paso 5 — Pruebas de UI (`test(app)`)
`NoteShareUITests`:
- En una nota nueva el botón está deshabilitado; al escribir un título se habilita; al borrarlo, otra vez deshabilitado.
- En una nota con texto, tocar Compartir abre el menú del sistema; cerrarlo sin elegir app deja el título y el contenido igual.
- La etiqueta de VoiceOver es "Compartir nota".
- Si funciona en el simulador: "Copiar" en el menú y comprobar el texto del portapapeles, con tareas.

Se adapta `testGivenExistingNoteWhenTappingStaticControlsThenEditorDoesNotChange` de `NoteEditorUITests`: el botón Compartir deja de ser un control sin función (spec 002, RF-46).

### Paso 6 — Cierre
- `test-runner` en verde y `architecture-reviewer` sin violaciones.
- Demo manual según los criterios de finalización de la spec.
- Actualizar `MEMORY.md` y abrir el PR con `/create-pr`.

## Trazabilidad RF → prueba

| RF | Dónde se prueba |
|---|---|
| RF-1 | Preview + demo comparada con Figma |
| RF-2, RF-3 | Unitarias de `canShare` + UI |
| RF-4, RF-10 | Unitarias del ViewModel + UI |
| RF-5 | Sin prueba: no hay simulador de iPad (se indica al cerrar) |
| RF-6, RF-22, RF-23 | Unitarias del ViewModel (payload con cambios sin guardar) + demo |
| RF-7 a RF-9 | Unitarias del ViewModel (sin guardado, sin cambio de fecha, `canUndo` igual) |
| RF-11 a RF-18 | Unitarias de `NoteSharing` + demo con "Copiar" |
| RF-19 | Unitarias del asunto + demo con Mail |
| RF-20, RF-21 | Unitarias del ViewModel (imágenes en orden) + demo |
| RF-24 a RF-27 | Unitarias del ViewModel con un fake que falla + previews de las alertas |
| RF-28, RF-29 | UI (etiqueta y estado deshabilitado) + demo con VoiceOver |

## Riesgos y pendientes
- **Elementos del menú (D-9):** cada app de destino decide qué acepta. Se resuelve en el paso 1, antes de construir encima.
- **El menú del sistema en XCUITest:** sus elementos no son de la app y cambian entre versiones de iOS. Las pruebas de UI solo comprueban que se abre y se cierra; lo que llega a otras apps se comprueba en la demo.
- **Portapapeles en XCUITest:** leerlo desde la prueba puede mostrar el permiso de pegar. Si da problemas, esa comprobación pasa a la demo.
- **Mail en el simulador:** puede no estar configurado; entonces el asunto (RF-19) se comprueba en un dispositivo o queda sin probar, y se indica.
- **iPad:** sigue sin simulador; RF-5 queda sin prueba.
