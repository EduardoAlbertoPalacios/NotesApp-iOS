# Tareas 010 — Imágenes en las notas

Desglose del [plan 010](plan.md) (aprobado el 2026-12-10). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** criterio que se comprueba antes de marcarla. Si no se indica, basta con que el paquete compile.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-12-10) | Afecta |
|---|---|---|---|
| D-1, D-2 | Cómo se representa la imagen | `NoteBlock.image(NoteImage)` con id y tamaño en píxeles; en el editor, una línea `NoteLineKind.image` con solo U+FFFC | T-01, T-02 |
| D-3, D-4 | Reglas de inserción y edición | `NoteImages` (`insert`, `remove`, `normalize`), reglas puras en `Domain` | T-03, T-04 |
| D-8 | Dónde se guardan los bytes | Un archivo por imagen en `Application Support/NoteImages`, sin recomprimir | T-09, T-10 |
| D-12 | Cómo se dibuja en el editor | Adjunto que reserva el hueco y un `UIImageView` superpuesto, como las casillas | T-15 |
| D-17 | Permiso de cámara | `INFOPLIST_KEY_NSCameraUsageDescription` en el `.pbxproj` (aprobado por el usuario) | T-26 |
| D-24 | Cuándo se borran los archivos | Al cerrar el aviso de "Deshacer" sin recuperar la nota, y la limpieza de huérfanos al arrancar | T-22 |
| — | Aspecto | 8 pt de separación y esquinas de 12 pt; textos de error y de permiso del plan (aprobados) | T-15, T-17, T-26 |

---

## Paso 0 — Preparación

- [x] **T-00 · Documentos** — *yo*
  La rama `feat/010-note-images` ya existe desde `main`. Hacer el commit `docs: add spec 010, plan and tasks`.
  **Hecho cuando:** `git status` está limpio.

## Paso 1 — Domain (`feat(domain)`)

- [x] **T-01 · Modelo** — *yo* · RF-26, RF-27 · D-1
  - `public struct NoteImageID: Hashable, Sendable` (envuelve un `UUID`) y `public struct NoteImage: Hashable, Sendable` con `id`, `pixelWidth` y `pixelHeight`.
  - `NoteBlock.image(NoteImage)`.
  - Completar los `switch` que dejen de compilar: `SampleNotes`, `NoteSearch` (T-05), `NoteDraft+Cleaned` (T-05) y `NoteChecklist`.
- [x] **T-02 · Línea de imagen en `NoteContent`** — *yo* · depende de T-01 · RF-36 a RF-40 · D-2
  `NoteLineKind.image(NoteImage)`. `NoteContent(blocks:)` convierte cada `.image` en una línea `"\u{FFFC}"` sin formato. `.blocks` convierte esa línea otra vez en `.image`. `isTask` sigue valiendo `false` para una imagen.
- [x] **T-03 · `NoteImages.insert` y `remove`** — *yo* · depende de T-02 · RF-16 a RF-25, RF-33, RF-43 · D-3
  - `insert(_:at cursor: Int?, in content:) -> (content: NoteContent, cursor: Int)`:
    - si el cursor está en medio de un párrafo, lo parte y cada parte conserva su formato;
    - si está al principio o al final del párrafo, no crea líneas vacías;
    - con el cursor en una tarea o `nil`, la imagen va al final;
    - si no hay una línea de texto detrás de la imagen, se crea vacía, y el cursor queda al principio de esa línea.
  - `remove(_ id: NoteImageID, from:) -> NoteContent`.
- [x] **T-04 · Normalización y borrado** — *yo* · depende de T-03 · RF-31, RF-34, RF-42 · D-4
  - `NoteImages.normalize(_:)`:
    - el texto escrito en una línea de imagen pasa a una línea de texto debajo;
    - un U+FFFC suelto en una línea de texto se elimina;
    - las líneas de imagen no llevan formato.
  - `NoteChecklist.deleteBackward(atStartOf:)`: si la línea anterior es una imagen, la borra.
  - `applyEdit`: si se quita un U+FFFC, la línea de imagen desaparece, y siempre normaliza al final.
- [x] **T-05 · Nota vacía y búsqueda** [P] — *yo* · depende de T-01 · RF-46, RF-51 · D-5
  `NoteDraft.cleanedBlocks` conserva los bloques `.image`, y un bloque `.image` cuenta como contenido. `NoteSearch` deja fuera las imágenes del texto buscable.
- [x] **T-06 · Repositorio y casos de uso** [P] — *yo* · depende de T-01 · RF-48, RF-52 a RF-56 · D-6, D-7
  - `NoteImageError` (`.unreadable`, `.notEnoughSpace`, `.notFound`, `.storage`) y `NoteImageRepository`.
  - Casos de uso `ImportNoteImageUseCase`, `LoadNoteImageDataUseCase`, `DeleteNoteImagesUseCase(for:)` y `PurgeUnusedNoteImagesUseCase`; este último usa `NoteRepository` y `NoteImageRepository`.
  - Todos con typed throws.
- [x] **T-07 · Pruebas de Domain** — *test-writer* · depende de T-02 a T-06
  - **Conversión de contenido:** ida y vuelta entre bloques y líneas con imágenes.
  - **`insert`:**
    - en cada posición: principio, medio y final de un párrafo, y en una tarea;
    - con `nil` y con el contenido vacío;
    - el formato se conserva al partir un párrafo ("Llamar mañana", CL-15);
    - varias imágenes seguidas;
    - el cursor queda donde debe.
  - **`remove` y `normalize`:** los casos de T-04.
  - **Borrado:**
    - con la tecla de borrar tras una imagen;
    - con una selección que incluye imágenes;
    - aplicar negrita a una selección con una imagen.
  - **`NoteUndo`:** deshacer una inserción vuelve a unir el párrafo (CL-19).
  - **`NoteDraft` y búsqueda:**
    - una nota con solo una imagen no está vacía;
    - una nota con solo imagen vacía tras quitarla (CL-2);
    - la búsqueda ignora las imágenes.
  - **Casos de uso:** con fakes de `NoteImageRepository` y `NoteRepository`, incluida la limpieza, que conserva las imágenes de todas las notas guardadas.
- [x] **T-08 · Cierre del paso 1** — *test-runner* + *yo*
  **Hecho cuando:** `DomainTests` está en verde, el resto del paquete y la app compilan, y está hecho el commit `feat(domain): add note images model and rules`.

## Paso 2 — Data (`feat(data)`) · puede ir en paralelo con el paso 3

- [x] **T-09 · Bloque de imagen en el JSON** — *yo* · depende de T-08 · RF-45 · D-10
  `NoteBlocksCoder` añade `kind: "image"` con `imageID`, `width` y `height`. Un bloque de imagen incompleto da el mismo `AppError` de datos dañados que hoy.
- [x] **T-10 · `NoteImageFileStore`** — *yo* · depende de T-08 · RF-29, RF-52, RF-54 · D-8, D-9
  - `actor` `internal` que guarda cada imagen en un directorio inyectado.
  - Al importar:
    - valida con `CGImageSource`;
    - de un GIF de varios fotogramas guarda el primero como PNG;
    - calcula el tamaño teniendo en cuenta la orientación EXIF.
  - Traduce los errores de `FileManager`: falta de espacio ⇒ `.notEnoughSpace`; archivo inexistente ⇒ `.notFound`; el resto ⇒ `.storage`.
  - `DataAssembly.makeNoteImageRepository(directory:)`, con `Application Support/NoteImages` como valor por defecto.
- [x] **T-11 · Pruebas de Data** — *test-writer* · depende de T-09 y T-10
  - **Importar:** PNG, JPEG y HEIC; GIF animado ⇒ PNG de un fotograma; orientación EXIF ⇒ ancho y alto girados; datos basura ⇒ `.unreadable`.
  - **Leer, borrar y listar:** un id inexistente ⇒ `.notFound`.
  - **Traducción de errores:** como función pura.
  - **JSON:** ida y vuelta de bloques de imagen; un bloque incompleto da error; el JSON de una nota de antes (sin imágenes) se decodifica igual.

  Todo en un directorio temporal que la prueba borra al terminar.
- [x] **T-12 · Cierre del paso 2** — *test-runner* + *yo*
  **Hecho cuando:** `DataTests` está en verde y está hecho el commit `feat(data): store note images as files`.

## Paso 3 — Editor (`feat(presentation)`) · puede ir en paralelo con el paso 2

- [x] **T-13 · Estado e intents** — *yo* · depende de T-08 · RF-52 a RF-55, RF-58 · D-19
  - `NoteEditorIntent`:
    - `.imageButtonTapped`
    - `.imagePicked(Data)`
    - `.imagePasted(Data)`
    - `.cameraPermissionDenied`
    - `.deleteImageTapped(NoteImageID)`
    - `.imageAlertDismissed`
  - `NoteEditorState`:
    - `isImageSourceDialogPresented`
    - `imageAlert: NoteImageMessage?`, con los casos `.unreadable`, `.notEnoughSpace` y `.cameraDenied`.
- [x] **T-14 · Flujo en `NoteEditorViewModel`** — *yo* · depende de T-13 · RF-16 a RF-25, RF-31 a RF-41, RF-44 · D-19 a D-21
  - **Al recibir una imagen** (elegida o pegada):
    1. importarla con `ImportNoteImageUseCase`;
    2. cerrar el grupo de deshacer abierto;
    3. aplicar `NoteImages.insert`, con el cursor del contenido o `nil` si el foco está en el título o en ningún campo;
    4. registrar un paso propio;
    5. pedir el guardado automático.
  - **Si la importación falla:** `imageAlert` y la nota sin cambios.
  - **`.deleteImageTapped`:** `NoteImages.remove` y un paso propio.
  - **Cancelación:** no cambia el estado.
  - **Inyección:** `ImportNoteImageUseCase` entra por el `init`.
- [x] **T-15 · Imagen dentro del contenido** — *yo* · depende de T-02 · RF-26 a RF-28, RF-35, RF-56, RF-57, RF-59, RF-60 · D-12, D-14, D-21, D-22
  - **Adjunto:** en `NoteText+UIKit`, cada línea de imagen lleva un `NSTextAttachment` que solo reserva el hueco: ancho `min(ancho del contenido, píxeles / escala)`, alto proporcional y 8 pt de separación.
  - **Vista superpuesta:** `NoteContentView` coloca un `UIImageView` sobre cada hueco, con esquinas de 12 pt, un menú contextual con "Eliminar imagen" y accesibilidad con la etiqueta "Imagen" y la acción "Eliminar imagen". Tocar la imagen no hace nada.
  - **Carga fallida:** se ve el recuadro "Imagen no disponible".
  - **Identificadores:** `NoteEditorAccessibilityID.image(index)`.
- [x] **T-16 · `NoteImageLoader`** [P] — *yo* · depende de T-06 · RNF de respuesta y desplazamiento · D-13
  `@MainActor final class`, que lo comparten el editor y las tarjetas:
  - pide los bytes con `LoadNoteImageDataUseCase`;
  - reduce la imagen con `CGImageSourceCreateThumbnailAtIndex` en una función `@concurrent`;
  - guarda el resultado en un `NSCache` por id y ancho en píxeles;
  - devuelve `nil` si falla.

  Llega a la vista por el `Environment`, desde `AppContainer`.
- [x] **T-17 · Origen de la imagen** — *yo* · depende de T-13 · RF-1 a RF-12, RF-29, RF-30 · D-15 a D-17
  - **Diálogo:** el botón "Imagen" abre un `confirmationDialog` con "Fototeca" y "Cámara"; "Cámara" solo aparece si hay cámara.
  - **Fototeca:** `PHPickerViewController` (`.images`, límite 1) en un `UIViewControllerRepresentable`. Carga la imagen con `loadDataRepresentation(forTypeIdentifier:)` y envía `.imagePicked`.
  - **Cámara:**
    - comprueba `AVCaptureDevice.authorizationStatus`;
    - si el permiso está denegado, envía `.cameraPermissionDenied`;
    - si no, abre `UIImagePickerController(.camera)` y codifica la foto con `jpegData(0.9)`.
  - **Alerta de error:** los textos del plan, y "Abrir Ajustes" con `openSettingsURLString`.
- [x] **T-18 · Pegar** [P] — *yo* · depende de T-13 · RF-13 a RF-15 · D-18
  - **Contenido:** `FormattedUITextView.paste(_:)` y `canPerformAction`. Toma los bytes del primer tipo disponible (HEIC, PNG, JPEG, GIF) y envía `.imagePasted`; el texto sigue pegándose sin formato.
  - **Título:** `TitleTextView` ignora un portapapeles que solo tiene imagen.
- [x] **T-19 · Textos y previews** [P] — *yo* · depende de T-15 y T-17
  - **Textos:** en `Localizable.xcstrings`, solo las claves nuevas: "Fototeca", "Cámara", "Imagen", "Eliminar imagen", "Imagen no disponible", los tres mensajes de error y "Abrir Ajustes".
  - **Previews del editor:**
    - imagen en medio, al principio y al final del contenido;
    - imagen no disponible;
    - alerta de espacio;
    - modo oscuro;
    - texto grande.
- [x] **T-20 · Pruebas del editor** — *test-writer* · depende de T-14, T-16 y T-18
  **ViewModel** (con `ManualClock` y fakes):
  - insertar desde el selector y desde un pegado en cada posición, incluidas una tarea, el título y sin foco;
  - errores `.unreadable` y `.notEnoughSpace`, y el permiso de cámara denegado, que dejan la nota igual;
  - borrar desde el menú;
  - deshacer y rehacer la inserción y el borrado;
  - la inserción no se agrupa con el texto escrito antes ni después;
  - guardado automático;
  - re-suscribirse a `effects()`.

  **`NoteImageLoader`:** usa la caché y devuelve `nil` si falla. **Pegar:** la elección del tipo del portapapeles como función pura.
- [x] **T-21 · Cierre del paso 3** — *test-runner* + *yo*
  **Hecho cuando:** `PresentationTests` está en verde y está hecho el commit `feat(presentation): insert images in the note editor`.

## Paso 4 — "Mis notas" (`feat(presentation)`)

- [x] **T-22 · Archivos al borrar y al arrancar** — *yo* · depende de T-21 · RF-47, RF-48 · D-24
  - **Borrado definitivo:** `NoteListViewModel` recibe `DeleteNoteImagesUseCase` y lo llama con la copia de la nota cuando el aviso se cierra sin recuperarla: por tiempo, al abrir otra pantalla o al pasar a segundo plano. Nunca lo llama al tocar "Deshacer".
  - **Limpieza al arrancar:** `PurgeUnusedNoteImagesUseCase` se ejecuta en `start()`, después de sembrar las notas y antes de observarlas.
  - **Fallos:** un fallo de borrado no cambia el estado; se descarta con un comentario.
- [x] **T-23 · Imágenes en la tarjeta** [P] — *yo* · depende de T-16 · RF-49, RF-50, RF-59 · D-23
  `NoteCardView` dibuja los bloques `.image` en su sitio, con `aspectRatio` según el tamaño guardado, ajustados al ancho de la tarjeta y cargados con `NoteImageLoader`. Mientras cargan, se ve un fondo neutro; si fallan, el recuadro "Imagen no disponible". VoiceOver los lee como "Imagen" dentro de la etiqueta de la tarjeta. Añadir previews de tarjetas con imágenes.
- [x] **T-24 · Pruebas de "Mis notas"** — *test-writer* · depende de T-22 y T-23
  - Se borran los archivos al caducar el aviso, al abrir otra nota y al pasar a segundo plano.
  - No se borran al tocar "Deshacer".
  - La limpieza al arrancar conserva las imágenes de las notas guardadas.
  - Un fallo de borrado no cambia el estado.
  - La etiqueta de accesibilidad de una tarjeta con imagen incluye "Imagen".
- [x] **T-25 · Cierre del paso 4** — *test-runner* + *yo*
  **Hecho cuando:** `PresentationTests` está en verde y está hecho el commit `feat(presentation): show note images in the note list`.

## Paso 5 — App (`feat(app)`)

- [x] **T-26 · Ensamblado y permiso** — *yo* · depende de T-12 y T-25 · RF-8, RF-11
  - **`AppContainer`:**
    - repositorio de imágenes, con un directorio temporal propio con `-UITesting`;
    - los casos de uso nuevos;
    - el `NoteImageLoader` en el `Environment`.
  - **Permiso de cámara:** `INFOPLIST_KEY_NSCameraUsageDescription` en las dos configuraciones del target (Debug y Release) y su traducción en `NotesApp/InfoPlist.xcstrings` ("Para hacer fotos y añadirlas a tus notas.").

  **Hecho cuando:** la app compila, se abre en el simulador y el diálogo de "Imagen" aparece sin "Cámara". Commit `feat(app): wire note images`.

## Paso 6 — Pruebas de UI (`test(app)`)

- [x] **T-27 · `NoteImagesUITests`** — *test-writer* · depende de T-26
  El proceso de pruebas pone una imagen en `UIPasteboard.general`. Flujos:
  - pegar en medio de un párrafo: el párrafo se parte y la imagen aparece en el editor y en la tarjeta (CL-15);
  - pegar con el cursor en el título: no cambia nada (CL-18);
  - borrar con la tecla de borrar y con el menú "Eliminar imagen";
  - deshacer y rehacer la inserción (CL-9);
  - una nota con solo una imagen aparece en "Mis notas" (CL-1);
  - eliminar una nota con imagen y recuperarla con "Deshacer" (CL-8);
  - diálogo de origen sin "Cámara" en el simulador (CL-11);
  - elegir la primera foto de la fototeca del simulador.
- [x] **T-28 · Cierre del paso 6** — *test-runner* + *yo*
  **Hecho cuando:** `NotesAppUITests` completo está en verde (cambian el editor y la tarjeta) y está hecho el commit `test(app): cover note images flows`.

## Paso 7 — Cierre

- [x] **T-29 · Revisión de arquitectura** — *architecture-reviewer*
  **Hecho cuando:** responde "Sin violaciones de arquitectura" o se corrigen sus hallazgos. Además, `swift format lint` está limpio en el código nuevo.
- [ ] **T-30 · Demo manual** — *tú*
  - **Simulador `iPhone Duo`, en modo claro y oscuro:** los flujos de los criterios de finalización de la spec, con VoiceOver y texto grande.
  - **Notas de antes:** las guardadas antes de esta funcionalidad se abren igual que antes.
  - **Formatos especiales:** un GIF animado y una Live Photo se insertan como imagen fija.
  - **iPhone físico:** hacer una foto con la cámara; denegar el permiso, ver la alerta y abrir Ajustes; concederlo y volver (CL-12).
- [ ] **T-31 · Memoria y PR** — *yo*
  Actualizar `MEMORY.md` y abrir el PR hacia `main` con `/create-pr`.

## Cobertura de RF

| RF | Implementación | Prueba |
|---|---|---|
| RF-1 a RF-7 | T-17 | T-27 |
| RF-8 a RF-12 | T-17, T-26 | T-20 (permiso denegado), T-30 |
| RF-13 a RF-15 | T-18 | T-20, T-27 |
| RF-16 a RF-25 | T-03, T-14 | T-07, T-20, T-27 |
| RF-26 a RF-28 | T-15 | T-19 (previews), T-27 |
| RF-29, RF-30 | T-10, T-17 | T-11, T-30 |
| RF-31 a RF-35 | T-04, T-14, T-15 | T-07, T-20, T-27 |
| RF-36 a RF-41 | T-02, T-14 | T-07, T-20, T-27 |
| RF-42, RF-43 | T-03, T-04 | T-07 |
| RF-44 a RF-46 | T-05, T-09, T-14 | T-07, T-11, T-20, T-27 |
| RF-47, RF-48 | T-22 | T-24, T-27 |
| RF-49, RF-50 | T-23 | T-24, T-27 |
| RF-51 | T-05 | T-07 |
| RF-52 a RF-55 | T-10, T-14, T-17 | T-11, T-20 |
| RF-56, RF-57 | T-15, T-23 | T-19, T-20 |
| RF-58 | T-14 | T-20 |
| RF-59 a RF-61 | T-15, T-23 | T-24, T-30 |
