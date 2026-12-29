# MEMORY.md — Estado del proyecto

> Registro breve (máx. ~50 líneas) del estado y las decisiones. Las reglas permanentes van en `CLAUDE.md`.
> No confundir con la memoria automática de Claude Code (`~/.claude/projects/.../memory/`).

_Última actualización: 2026-12-29_

## Estado actual

- La app muestra la pantalla "Mis notas" (spec 001). Compila y corre en el simulador `iPhone Duo`.
- `CLAUDE.md` define la arquitectura objetivo (Clean Architecture + MVI, paquete local `NotesKit` con `Presentation`, `Domain`, `Data`, `Common`).
- **Specs 001 a 009 fusionadas en `main`** (PR #1 a #9): "Mis notas", crear/editar, eliminar con "Deshacer", buscar, colores, formato, tareas, deshacer/rehacer y filtro por categoría. Claves: el contenido es un solo `UITextView` (`NoteContent` = un `NoteText` + tipo por línea, offsets UTF-16) con vistas superpuestas (casillas); las ediciones se deducen comparando texto y las reglas viven en `NoteChecklist`/`NoteFormatting`/`NoteUndo`; formato y tareas en el JSON de bloques, sin esquema nuevo. Pendientes viejos: orden de VoiceOver de las tarjetas (001), VoiceOver lee tramos con formato pegados (006).
- **Spec 010 (imágenes en notas) fusionada en `main`** (PR #10): cada imagen es una línea con solo U+FFFC (`NoteLineKind.image`, reglas en `NoteImages`: insertar parte el párrafo, siempre hay una línea de texto detrás); un `NSTextAttachment` vacío reserva el hueco y un `UIImageView` superpuesto la pinta. Bytes en archivos (`NoteImageFileStore`, `Application Support/NoteImages`); la nota guarda id y tamaño en el JSON. Archivos borrados al cerrar el aviso de "Deshacer" sin recuperar y limpieza de huérfanos una vez por proceso (`NoteImagePurge`). 988 pruebas unitarias + 106 de UI (5 saltadas) en verde; demo manual correcta (2026-12-10). Pendiente (revisión): en iPad con dos ventanas el aviso "Deshacer" se comparte y una nota recuperada puede volver sin imágenes; `imageData(for:)` lista la carpeta en cada carga.
- **Spec 011 (tema claro/oscuro) fusionada en `main`** (PR #11): "Claro" u "Oscuro" en Ajustes → "Tema"; sin tema guardado se toma el del dispositivo y se guarda. Va por `SettingsRepository` y casos de uso, no por `@AppStorage` (D-1: hay que avisar si no se guarda y tratar valores ilegibles). `AppThemeRoot` lo aplica a la ventana con `.preferredColorScheme`. En notas con color, el menú de copiar y pegar se queda claro a propósito: en oscuro es translúcido y no se lee sobre el pastel (RF-20). Demo manual correcta (2026-12-15); iPad sin probar.
- **Spec 012 (vista de notas: cuadrícula o lista) fusionada en `main`** (PR #12): selector en "Mis notas" y hoja en Ajustes (`SettingsOptionSheet`, común con "Tema"), por `SettingsRepository` como el tema. La lista es la misma colocación con una columna y `NoteListCardView`; su resumen es un solo `Text` de 4 líneas que compone `NoteSummary`, con caracteres invisibles (U+00A0, U+2060, U+200B) para que una tarea que cabe no se parta y siempre salgan los puntos suspensivos. Demo manual correcta (2026-12-16); sin probar: iPad y VoiceOver en un iPhone real.
- **Spec 013 (compartir una nota) fusionada en `main`** (PR #13): botón Compartir del editor con `UIActivityViewController` (en iOS 27 sale como popover, también en iPhone); texto plano con "☐"/"☑" (`NoteSharing` en `Domain`) y cada imagen como `NSItemProvider` con sus bytes y tipo. Comparte lo que se ve, sin forzar el guardado. 1187 unitarias + 126 de UI (5 saltadas) en verde (2026-12-22). Pendiente: demo manual; sin probar: iPad, asunto en Mail (el simulador no tiene Mail) y WhatsApp en un iPhone real (al pegar en WhatsApp Web desde el simulador solo llega la imagen o el texto, según la sincronización del portapapeles con el Mac; si en iPhone se pierde el texto, valorar que "Copiar" copie solo el texto). XCUITest no puede leer el portapapeles ("Operation not authorized") ni se ofrece "Guardar imagen" (falta `NSPhotoLibraryAddUsageDescription`, sin confirmar).
- **Spec 014 (papelera) fusionada en `main`** (PR #14): esquema V3 (`deletedAt: Date?`); eliminar y restaurar solo cambian esa fecha. Reglas de tiempo en `NoteTrash` (`Domain/Trash`); pantalla en `Presentation/Trash`; plazo 7/30/90 días o "Nunca" por `SettingsRepository` (sin elegir ⇒ 30 días; ilegible ⇒ "Nunca", para no borrar por error). `NoteTrashPurge` borra las vencidas al pasar la app a activa, nunca antes: con el dispositivo bloqueado los ajustes pueden no leerse. La limpieza de imágenes sin nota cuenta también las de la papelera. Demo manual hecha (2026-12-24); sin probar: iPad con dos ventanas (un editor abierto con una nota ya eliminada sigue guardando en la copia de la papelera). 1330 unitarias + 136 de UI (5 saltadas) en verde (2026-12-24), salvo las intermitentes de abajo.
- **Spec 015 (exportar notas) en `feat/015-export-notes`**: Ajustes → "Exportar notas"; una nota ⇒ PDF, dos o más ⇒ "Notas AAAA-MM-DD HH.MM.zip". Reglas en `Domain/Export` (`NoteExportNaming`), PDF con TextKit y .zip con `NSFileCoordinator` en `Data/Export`. Se guarda con `UIDocumentPickerViewController` y no con `fileExporter`, que deja copias en los temporales de la app. Si falla el guardado en el destino, el error lo muestra iOS (decidido con el usuario). 1480 unitarias en verde (2026-12-28). Sin confirmar: demo manual, horizontal o girar con el selector abierto (podría cancelar la exportación), iPad.
- **Pendiente de crear:** `docs/constitution.md`.

## Decisiones

- **El documento se ajusta al proyecto, no al revés:** iOS 27.0 como mínimo y Swift 5 + `MainActor` por defecto en el target de la app. Los targets de `NotesKit` usan el modo Swift 6 estricto que trae `swift-tools-version` 6.x.
  _Por qué:_ es la configuración que ya tenía el `.xcodeproj`; se evita migrar el target de la app.
- **Efectos MVI con `func effects()`, que crea un stream nuevo por suscripción**, en lugar de un `let effects` creado en el `init`.
  _Por qué:_ un `AsyncStream` se cierra para siempre cuando se cancela el `.task` que lo consume (por ejemplo al hacer push de otra pantalla), y después ya no llegan efectos.
- **Pruebas del paquete con `xcodebuild test` en simulador**, no con `swift test`.
  _Por qué:_ los targets son iOS 27 y `swift test` compila para macOS.
- **Helpers y fakes de pruebas en `Support/` dentro de cada target de pruebas**, no en `Common`.
- **Errores esperables con typed throws** (`async throws(SaveNoteError)`), no con `Result`.
  _Por qué:_ en Swift el tipo de error queda en la firma y el compilador obliga a manejarlo; encaja con "escrituras `async throws`" ya documentado.
- **Persistencia solo con SwiftData** (`VersionedSchema` + `MigrationStage`, nunca Room ni guías de Android). La skill `room-migration` está desactivada en `.claude/settings.json`.

## Errores a evitar

- Agentes con `isolation: worktree`: el worktree nace en `main`, no en la rama actual. Pedirles `git reset --hard <hash>` al empezar y no usar `git stash` (la pila se comparte entre worktrees). Para trabajar en paralelo, un simulador clonado por agente (`simctl create "iPhone Duo X" …`); que devuelvan sus pruebas como parche en el scratchpad y aplicarlo con `git apply`.
- `xcodebuild -scheme NotesKit-Package -only-testing:X` compila todos los targets de prueba: si uno no compila, nada corre. Esquema temporal con solo ese target en `.swiftpm/xcode/xcshareddata/xcschemes/` (ignorado por git).
- "La app se detiene" al ejecutar desde Xcode: revisar primero puntos de interrupción del usuario (`xcuserdata/.../Breakpoints_v2.xcbkptlist`).
- Pruebas de UI con el aviso "Deshacer" (5 s): cada consulta de XCUITest tarda ~1 s; esperar el aviso nada más volver a la lista y agrupar comprobaciones en un `app.snapshot()`.
- `@SceneStorage` no se prueba con XCUITest: pasar a segundo plano y relanzar a veces restaura y a veces no (iOS no siempre guarda antes de que XCUITest termine la app).
- Si las pruebas de UI se cuelgan ("unable to connect to deviceservice", "Timed out while loading Accessibility"): `xcrun simctl shutdown all`, arrancar `iPhone Duo` y ejecutar con `-parallel-testing-enabled NO`; si sigue (Xcode abierto muchas horas), reiniciar el Mac. `timeout` no existe en macOS.
- Swift 6 estricto en pruebas: no pasar un `AsyncStream.Iterator` como `inout` a un helper `async` (error de data race); llamar a `next()` en la propia prueba.
- Solo existe y se admite el simulador `iPhone Duo` (runtime iOS 27.1): ni `iPhone 16`/`17` ni iPads ("Incompatible device"). La demo y las pruebas de UI en iPad de la spec 001 no se pueden ejecutar por ahora.
- Simulador `iPhone Duo`: tras desplegarlo deja de entregar toques a la app abierta (también a Ajustes: no es la app). Plegar y desplegar otra vez, o abrir la app ya desplegado.
- XCUITest toca el centro de una tarjeta aunque esté bajo "Nueva nota" o el aviso "Deshacer" (flotantes): el toque deshace o crea una nota. Usar `tapOnScreen` (desplaza y toca el borde superior). Si un cambio mueve la cuadrícula de "Mis notas", ejecutar `NotesAppUITests` completo.
- Pruebas de UI con el `iPhone Duo` **plegado**: desplegado fallan 2 ajenas (`NoteCategoryFilterUITests`, `NoteImagesUITests`). Captura de la pantalla plegada: `simctl io booted screenshot --display=1` (sin eso sale negra). Plegado, la hora va en el lateral derecho: los fondos llevan `.ignoresSafeArea()` en todos los bordes.
- `.toolbarColorScheme(_:for: .statusBar)` no hace nada dentro de un destino de `NavigationStack`, solo en la raíz: pedirlo con `.statusBarColorScheme(_:)`, que lo aplica `AppThemeRoot`.
- Tema en pruebas de UI: `-UITestingSystemTheme light|dark` simula el modo del dispositivo al arrancar (con `-UITesting`).
- SwiftUI descarta una alerta presentada mientras se cierra otra alerta o una hoja, sin avisar. Tras una hoja, esperar a `onDismiss` (`TrashIntent.sheetClosed`); tras una confirmación, usar el aviso inferior (`NoteBanner`) y no otra alerta.
- Al añadir un esquema de SwiftData, revisar las pruebas de migración antiguas: siguen en verde mezclando un contenedor viejo con el alias `NoteEntity` nuevo.
- En un simulador recién creado, tocar ⋯ en el editor sin ningún campo con cursor muestra el teclado, y falla `NoteDeletionUITests.testGivenEditorWhenOpeningMoreMenu…`. Pasa también en `main` antes de la 014; en `iPhone Duo` no ocurre. Causa sin confirmar (¿`NoteEditorUndoResponder`?).
- Identificador en un botón de alerta: XCUITest encuentra varios elementos; usar `.firstMatch`.
- Intermitente: `NoteImagesUITests.testGivenImageWhenDeletingBackwardAtStartOfNextLine…` (toca una coordenada); repetirla sola antes de buscar un fallo. También `NoteUndoUITests.testGivenHiddenKeyboardAndChangeScrolledOffScreen…`: con el Mac muy cargado, al escribir 30 líneas seguidas se pierden o desordenan letras (sin confirmar si es XCUITest o el editor).
- La compilación falla al enlazar ("file cannot be open()ed … .o") sin ningún error de Swift: el extractor de textos de Xcode agota la memoria con un `LocalizedStringKey(stringInterpolation:)` montado en un bucle. Se evita usando el `init` por referencia (`NoteSummaryText`).
- XCUITest: el marco de `noteList.grid` es la unión de sus tarjetas, no el ancho disponible (medir contra el selector); y `tapOnScreen` puede desplazar la lista, así que las posiciones se comparan respecto a otra tarjeta, no a la pantalla.
- `NoteSearchUITests`: 3 pruebas fallan siempre (`…DeletingResultAndTappingUndo…`, `…EditingResultSoItNoLongerMatches…`, `…OpeningResultAndGoingBack…`): con el teclado abierto, tocar un resultado no abre la nota. Dos de ellas comprobadas también en `main` (11808e0). A mano, en el simulador y con el teclado en pantalla, la nota sí se abre (2026-12-29): se sospecha de la prueba, causa sin determinar.
- Selector de archivos de iOS 27.1 (simulador): "Conservar ambos" sustituye el archivo anterior, también en una app mínima ajena. Por eso el .zip lleva la hora.
- No usar más de dos simuladores a la vez: con tres, el Mac se satura y las pruebas de UI fallan.
- `xcodebuild` tarda ~10 min en cerrar tras un fallo de UI: añadir `-collect-test-diagnostics never`.
- No editar `project.pbxproj` para agregar archivos (*synchronized groups*).
- El Figma MCP (plan Starter) tiene un límite de llamadas: si se agota, pedir al usuario el marco exportado como PNG.
- Lógica con espera (guardado automático): probar con `ManualClock` + `waitUntil` de `PresentationTests/Support`, nunca con esperas reales.
- Al editar `Localizable.xcstrings` con un script, insertar solo las claves nuevas: reescribir el JSON entero cambia el formato de las existentes.
- `-only-testing` de una sola prueba de Swift Testing lleva paréntesis: `'DomainTests/<Suite>/<funcion>()'`. Sin ellos `xcodebuild` ejecuta 0 pruebas y aun así dice `** TEST SUCCEEDED **`.
- `Date.FormatStyle` en `es` con 12 h separa "p. m." con U+202F (espacio fino de no separación), no con espacios normales: en pruebas compara con `\u{202F}`. Se acepta tal cual, sin normalizar.
- Con la región `es`, el menú de edición compacto pagina: «Seleccionar todo» y «Autorrellenar» pasan a «Página siguiente». En XCUITest, buscar opciones por etiqueta en cualquier tipo de elemento y pasar de página.
- Simulador: el primer atajo de teclado físico tras escribir con el teclado en pantalla se pierde (XCUITest). Enviar antes un atajo inerte (⌘B). Agitar: `xcrun simctl notify_post booted com.apple.UIKit.SimulatorShake`.
- `UndoManager` propio: desactivar el registro en `init`, no sobrescribir los métodos de registro (la variante con bloque lanza excepción). `swift format lint` fuera del repo no lee `.swift-format`; en zsh un glob sin coincidencias corta la cadena `&&`.
- `String(localized:defaultValue:)` no admite interpolación en la clave (pide `StaticString`): usar `String(localized: "\(a): \(b)", bundle: .module)`, que genera la clave `%@: %@`.
- El simulador `iPhone Duo` (iOS 27.1) dice que tiene cámara (`isSourceTypeAvailable(.camera)` = `true`): no suponer en pruebas de UI que "Cámara" no aparece.
- Un `.xcstrings` del target de la app escrito a mano necesita `"extractionState" : "manual"` y `"state" : "translated"`; si no, no se genera `es.lproj`.
