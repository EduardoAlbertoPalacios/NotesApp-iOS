# Plan 015 — Exportar notas

**Estado:** aprobado (2026-12-28).

Implementa la [spec 015](spec.md) (aprobada el 2026-12-28). Sigue `CLAUDE.md` y `.claude/rules/`. Toca cuatro módulos: `Domain` (reglas de nombres, contrato y casos de uso), `Data` (generar los PDF y el .zip), `Presentation` (pantalla "Exportar notas", fila y aviso de "Ajustes") y `NotesApp` (composición y navegación). `Common` no cambia. Sin dependencias, módulos ni targets nuevos, y **sin cambios en el esquema de SwiftData**.

## Decisiones técnicas

### Domain

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Qué se exporta | `NoteExportDocument`: nombre de archivo, título opcional, línea de detalle opcional (categoría), fecha ya escrita y `blocks`. Lo crea el ViewModel a partir de cada `Note` | Los textos visibles ("Trabajo", "Sin título", la fecha) viven en `Presentation`; `Data` no necesita textos propios. Al crearlo al tocar "Exportar" queda fijado lo que se exporta (CL-21) |
| D-2 | Nombres | `enum NoteExportNaming` puro, con `fileNames(for:untitled:)` y `archiveName(prefix:date:calendar:)` | RF-29 y RF-39 a RF-43 se prueban sin archivos |
| D-3 | Orden de las reglas del nombre | Quitar espacios de los extremos → sustituir caracteres no permitidos y de control → sustituir por "_" un punto inicial (CL-9) → cortar a 100 caracteres → añadir " (2)", " (3)"… hasta que el nombre quede libre | Cubre CL-4 a CL-7. "A", "A", "A (2)" da "A", "A (2)", "A (2) (2)". Se compara sin mayúsculas y con las tildes normalizadas, como el sistema de archivos |
| D-4 | Límite del sistema | Además de los 100 caracteres, el nombre se corta para no pasar de 240 bytes | iOS no admite nombres de más de 255 bytes y un emoji puede ocupar 25: 100 emojis harían fallar la exportación. **Con títulos así el nombre tendrá menos de 100 caracteres** (matiz a RF-42) |
| D-5 | Contrato | `protocol NoteExporter: Sendable` con `prepare(_ documents:archiveName:) async throws(NoteExportError) -> NoteExport?` y `discard(_:) async`. `NoteExport` lleva la URL, el número de notas y si faltó alguna imagen | `nil` es "cancelada": así la cancelación no se convierte en un error (`manejo-de-errores.md`) |
| D-6 | Errores | `enum NoteExportError { case notEnoughSpace, failed }` | La spec muestra el mismo aviso para los dos (RF-33); separarlos ayuda en las pruebas |
| D-7 | Casos de uso | `PrepareNoteExportUseCase` y `DiscardNoteExportUseCase`. La lista usa `ObserveNotesUseCase`, que ya ordena y excluye la papelera | RF-6 y RF-7 sin código nuevo |

### Data

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-8 | Dónde se genera | Carpeta `Data/Export`: `NoteExportFileStore` (archivos y .zip) y `NotePDFRenderer` (páginas). `Data` importa `UIKit` por primera vez, solo en el generador | Es una salida a archivos, como las imágenes. `CLAUDE.md` prohíbe `UIKit` en `Domain`, no en `Data` |
| D-9 | Motor del PDF | TextKit (`NSLayoutManager` con un contenedor por página) sobre un contexto PDF escrito a archivo, fuera del hilo principal | Core Text no dibuja el tachado. TextKit reparte el texto en páginas (RF-56), no parte una imagen (RF-55) y deja el texto seleccionable (RF-59) |
| D-10 | Página | A4 vertical (595 × 842 pt), márgenes de 20 mm, fuente del sistema a tamaño fijo: título 22 pt en negrita, contenido 12 pt, categoría y fecha 10 pt. Todo en negro sobre blanco | RF-57, RF-58, RF-60. Medidas propuestas: la spec no las fija |
| D-11 | Tareas | Casilla dibujada (contorno, con marca si está completada) y texto con sangría; tachado si está completada | RF-49, RF-50. Dibujada, no depende de que la fuente tenga "☐" y "☑" |
| D-12 | Tamaño de las imágenes | 2 píxeles por punto, reducida al ancho y al alto útiles con sus proporciones | RF-52 a RF-54. No depende de la pantalla del dispositivo |
| D-13 | Memoria y peso | El hueco se reserva con el tamaño que ya guarda la nota. Los bytes se leen al dibujar cada página, se reducen con ImageIO a 200 ppp como máximo y se incrustan como JPEG; las que tienen transparencia, sobre blanco | 100 fotos de 12 megapíxeles no pueden estar a la vez en memoria, y sin JPEG cada una ocuparía varios MB en el PDF |
| D-14 | Imagen ilegible | Antes de maquetar cada nota se comprueba qué imágenes se pueden leer; las que no, no reservan hueco y se marca `hasMissingImages` | RF-61 sin dejar un espacio en blanco |
| D-15 | Detectar un PDF incompleto | Al cerrar cada PDF se abre y se comprueba su número de páginas | El contexto PDF no avisa si se llena el disco: sin esto se guardaría un archivo dañado (RF-33, RF-35) |
| D-16 | .zip | `NSFileCoordinator` con la opción `.forUploading` sobre la carpeta de los PDF | Lo hace el sistema, sin dependencias. El .zip lleva los PDF dentro de una carpeta "Notas AAAA-MM-DD HH.MM", así que al descomprimir quedan juntos. **Añadido (2026-12-28):** iOS no indica en el .zip que los nombres están en UTF-8, y Windows podría mostrar mal las tildes; `ZipFileNames` activa ese indicador después |
| D-17 | Archivos temporales | Cada exportación usa su propia carpeta en el directorio temporal. Se borra al terminar, fallar o cancelar (RF-37). La primera exportación de cada arranque borra las que dejara un cierre inesperado | Dos ventanas de iPad no se pisan |
| D-18 | Cancelar | Se comprueba entre páginas, entre notas y antes del .zip | RF-21 sin esperar a que acabe la nota |

### Presentation y app

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-19 | Pantalla | Carpeta `Export/` con `ExportState`, `ExportIntent`, `ExportEffect`, `ExportViewModel`, `ExportRoute` y `ExportScreen`. Destino nuevo `NotesDestination.export` | Estructura MVI de `CLAUDE.md` |
| D-20 | Fases | `enum ExportPhase { case selecting, preparing, saving(NoteExport) }` | Un solo valor decide si se puede tocar la lista, el indicador y si se abre el selector (RF-18 a RF-20) |
| D-21 | Selección | `Set` de ids que se cruza con las notas en cada actualización | Una nota eliminada en otra ventana sale de la selección (CL-20) |
| D-22 | Volver | La flecha cancela y emite `.close`. El gesto del sistema se detecta cuando la pantalla desaparece y cancela igual | RF-21, RF-22, CL-18. Un gesto a medias que se arrepiente no cancela |
| D-23 | Guardar | `UIDocumentPickerViewController` con copia del archivo preparado, en `ExportFilePicker`. **Cambio (2026-12-28, T-21):** iba a ser `fileExporter` de SwiftUI, pero deja en los temporales de la app una copia por cada exportación, en contra de RF-37 | Es el selector del sistema (RF-26); avisa de guardado y de cancelado, también al deslizar (RF-30, RF-31), deja cambiar el nombre (CL-15) y resuelve los repetidos (CL-14). Un fallo al copiar lo muestra el propio sistema |
| D-24 | Fallo | Aviso inferior `NoteBanner` en "Exportar notas", 5 s, en el estado | Una alerta presentada mientras se cierra el selector se pierde (spec 014, D-23) |
| D-25 | Éxito | `ExportRoute` entrega el resultado a `NotesAppApp`, que vuelve a "Ajustes" y se lo pasa a `SettingsRoute`; este muestra `NoteBanner` 5 s. Con imágenes omitidas, el aviso tiene una segunda línea | RF-31, RF-32, RF-62. Mismo mecanismo que `lastDeletion` con "Mis notas" |
| D-26 | VoiceOver | "Exportando notas" como efecto; los avisos se anuncian al aparecer en pantalla | El aviso de "Ajustes" llega mientras la pantalla vuelve: un efecto se perdería (RF-66, RF-67) |
| D-27 | Fecha del PDF | `NoteDateFormatter` gana un formato completo, con el 12/24 h del dispositivo | RF-47. Con 12 h será "12 nov 2026, 10:30 a. m.", como en el resto de la app |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Orden en el PDF | Título, categoría y fecha en una línea ("Trabajo · 12 nov 2026, 10:30") y contenido |
| Progreso | El botón "Exportar" muestra un indicador giratorio con "Exportando…"; la lista se atenúa |
| Casillas de la lista | Cuadradas como en la captura; seleccionadas, con el relleno turquesa de la app y marca de verificación |
| Títulos largos en la lista | Hasta 2 líneas |
| Identificadores de UI | `export.row`, `export.selectAll`, `export.count`, `export.button`, `export.back`, `export.banner`, `settings.exportBanner` |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- `feat/015-export-notes` desde `origin/main` (creada; el PR #14 está fusionado).
- Commit de la spec, el plan y las tareas (`docs: add spec 015, plan and tasks`).

### Paso 1 — Prueba de concepto (sin commit)
Código desechable fuera del repo, para confirmar en el simulador lo que más riesgo tiene:
- TextKit fuera del hilo principal: tachado, texto seleccionable y una imagen que salta de página entera.
- Peso del PDF con fotos de 12 megapíxeles en JPEG, y memoria con 100 fotos.
- `.forUploading`: nombres con tildes y emojis, y estructura del .zip.
- `fileExporter`: nombre propuesto, avisos de guardado y cancelado, y volver a "Ajustes" justo después de cerrarse.

Si algo no funciona, cambio la decisión en este plan y te aviso antes de seguir.

**Resultado (2026-12-28), sin cambios en las decisiones:**
- **TextKit fuera del hilo principal:** funciona. El tachado y el subrayado se ven, el texto se puede buscar y una imagen que no cabe pasa entera a la página siguiente.
- **100 fotos distintas de 12 megapíxeles en una nota:** 9 s, 53 MB de memoria máxima y un PDF de 33 MB (la foto original ocupa 6,7 MB).
- **.zip:** 0,7 s para 35 MB; los nombres con tildes y emojis se conservan y los PDF van en una carpeta interior.
- **`fileExporter`:** con `contentTypes:` avisa de guardado y de cancelado, y se puede volver a "Ajustes" justo después. XCUITest puede manejarlo, así que guardar también tendrá prueba de UI.

### Paso 2 — Domain: reglas y contrato (`feat(domain)`)
- D-1 a D-7.
- Pruebas de `NoteExportNaming`: cada carácter no permitido, punto inicial, 100 y 101 caracteres, emojis largos, repetidos con mayúsculas y tildes, CL-4 a CL-9 y la fecha del .zip.
- Pruebas de los casos de uso con un fake.

### Paso 3 — Data: PDF y .zip (`feat(data)`)
- D-8 a D-18 y su factoría en `DataAssembly`.
- Pruebas que abren el PDF con PDFKit: tamaño A4, texto y orden, sin encabezado, varias páginas, imagen en su posición, imagen muy alta en una sola página, imagen pequeña sin ampliar, imagen ilegible.
- Pruebas de archivos: un PDF con una nota, .zip con dos o más, cancelar no deja nada, `discard`, limpieza de restos y dos exportaciones a la vez.
- El formato (negrita, subrayado, tachado, casillas) se comprueba sobre el texto con atributos, antes de dibujar.

### Paso 4 — Presentation: pantalla "Exportar notas" (`feat(presentation)`)
- D-19 a D-24, D-26 y D-27, con los textos nuevos y sus plurales en `Localizable.xcstrings`.
- Previews en ambos temas: sin selección, parcial, todas, sin notas, error, exportando, aviso de fallo, títulos largos y texto grande.
- Pruebas del ViewModel: cada intent; no se puede cambiar la selección ni exportar dos veces durante la preparación; cancelar; cerrar el selector conserva la selección; fallo al preparar y al guardar; una nota que desaparece; borrado de temporales en cada salida; volver a suscribirse a `effects()`.

### Paso 5 — Presentation y NotesApp: "Ajustes" y navegación (`feat(app)`)
- Fila habilitada, aviso (D-25), destino `.export` y casos de uso en `AppContainer`. Van juntos porque cambia el `init` de `SettingsRoute`.
- Pruebas del ViewModel de "Ajustes": singular y plural, con y sin imágenes omitidas, y duración del aviso.

### Paso 6 — Pruebas de UI (`test(app)`)
`ExportUITests`:
- Abrir desde "Ajustes", orden de la lista, y que una nota eliminada no aparezca.
- Seleccionar una, todas y ninguna: contador, texto del botón y "Exportar" habilitado o no.
- Volver sin exportar y entrar de nuevo: nada seleccionado.
- Exportar abre el selector del sistema, y cerrarlo conserva la selección, si XCUITest puede manejar ese selector; si no, queda para la demo.
- Error de carga con `-UITestingLoadFailure`.

Se adaptan las pruebas que esperan atenuada la fila "Exportar notas" y se ejecuta la suite de UI **completa**.

### Paso 7 — Cierre
- Medir los 100 ms y la memoria con 20 notas de 5 fotos de 12 megapíxeles.
- `test-runner` en verde y `architecture-reviewer` sin violaciones.
- Demo manual según la spec.
- Anotar las specs 005, 006, 007, 011, 012, 013 y 014 donde esta las sustituye.
- Actualizar `MEMORY.md` y abrir el PR con `/create-pr`.

## Trazabilidad RF → prueba

| RF | Dónde se prueba |
|---|---|
| RF-1 a RF-3 | UI |
| RF-4, RF-5, RF-16 | Unitarias del ViewModel + previews; RF-5 también UI |
| RF-6 a RF-15 | Unitarias del ViewModel + UI |
| RF-17 a RF-22 | Unitarias del ViewModel y de `NoteExportFileStore` + demo |
| RF-23, RF-24 | Demo |
| RF-25 | Por diseño: hasta el selector solo se escribe en la carpeta temporal; demo |
| RF-26 a RF-28 | Unitarias del ViewModel y de `NoteExportFileStore` + demo |
| RF-29, RF-39 a RF-43 | Unitarias de `NoteExportNaming` |
| RF-30 a RF-35, RF-37 | Unitarias de los ViewModel y de `NoteExportFileStore` + demo |
| RF-36 | Lo garantiza el selector del sistema; demo |
| RF-38 | Por diseño: exportar solo lee; ningún caso de uso de escritura llega a la pantalla |
| RF-44 a RF-62 | Unitarias de `NotePDFRenderer` + demo |
| RF-63 a RF-67 | UI (etiquetas y estado) + demo con VoiceOver |
| RF-68 | Previews con texto grande + demo |

## Riesgos y pendientes
- **TextKit fuera del hilo principal:** es lo primero que se comprueba en el paso 1. La alternativa es maquetar en el hilo principal por páginas, con más riesgo de superar los 100 ms.
- **PDF con el contexto en modo Swift 6 estricto:** los objetos de TextKit no son `Sendable`; se crean y se usan dentro de una sola función.
- **Destino lleno (CL-16):** no se puede provocar en el simulador; el error lo muestra iOS y no llega a la app, así que queda sin probar salvo que se provoque en la demo.
- **iCloud Drive u otros servicios:** el aviso de éxito sale cuando el sistema da el archivo por guardado, aunque aún se esté subiendo.
- **Notas con datos corruptos:** hoy una sola hace fallar toda la lectura; se vería "No se pudieron cargar las notas". No se cambia en esta spec.
- **iPad:** sigue sin simulador; dos ventanas quedan cubiertas solo por pruebas unitarias.
