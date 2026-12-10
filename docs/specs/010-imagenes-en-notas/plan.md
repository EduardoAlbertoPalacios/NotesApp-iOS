# Plan 010 — Imágenes en las notas

Implementa la [spec 010](spec.md) (aprobada el 2026-12-10). Sigue `CLAUDE.md` y `.claude/rules/`. Toca los cuatro módulos y la app:

- **`Domain`:** modelo de imagen, reglas puras de inserción y borrado, protocolo de repositorio y casos de uso.
- **`Data`:** archivos de imagen en disco y bloque de imagen en el JSON.
- **`Presentation`:** editor, tarjetas y aviso de "Deshacer".
- **`NotesApp`:** ensamblado y permiso de cámara.

No hay `VersionedSchema` nuevo. Las imágenes son archivos aparte, y la nota solo guarda una referencia dentro del JSON de bloques que ya existe, igual que hicieron las specs 006 y 007.

## Decisiones técnicas

### Modelo (`Domain`)

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Qué guarda la nota | `NoteImage { id: NoteImageID, pixelWidth: Int, pixelHeight: Int }` y un caso nuevo `NoteBlock.image(NoteImage)`. `NoteImageID` envuelve un `UUID`. Los bytes de la imagen no van en la nota | La nota sigue siendo ligera (se carga entera para "Mis notas" y para las instantáneas de deshacer). Con el tamaño guardado, el editor y la tarjeta reservan el alto correcto antes de cargar la imagen, así que nada salta al aparecer (RF-26, RF-27, RF-50) |
| D-2 | La imagen en el contenido editable | `NoteLineKind.image(NoteImage)`: una línea propia cuyo texto es solo el carácter U+FFFC (`\u{FFFC}`, el "object replacement character"). `NoteContent(blocks:)` y `.blocks` la convierten de bloque a línea y al revés | Encaja en el modelo de la spec 007 (`NoteContent` = un `NoteText` + un tipo por línea). Los offsets UTF-16 siguen coincidiendo con los del `UITextView`, y la imagen ocupa exactamente un carácter. Las instantáneas de `NoteUndo` guardan el contenido, así que incluyen las imágenes sin código nuevo (RF-36 a RF-40) |
| D-3 | Reglas de inserción | `NoteImages`, un `enum` sin casos con funciones `static` puras (como `NoteChecklist`). `insert(_ image:, at cursor:, in content:)` devuelve el contenido nuevo y el cursor: <ul><li>en un párrafo, parte la línea en el cursor y coloca la imagen entre las dos partes, cada una con su formato. No crea una línea vacía si el cursor está al principio o al final del párrafo (RF-16 a RF-18, CL-3, CL-15);</li><li>en una tarea, o sin cursor en el contenido, la añade al final (RF-19 a RF-21, CL-16, CL-17).</li></ul>Detrás de la imagen siempre hay una línea de texto: si no existe, se crea vacía, y el cursor queda al principio de esa línea (RF-22, RF-23, CL-4) | Son reglas sin estado que se prueban sin UI. El ViewModel las usa directamente, como permite `CLAUDE.md` |
| D-4 | Reglas de edición | `NoteImages.normalize(_:)`, que se aplica tras cada edición del contenido: <ul><li>una línea de imagen solo contiene U+FFFC; si alguien escribe en ella, ese texto pasa a una línea de texto debajo;</li><li>un U+FFFC que aparezca en una línea de texto (por ejemplo, por un pegado) se elimina;</li><li>las líneas de imagen no llevan formato (RF-42).</li></ul>`NoteChecklist.deleteBackward(atStartOf:)` (ya existe) gana un caso: borrar al principio de la línea que sigue a una imagen borra la imagen (RF-31). Si `applyEdit` quita un U+FFFC, la línea de imagen desaparece (RF-34) | El `UITextView` solo ve texto. Estas reglas garantizan que la imagen sea siempre una línea entera, sea cual sea la edición |
| D-5 | Nota vacía y búsqueda | `NoteDraft.cleanedBlocks` conserva los bloques de imagen, y un bloque de imagen cuenta como contenido (RF-46, CL-1, CL-2). `NoteSearch` no incluye las líneas de imagen en el texto buscable (RF-51, CL-14) | Cambios pequeños en reglas que ya existen |
| D-6 | Repositorio de imágenes | Protocolo `NoteImageRepository: Sendable` con estos métodos: <ul><li>`importImage(_ data: Data) async throws(NoteImageError) -> NoteImage`</li><li>`imageData(for: NoteImageID) async throws(NoteImageError) -> Data`</li><li>`delete(_ ids: Set<NoteImageID>) async throws(AppError)`</li><li>`storedIDs() async throws(AppError) -> Set<NoteImageID>`</li></ul>`NoteImageError`: `.unreadable`, `.notEnoughSpace`, `.notFound`, `.storage` | Typed throws, como pide `.claude/rules/manejo-de-errores.md`. Los casos de error corresponden a los mensajes de RF-52 a RF-57 |
| D-7 | Casos de uso | <ul><li>`ImportNoteImageUseCase`</li><li>`LoadNoteImageDataUseCase`</li><li>`DeleteNoteImagesUseCase(for note: Note)`: borra los archivos de las imágenes de esa nota</li><li>`PurgeUnusedNoteImagesUseCase`: borra los archivos que no aparecen en ninguna nota guardada. Usa `NoteRepository` y `NoteImageRepository`</li></ul> | Un `struct` por acción, como el resto de `Domain` |

### Almacenamiento (`Data`)

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-8 | Dónde se guardan las imágenes | `actor NoteImageFileStore: NoteImageRepository` (`internal`), con un archivo por imagen en `Application Support/NoteImages/<uuid>.<ext>`. Guarda los bytes originales (HEIC, JPEG, PNG) sin recomprimir. En pruebas y con `-UITesting`, usa un directorio temporal | La spec no reduce las imágenes (fuera de alcance). Un `actor` saca la E/S de archivos del hilo principal. No es SwiftData, así que no va en el `@ModelActor`. Guardar las imágenes como `Data` dentro de SwiftData haría pesadas todas las consultas de notas |
| D-9 | Validación y casos especiales | Con ImageIO (`CGImageSource`): <ul><li>si los datos no se decodifican, devuelve `.unreadable` (RF-52);</li><li>si son un GIF con más de un fotograma, guarda el primero como PNG (RF-29);</li><li>lee el ancho y el alto en píxeles teniendo en cuenta la orientación EXIF.</li></ul>Si el sistema responde con `NSFileWriteOutOfSpaceError` o `ENOSPC`, devuelve `.notEnoughSpace` (RF-54) | ImageIO no depende de UIKit. Ningún error de `FileManager` sale de `Data` |
| D-10 | El bloque en el JSON | `NoteBlocksCoder` gana `kind: "image"` con `imageID`, `width` y `height`. Un bloque desconocido o incompleto da el mismo `AppError` que hoy | Sin esquema nuevo: las notas antiguas no tienen bloques de imagen y se leen igual (criterio de finalización) |
| D-11 | Ensamblado | `DataAssembly.makeNoteImageRepository(directory:)` | Único punto de entrada de `Data`, como pide `CLAUDE.md` |

### Editor (`Presentation`)

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-12 | Cómo se dibuja la imagen | El carácter U+FFFC lleva un `NSTextAttachment` sin imagen que solo reserva el espacio: el ancho del contenido o el de la propia imagen si es menor, con el alto proporcional (RF-26 a RF-28). Encima, en `NoteContentView`, un `UIImageView` se coloca sobre ese hueco, con el mismo mecanismo que ya usan las casillas de las tareas | El texto sigue siendo el que manda en el `UITextView`. La vista superpuesta puede tener menú contextual y su propio elemento de accesibilidad, y la selección de texto no la tapa |
| D-13 | Carga y caché | `NoteImageLoader` (`@MainActor`, lo comparten el editor y las tarjetas) pide los bytes a `LoadNoteImageDataUseCase` y los reduce al tamaño de pantalla con `CGImageSourceCreateThumbnailAtIndex` en una función `@concurrent`. Guarda el resultado en un `NSCache` por id y ancho | RNF de respuesta y desplazamiento: decodificar una foto de 12 MP a tamaño completo en el hilo principal bloquearía la interfaz. La caché evita repetir el trabajo al volver a "Mis notas" |
| D-14 | Imagen dañada | Si la carga falla (`.notFound`, `.unreadable`), se muestra un recuadro con "Imagen no disponible" del mismo tamaño reservado (RF-56, RF-57, CL-13) | La nota sigue editable a su alrededor |
| D-15 | Botón "Imagen" | Un `confirmationDialog` con "Fototeca" y "Cámara". "Cámara" solo aparece si `UIImagePickerController.isSourceTypeAvailable(.camera)` (RF-1 a RF-3, CL-11) | Componentes del sistema, sin dependencias nuevas |
| D-16 | Fototeca | `PHPickerViewController` con `filter: .images` y `selectionLimit = 1`. La imagen se carga con `loadDataRepresentation(forTypeIdentifier: UTType.image)`: una Live Photo llega como su foto principal (RF-30) | No pide permiso de acceso a la fototeca (RNF de privacidad) y elige una sola foto (RF-5) |
| D-17 | Cámara y permiso | `UIImagePickerController(sourceType: .camera)`. Antes de abrirla se consulta `AVCaptureDevice.authorizationStatus(for: .video)`: si es `.denied` o `.restricted`, el editor muestra una alerta con "Abrir Ajustes" (`UIApplication.openSettingsURLString`) (RF-11, RF-12, CL-12). La foto se guarda con `jpegData(compressionQuality: 0.9)`. `NSCameraUsageDescription` va en un ajuste de compilación del target (`INFOPLIST_KEY_NSCameraUsageDescription`), localizado en `InfoPlist.xcstrings` | La cámara devuelve un `UIImage`, no los bytes, así que hay que codificarlo. Es un ajuste del `.pbxproj`, no un archivo: no choca con la regla de los *synchronized groups* |
| D-18 | Pegar | `FormattedUITextView.paste(_:)` (ya sobrescrito en la spec 008): si `UIPasteboard.general` tiene una imagen, toma sus bytes del primer tipo disponible (HEIC, PNG, JPEG o GIF) y envía `.imagePasted(Data)`; si no, pega texto como hasta ahora (RF-13, RF-15). `canPerformAction(paste)` devuelve `true` también con una imagen. `TitleTextView` ignora un pegado que solo tiene imagen (RF-14, CL-18) | El texto se sigue pegando sin formato (spec 006) |
| D-19 | Intents y flujo | Intents nuevos: `.imageButtonTapped`, `.imagePicked(Data)`, `.imagePasted(Data)`, `.cameraPermissionDenied` y `.deleteImageTapped(NoteImageID)`. El ViewModel: <ol><li>importa con `ImportNoteImageUseCase`;</li><li>cierra el grupo de deshacer abierto, aplica `NoteImages.insert` y registra un paso propio (RF-36, RF-41, CL-9, CL-19);</li><li>guarda con el guardado automático de siempre (RF-44).</li></ol>Si la importación falla, el contenido no cambia y `state.imageAlert` toma un `NoteImageMessage` (`.unreadable`, `.notEnoughSpace` o `.cameraDenied`) que la vista traduce (RF-52 a RF-55, RF-58) | Es estado y no efecto: la alerta tiene que seguir ahí si la pantalla se redibuja. Cancelar el selector no envía ningún intent (RF-3, RF-7, RF-10) |
| D-20 | Posición de inserción | El ViewModel ya conoce la selección del contenido y si el foco está en el título (spec 008). Con el foco en el contenido usa el cursor; con el foco en el título o en ningún campo pasa `nil`, que en `NoteImages.insert` significa "al final" | Reutiliza el estado que ya existe |
| D-21 | Borrar desde el menú | `UIContextMenuInteraction` en cada `UIImageView` con "Eliminar imagen" (rol destructivo), que envía `.deleteImageTapped(id)`. El ViewModel quita la línea con `NoteImages.remove(_:from:)` y registra un paso (RF-32, RF-33, RF-37). Tocar la imagen no hace nada (RF-35) | |
| D-22 | VoiceOver | Cada `UIImageView` es un elemento con `accessibilityLabel` "Imagen" y una `UIAccessibilityCustomAction` "Eliminar imagen". En la tarjeta, la imagen se lee como "Imagen" dentro de la lectura de la tarjeta (RF-59 a RF-61) | |

### "Mis notas" (`Presentation`)

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-23 | Tarjeta | `NoteCardView` dibuja cada bloque de imagen en su sitio, ajustada al ancho de la tarjeta con su relación de aspecto (`aspectRatio` con el tamaño guardado) y cargada con `NoteImageLoader`. Mientras carga, muestra un fondo neutro del mismo tamaño | RF-49, RF-50, CL-6. Con el alto fijado desde el principio, la cuadrícula no salta |
| D-24 | Borrar archivos | Cuando el aviso de "Deshacer" se cierra sin recuperar la nota (cuando la eliminación es definitiva, spec 003), `NoteListViewModel` llama a `DeleteNoteImagesUseCase` con la copia de la nota que guarda el aviso (RF-48). Además, `PurgeUnusedNoteImagesUseCase` se ejecuta en `start()`, después de sembrar las notas de ejemplo y antes de observarlas | Una imagen que no se guardó nunca, o que se borró de una nota y ya no se puede deshacer, deja un archivo huérfano: la limpieza al arrancar lo elimina. Se hace al arrancar porque en ese momento no hay ningún editor abierto que pueda tener una imagen importada y aún sin guardar. Un fallo al borrar archivos no se muestra al usuario. Se descarta con un comentario: solo deja un archivo huérfano, que la siguiente limpieza elimina |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Separación alrededor de la imagen | 8 pt por encima y por debajo de la imagen, con las esquinas redondeadas a 12 pt, como las tarjetas |
| Texto del recuadro de imagen dañada | "Imagen no disponible", con un icono `photo` en gris secundario |
| Mensajes de error | "No se pudo añadir la imagen." (no se puede leer), "No hay espacio suficiente para guardar la imagen." y "Notas no tiene acceso a la cámara. Puedes permitirlo en Ajustes." con el botón "Abrir Ajustes" |
| Texto del permiso de cámara | "Para hacer fotos y añadirlas a tus notas." |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` y un commit. Los pasos 2 y 3 pueden ir en paralelo cuando el paso 1 esté hecho, porque solo comparten los tipos de `Domain`.

### Paso 0 — Rama
- Ya creada: `feat/010-note-images` desde `main`. La spec y el plan se commitean al aprobar las tareas.

### Paso 1 — Domain (`feat(domain)`)
- `NoteImage`, `NoteImageID`, `NoteBlock.image`, `NoteLineKind.image`, y la conversión en `NoteContent` (D-1, D-2).
- `NoteImages`: `insert`, `remove` y `normalize`. El caso de imagen en `deleteBackward(atStartOf:)` y en `applyEdit` (D-3, D-4).
- `NoteDraft.cleanedBlocks` y `NoteSearch` (D-5).
- `NoteImageRepository`, `NoteImageError` y los cuatro casos de uso (D-6, D-7).
- Pruebas:
  - inserción en cada posición: principio, medio y final de un párrafo; tarea; sin cursor; contenido vacío;
  - formato conservado al partir un párrafo;
  - normalización;
  - borrar con la tecla de borrar y con una selección que incluye imágenes;
  - ida y vuelta entre bloques y líneas;
  - nota con solo una imagen no vacía;
  - la búsqueda ignora las imágenes;
  - deshacer la inserción une otra vez el párrafo (con `NoteUndo`);
  - casos de uso con repositorios falsos.

### Paso 2 — Data (`feat(data)`)
- `NoteBlocksCoder` con `kind: "image"` (D-10).
- `NoteImageFileStore` (D-8, D-9) y `DataAssembly.makeNoteImageRepository` (D-11).
- Pruebas en un directorio temporal:
  - importar PNG, JPEG y HEIC;
  - GIF animado ⇒ primer fotograma;
  - orientación EXIF ⇒ tamaño correcto;
  - datos basura ⇒ `.unreadable`;
  - leer, borrar y listar;
  - id inexistente ⇒ `.notFound`;
  - ida y vuelta de bloques de imagen en el JSON;
  - una nota sin imágenes guardada antes se lee igual.

  Sin espacio en disco no se simula; el mapeo del error se prueba como función pura.

### Paso 3 — Editor (`feat(presentation)`)
- Intents, `imageAlert` y flujo del ViewModel (D-19 a D-21).
- `NoteImageLoader` (D-13).
- Adjunto y `UIImageView` superpuesto en `FormattedTextView` y `NoteContentView` (D-12, D-14, D-22).
- Diálogo de origen, fototeca y cámara (D-15 a D-17).
- Pegar en el contenido y en el título (D-18).
- Previews: nota con imágenes en medio, al principio y al final; imagen no disponible; alerta de error; modo oscuro; texto grande.
- Pruebas del ViewModel:
  - insertar desde el selector y al pegar en cada posición;
  - errores ⇒ `imageAlert` con la nota intacta;
  - permiso de cámara denegado;
  - borrar desde el menú;
  - deshacer y rehacer la inserción y el borrado;
  - la inserción no se agrupa con el texto;
  - guardado automático;
  - imagen en una tarea o con el foco en el título;
  - re-suscribirse a `effects()`.

### Paso 4 — "Mis notas" (`feat(presentation)`)
- Imágenes en `NoteCardView` (D-23).
- Borrado definitivo y limpieza al arrancar en `NoteListViewModel` (D-24).
- Previews de tarjetas con imágenes.
- Pruebas:
  - borrar los archivos al cerrar el aviso y no al deshacer;
  - limpieza al arrancar;
  - un fallo de borrado no cambia el estado.

### Paso 5 — App (`feat(app)`)
- `AppContainer`: repositorio de imágenes (con un directorio temporal en `-UITesting`) y casos de uso.
- `INFOPLIST_KEY_NSCameraUsageDescription` y `InfoPlist.xcstrings` (D-17).
- **Hecho cuando:** la app compila y se abre.

### Paso 6 — Pruebas de UI (`test(app)`)
`NoteImagesUITests`. Para pegar, la prueba pone una imagen en `UIPasteboard.general` desde el proceso de pruebas; el portapapeles del simulador es compartido.
- Flujos:
  - pegar en medio de un párrafo ⇒ el párrafo se parte y la imagen se ve en el editor y en la tarjeta;
  - borrar con la tecla de borrar y con el menú;
  - deshacer y rehacer;
  - cerrar y abrir la app con `-UITesting` conservando el almacén;
  - nota con solo una imagen;
  - eliminar la nota y recuperarla con "Deshacer";
  - el diálogo sin "Cámara" en el simulador;
  - elegir la primera foto de la fototeca del simulador en `PHPicker`.
- Ejecutar `NotesAppUITests` completo, porque cambian la tarjeta y el editor.

### Paso 7 — Cierre
- `architecture-reviewer`, `swift format lint` y todas las pruebas en verde.
- Demo manual en el simulador y en un iPhone físico (cámara y permiso).
- `MEMORY.md` y PR.

## Trazabilidad RF → paso

| RF | Paso |
|---|---|
| RF-1 a RF-7 | 3, 6 |
| RF-8 a RF-12 | 3, 5 y demo en iPhone |
| RF-13 a RF-15 | 3, 6 |
| RF-16 a RF-25 | 1, 3, 6 |
| RF-26 a RF-28 | 3 (previews), 6 |
| RF-29, RF-30 | 2, 3 y demo |
| RF-31 a RF-35 | 1, 3, 6 |
| RF-36 a RF-41 | 1, 3, 6 |
| RF-42, RF-43 | 1, 3 |
| RF-44 a RF-47 | 1, 3, 4, 6 |
| RF-48 | 4 |
| RF-49, RF-50 | 4, 6 |
| RF-51 | 1 |
| RF-52 a RF-58 | 2, 3 |
| RF-59 a RF-61 | 3 y demo con VoiceOver |
