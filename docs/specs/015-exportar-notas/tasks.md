# Tareas 015 — Exportar notas

**Estado:** aprobadas (2026-12-28).

Desglose del [plan 015](plan.md) (aprobado el 2026-12-28). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** el criterio que se comprueba antes de marcar la tarea. Si no se indica, basta con que el proyecto compile.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-12-28) | Afecta |
|---|---|---|---|
| Spec | Qué se guarda | Un PDF con una nota; un .zip con dos o más | T-11, T-17 |
| Spec | Volver mientras se prepara | Cancela y vuelve a "Ajustes", sin aviso | T-15, T-17 |
| Spec | Falla el PDF de una nota | No se exporta ninguna | T-11 |
| D-4 | Nombres demasiado largos para el sistema | Se cortan a 240 bytes, aunque queden en menos de 100 caracteres (CL-22) | T-04 |
| D-8 | Dónde se generan los PDF | En `Data`, que importa `UIKit` solo en el generador | T-08 |
| D-10 | Aspecto del PDF | Márgenes de 20 mm; título 22 pt, contenido 12 pt, categoría y fecha 10 pt en una línea | T-08 |

---

## Paso 0 — Preparación

- [x] **T-00 · Rama** — *yo*
  `feat/015-export-notes` creada desde `origin/main` (incluye el PR #14).
- [x] **T-01 · Documentos** — *yo* · depende de tu aprobación de estas tareas
  Commit `docs: add spec 015, plan and tasks`.
  **Hecho cuando:** el commit solo contiene los tres documentos.

## Paso 1 — Prueba de concepto (sin commit)

- [x] **T-02 · Comprobar lo arriesgado** — *yo* · D-9, D-13, D-16, D-22, D-23
  Código desechable en el scratchpad, ejecutado en el simulador:
  1. TextKit fuera del hilo principal: tachado y subrayado visibles, texto seleccionable, imagen que pasa entera a la página siguiente.
  2. Peso del PDF con fotos de 12 megapíxeles y memoria máxima con 100 fotos.
  3. .zip del sistema: nombres con tildes y emojis, y carpeta interior.
  4. `fileExporter`: nombre propuesto, avisos de guardado y cancelado, y volver a "Ajustes" justo después de cerrarse.

  **Hecho cuando:** cada punto tiene un resultado anotado en el plan. Si alguno obliga a cambiar una decisión, te aviso antes de seguir.

## Paso 2 — Domain: reglas y contrato (`feat(domain)`)

- [x] **T-03 · Modelos y contrato** — *yo* · depende de T-02 · CL-21 · D-1, D-5, D-6
  `NoteExportDocument`, `NoteExport`, `NoteExportError` y `protocol NoteExporter`.
- [x] **T-04 · Reglas de nombres** — *yo* · depende de T-03 · RF-29, RF-39 a RF-43, CL-4 a CL-9, CL-22 · D-2 a D-4
  `NoteExportNaming`: nombres de los PDF y del .zip.
- [x] **T-05 · Casos de uso** — *yo* · depende de T-03 · D-7
  `PrepareNoteExportUseCase` y `DiscardNoteExportUseCase`.
- [x] **T-06 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-04 y T-05
  - Nombres: cada carácter no permitido, saltos de línea, punto inicial, solo espacios, 100 y 101 caracteres, emojis largos, repetidos con mayúsculas y con tildes escritas de dos formas, "A" + "A" + "A (2)", y sufijo que no pasa del límite de bytes.
  - Nombre del .zip con día y mes de una cifra, y con otro calendario en el dispositivo.
  - Casos de uso con `FakeNoteExporter`.

  **Hecho cuando:** `DomainTests` en verde y commit `feat(domain): add note export rules and use cases`.

## Paso 3 — Data: PDF y .zip (`feat(data)`)

- [x] **T-07 · Texto con formato para el PDF** — *yo* · depende de T-06 · RF-44 a RF-51, RF-57, RF-60 · D-10, D-11
  Título, línea de categoría y fecha, contenido con negrita, subrayado y tachado, tareas y huecos de las imágenes.
- [x] **T-08 · Páginas** — *yo* · depende de T-07 · RF-52 a RF-61, CL-10 a CL-13 · D-9, D-12 a D-15, D-18
  `NotePDFRenderer`: reparto en páginas A4, casillas dibujadas, imágenes leídas página a página y comprobación del PDF al terminar.
- [x] **T-09 · Archivos y .zip** — *yo* · depende de T-08 · RF-21, RF-25, RF-27, RF-28, RF-35, RF-37, CL-17 · D-16 a D-18
  `NoteExportFileStore`: carpeta propia por exportación, .zip, cancelación, `discard` y limpieza de restos en la primera exportación.
- [x] **T-10 · Ensamblado** — *yo* · depende de T-09
  `DataAssembly.makeNoteExporter(images:directory:)`.
- [x] **T-11 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-10
  - PDF, abierto con PDFKit: A4 vertical; texto en orden y que se puede buscar; sin encabezado; con y sin categoría; varias páginas; nota solo con título.
  - Formato: atributos de negrita, subrayado, tachado y tarea completada.
  - Imágenes: en su posición; ancha, muy alta y pequeña; con transparencia; ilegible sin hueco y con `hasMissingImages`; nota cuya única parte es una imagen ilegible.
  - Archivos: un PDF con una nota; .zip con dos y con nombres con tildes y emojis; fallo de una nota ⇒ no queda nada; cancelar ⇒ `nil` y no queda nada; `discard`; restos de otro arranque; dos exportaciones a la vez.

  **Hecho cuando:** `DataTests` en verde, la app compila y commit `feat(data): generate note pdfs and zip`.

## Paso 4 — Presentation: pantalla "Exportar notas" (`feat(presentation)`)

- [x] **T-12 · Textos y fecha** — *yo* · depende de T-11 · RF-4, RF-5, RF-14, RF-32, RF-33, RF-47, RF-62, RF-66 · D-27
  Claves nuevas en `Localizable.xcstrings`, con plurales e insertando solo esas; `ExportStrings`, `ExportAccessibilityID` y formato completo en `NoteDateFormatter`.
- [x] **T-13 · Estado y contrato MVI** — *yo* · depende de T-12 · D-19, D-20
  `ExportState`, `ExportIntent` y `ExportEffect`.
- [x] **T-14 · ViewModel: lista y selección** — *yo* · depende de T-13 · RF-4 a RF-16, CL-1, CL-19, CL-20 · D-21
- [x] **T-15 · ViewModel: exportar** — *yo* · depende de T-14 · RF-17 a RF-22, RF-26 a RF-28, RF-30 a RF-38, CL-18, CL-21 · D-1, D-20, D-22, D-24
  Preparar, cancelar, guardar, cerrar el selector y fallos. Se borran los temporales en cada salida.
- [x] **T-16 · Pantalla** — *yo* · depende de T-13 · RF-3 a RF-18, RF-63 a RF-65, RF-68
  `ExportScreen` según la captura de Android, con previews en ambos temas: sin selección, parcial, todas, sin notas, error, exportando, aviso de fallo, títulos largos y texto grande.
- [x] **T-17 · Ruta** — *yo* · depende de T-15 y T-16 · RF-21, RF-26, RF-30 a RF-34, RF-66, RF-67 · D-22, D-23, D-26
  `ExportRoute`: selector del sistema, efectos y cancelación al desaparecer.
- [x] **T-18 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-17
  - Lista: carga, vacía, error, "Sin título", orden, y una nota que desaparece con y sin selección.
  - Selección: cada intent, y el paso entre "Seleccionar todas" y "Quitar selección".
  - Exportar: durante la preparación no se cambia la selección ni se exporta otra vez; documentos con categoría, fecha y nombres correctos; una nota editada después no cambia lo exportado.
  - Salidas: cancelar con la flecha y al desaparecer; cerrar el selector; fallo al preparar y al guardar; éxito con y sin imágenes omitidas; en todas se borran los temporales.
  - Duración del aviso con `ManualClock`, textos en singular y plural, fecha en 12 y 24 h, y volver a suscribirse a `effects()`.

  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): add export notes screen`.

## Paso 5 — "Ajustes" y navegación (`feat(app)`)

Va en un solo commit, porque cambia el `init` de `SettingsRoute`.

- [x] **T-19 · Fila y aviso** — *yo* · depende de T-18 · RF-1, RF-2, RF-31, RF-32, RF-62, RF-67 · D-25, D-26
  Fila "Exportar notas" habilitada, y aviso de 5 s con segunda línea si se omitieron imágenes. Previews con cada aviso.
- [x] **T-20 · Composición** — *yo* · depende de T-19 · RF-2, RF-3, RF-31 · D-19, D-25
  `NotesDestination.export`, casos de uso en `AppContainer` y resultado de la exportación en `NotesAppApp`.
- [x] **T-21 · Comprobación en el simulador** — *yo* · depende de T-20
  Exportar una y varias notas, abrir los archivos y comparar la pantalla con la captura.
- [x] **T-22 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-20
  ViewModel de "Ajustes": abrir la pantalla, aviso en singular y plural, con y sin imágenes omitidas, duración, y dos exportaciones seguidas.
  **Hecho cuando:** las unitarias de los tres targets en verde, la app compila y commit `feat(app): wire note export and settings row`.

## Paso 6 — Pruebas de UI (`test(app)`)

- [x] **T-23 · `ExportUITests`** — *test-writer* · depende de T-22
  - Abrir desde "Ajustes" y volver; orden de la lista; una nota eliminada no aparece.
  - Seleccionar una, todas y ninguna: contador, "Seleccionar todas" o "Quitar selección" y botón "Exportar".
  - Salir y volver a entrar: nada seleccionado.
  - Exportar y cerrar el selector: se conserva la selección, si XCUITest puede manejar el selector; si no, se anota y queda para T-27.
  - Error de carga con `-UITestingLoadFailure`.
- [x] **T-24 · Adaptar las existentes** [P] — *test-writer* · depende de T-22
  `NoteColorUITests` espera atenuada la fila "Exportar notas".
- [ ] **T-25 · Suite completa** — *test-runner* · depende de T-23 y T-24
  Con el `iPhone Duo` plegado. Una prueba que falle se repite sola y se compara con `main` antes de darla por ajena.
  **Hecho cuando:** suite en verde, salvo las intermitentes ya conocidas, y commit `test(app): cover note export flows`.
  **Resultado (2026-12-28), sin cerrar:** 143 pruebas, 5 saltadas y 5 fallos. Dos pasaron al repetirlas en `iPhone Duo` (menú ⋯ y búsqueda al cambiar de vista). Tres de `NoteSearchUITests` fallan siempre: al tocar un resultado con el teclado abierto, la nota no se abre. Dos de las tres se probaron en `main` y fallan igual.

## Paso 7 — Cierre

- [x] **T-26 · Rendimiento y arquitectura** — *yo* + *architecture-reviewer* · depende de T-25
  Medir bloqueos de la interfaz y memoria con 20 notas de 5 fotos de 12 megapíxeles. El revisor responde "Sin violaciones de arquitectura".
  **Resultado (2026-12-28):** bloqueo máximo de 49 ms al preparar y 121 MB de pico; unos 220 ms al abrirse el selector del sistema. El revisor no halló violaciones de capas; se corrigieron el selector que no llega a abrirse y la selección perdida al fallar una lectura.
- [ ] **T-27 · Demo manual** — *tú* (con *yo*) · depende de T-26
  Según los criterios de finalización de la spec. Además:
  - Guardar en "En mi iPhone", cambiar el nombre propuesto y repetir un nombre que ya exista.
  - Volver con el gesto desde el borde durante una exportación larga.
  - Pasar la app a segundo plano a mitad de una exportación y volver.
  - VoiceOver, texto grande, y plegar y desplegar el `iPhone Duo`.
  **Estado (2026-12-29):** el PR se abre a petición del usuario antes de confirmar la demo.
- [x] **T-28 · Specs anteriores** — *yo* · depende de T-27
  Anotar las specs 005, 006, 007, 011, 012, 013 y 014 donde esta las sustituye. Commit `docs: note export changes in earlier specs`.
- [x] **T-29 · Memoria y PR** — *yo* · depende de T-28
  Actualizar `MEMORY.md` (también que la spec 014 ya está fusionada) y abrir el PR hacia `main` con `/create-pr`.

## Cobertura de RF

| RF | Implementación | Prueba |
|---|---|---|
| RF-1, RF-2 | T-19, T-20 | T-22, T-23 |
| RF-3 | T-16, T-20 | T-18, T-23 |
| RF-4 a RF-16 | T-14, T-16 | T-18, T-23 |
| RF-17 a RF-22 | T-09, T-15, T-17 | T-11, T-18, T-27 |
| RF-23, RF-24 | T-15 | T-27 |
| RF-25 | T-09 | T-11, T-27 |
| RF-26 a RF-28 | T-09, T-15, T-17 | T-11, T-18, T-27 |
| RF-29, RF-39 a RF-43 | T-04 | T-06 |
| RF-30 a RF-35, RF-37 | T-09, T-15, T-17, T-19 | T-11, T-18, T-22, T-27 |
| RF-36 | T-17 (selector del sistema) | T-27 |
| RF-38 | T-15 | T-26, T-27 |
| RF-44 a RF-61 | T-07, T-08 | T-11, T-27 |
| RF-62 | T-09, T-15, T-19 | T-11, T-18, T-22 |
| RF-63 a RF-67 | T-16, T-17, T-19 | T-18, T-23, T-27 |
| RF-68 | T-16 | Previews, T-27 |
