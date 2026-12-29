# Spec 007 — Lista de tareas en las notas

> **Cambiada por la [spec 015](../015-exportar-notas/spec.md) (exportar notas):** las notas con tareas ya se pueden exportar como PDF ("Fuera de alcance").

> Estado: aprobada · Fecha: 2026-12-04 · Base: spec "Lista de tareas en las notas" de la versión Android (2026-10-26), adaptada a iOS · Diseño: Figma `JyeMmyDAEO1Y52QnwKwgGH`, nodo `4:1656` (editor, sección "Mis pendientes").

## Contexto y objetivo
El editor muestra el botón "Lista de tareas" desde la spec 002 (RF-45), pero no hace nada. Las tareas existen solo en las notas de ejemplo, como "La compra": se ven con su casilla en el editor y en las tarjetas (spec 001, RF-16; spec 002, RF-11), pero no se pueden crear, marcar ni editar (spec 002, RF-12). Quien usa una nota para pendientes o para la compra no puede ir marcando lo que ya hizo. Esta iteración permite convertir líneas del contenido en tareas, editarlas, marcarlas como completadas y ver ese estado en el editor y en las tarjetas de "Mis notas".

Respecto a Android se adapta a lo que ya existe en iOS:
- No hay conversión de los caracteres "☐"/"☑", porque las tareas de iOS ya son tareas reales desde la spec 001.
- La búsqueda ya incluye el texto de las tareas (spec 004, RF-6).
- El texto de las tareas pasa a admitir formato, lo que sustituye a RF-20 de la spec 006.

## Usuarios / actores
- Persona que lleva pendientes en sus notas y quiere marcar lo que ya hizo sin borrarlo.
- Persona que hace listas (compra, equipaje) y quiere escribir varios elementos seguidos y marcarlos al completarlos.
- Persona que usa VoiceOver y necesita saber y cambiar el estado de cada tarea.

## Historias de usuario
- H1: Como usuario quiero convertir una o varias líneas del contenido en tareas para llevar una lista de pendientes dentro de la nota.
- H2: Como usuario quiero marcar una tarea como completada tocando su casilla para ver de un vistazo qué me queda.
- H3: Como usuario quiero seguir escribiendo tareas seguidas con Intro para hacer listas largas sin volver a tocar el botón.
- H4: Como usuario quiero editar el texto de una tarea y darle formato como al resto del contenido para destacar lo importante.
- H5: Como usuario quiero ver en la tarjeta de "Mis notas" qué tareas están completadas para saber cómo voy sin abrir la nota.
- H6: Como usuario de VoiceOver quiero oír el estado de cada tarea y poder cambiarlo desde el editor.

## Requisitos funcionales (criterios de aceptación en EARS)

**Líneas**
- RF-1: EL SISTEMA considerará una línea del contenido cada fragmento separado por Intro, aunque ocupe varias líneas en pantalla.

**Botón "Lista de tareas"**
- RF-2: MIENTRAS el cursor esté en el contenido de la nota, EL SISTEMA mostrará habilitado el botón "Lista de tareas".
- RF-3: MIENTRAS el cursor esté en el título de la nota, EL SISTEMA mostrará deshabilitado el botón "Lista de tareas".
- RF-4: MIENTRAS ningún campo del editor tenga el cursor, EL SISTEMA mostrará deshabilitado el botón "Lista de tareas".
- RF-5: CUANDO el usuario toque el botón con el cursor en una línea que no es tarea, EL SISTEMA convertirá esa línea en una tarea pendiente.
- RF-6: CUANDO el usuario toque el botón con el cursor en una línea que es tarea, EL SISTEMA convertirá esa línea en texto normal.
- RF-7: CUANDO el usuario toque el botón con una selección que abarca varias líneas y alguna de ellas no es tarea, EL SISTEMA convertirá en tarea pendiente cada línea abarcada que no sea tarea.
- RF-8: CUANDO el sistema convierta líneas por RF-7, EL SISTEMA mantendrá el estado de las líneas abarcadas que ya eran tareas.
- RF-9: CUANDO el usuario toque el botón con una selección cuyas líneas abarcadas son todas tareas, EL SISTEMA convertirá todas esas líneas en texto normal.
- RF-10: CUANDO una línea pase de texto a tarea o de tarea a texto, EL SISTEMA conservará su texto.
- RF-11: CUANDO una línea pase de texto a tarea o de tarea a texto, EL SISTEMA conservará la negrita, el subrayado y el tachado de cada carácter.
- RF-12: CUANDO una línea pase de tarea a texto normal, EL SISTEMA descartará su estado de completada o pendiente.
- RF-13: CUANDO el usuario convierta líneas con el botón, EL SISTEMA mantendrá el cursor o la selección sobre el mismo texto.

**Escribir en una lista**
- RF-14: CUANDO el usuario pulse Intro en una tarea con texto, EL SISTEMA creará una tarea pendiente en la línea siguiente con el texto que quedaba a la derecha del cursor.
- RF-15: CUANDO el sistema cree una tarea por RF-14, EL SISTEMA conservará el formato del texto que pasa a la nueva tarea.
- RF-16: CUANDO el usuario pulse Intro en una tarea sin texto, EL SISTEMA convertirá esa línea en texto normal vacío sin crear una tarea nueva.
- RF-17: CUANDO el usuario pulse borrar con el cursor al inicio del texto de una tarea, EL SISTEMA convertirá esa línea en texto normal con su texto.
- RF-18: CUANDO el usuario pulse borrar con el cursor al inicio de una línea de texto normal que sigue a una tarea, EL SISTEMA añadirá el texto de esa línea al final del texto de la tarea.
- RF-19: EL SISTEMA permitirá editar el texto de una tarea igual que el de cualquier otra línea del contenido (sustituye a RF-12 de la spec 002 en lo que respecta al texto).
- RF-20: CUANDO el usuario pegue un texto de varias líneas dentro de una tarea, EL SISTEMA convertirá en tarea pendiente cada línea pegada después de la primera.
- RF-21: CUANDO el usuario pegue un texto de varias líneas dentro de una línea de texto normal, EL SISTEMA insertará todas las líneas pegadas como texto normal.

**Marcar tareas**
- RF-22: EL SISTEMA mostrará cada tarea con una casilla delante de su texto.
- RF-23: CUANDO el usuario toque la casilla de una tarea pendiente en el editor, EL SISTEMA la marcará como completada (sustituye a RF-12 de la spec 002 en lo que respecta al estado).
- RF-24: CUANDO el usuario toque la casilla de una tarea completada en el editor, EL SISTEMA la marcará como pendiente.
- RF-25: CUANDO el usuario toque una casilla, EL SISTEMA no cambiará la posición del cursor.
- RF-26: SI el usuario toca una casilla con el teclado oculto, ENTONCES EL SISTEMA no mostrará el teclado.
- RF-27: CUANDO el usuario marque o desmarque una tarea, EL SISTEMA la mantendrá en la misma posición del contenido.
- RF-28: MIENTRAS una tarea esté completada, EL SISTEMA mostrará su casilla marcada con una marca de verificación.
- RF-29: MIENTRAS una tarea esté completada, EL SISTEMA mostrará su texto tachado en el editor.
- RF-30: MIENTRAS una tarea esté completada, EL SISTEMA mostrará su texto en el editor con el color de texto secundario.
- RF-31: CUANDO el usuario marque o desmarque una tarea, EL SISTEMA no cambiará el formato guardado de su texto (el tachado de RF-29 es solo visual).
- RF-32: MIENTRAS el menú de formato esté abierto sobre el texto de una tarea completada, EL SISTEMA marcará como activa la opción "Tachado" solo si el texto tiene ese formato guardado (spec 006, RF-7 y RF-8).

**Formato en las tareas**
- RF-33: MIENTRAS el cursor esté en una tarea, EL SISTEMA mostrará habilitado el botón "Formato de texto".
- RF-34: EL SISTEMA aplicará y quitará formato en el texto de las tareas con las mismas reglas que en el resto del contenido (spec 006, RF-9 a RF-17 y RF-38).
- RF-35: EL SISTEMA mostrará el texto de las tareas con su formato en el editor (sustituye a RF-20 de la spec 006).

**Guardado**
- RF-36: CUANDO el usuario convierta líneas, marque o desmarque una tarea, EL SISTEMA lo guardará con el mismo guardado automático que un cambio de texto (spec 002, RF-24).
- RF-37: CUANDO el usuario convierta líneas, marque o desmarque una tarea, EL SISTEMA actualizará la fecha de última edición de la nota.
- RF-38: CUANDO el usuario vuelva a abrir una nota con tareas, EL SISTEMA mostrará cada tarea en la misma línea, con el mismo estado y el mismo formato con que se guardó.
- RF-39: EL SISTEMA mostrará las notas guardadas antes de esta funcionalidad, incluida "La compra", con las mismas tareas, textos y estados que antes.
- RF-40: CUANDO el usuario recupere con "Deshacer" una nota eliminada (spec 003, RF-17), EL SISTEMA la restaurará con las tareas, estados y formato que tenía en el editor justo antes de eliminarla.
- RF-41: SI el usuario usa un gesto de deshacer del sistema en el contenido, ENTONCES EL SISTEMA guardará exactamente el contenido que muestra el editor después del gesto.

**Contenido vacío**
- RF-42: EL SISTEMA considerará vacío el contenido, a efectos de RF-32, RF-36 y RF-37 de la spec 002, cuando ninguna de sus tareas tenga texto y el resto del contenido esté vacío.
- RF-43: SI una nota con título solo tiene tareas sin texto en el contenido, ENTONCES EL SISTEMA guardará el título sin esas tareas vacías.

**Tarjetas de "Mis notas"**
- RF-44: EL SISTEMA mostrará en la tarjeta el texto de las tareas completadas tachado.
- RF-45: EL SISTEMA mostrará en la tarjeta el texto de las tareas con su negrita, subrayado y tachado.
- RF-46: CUANDO el usuario toque una tarea o su casilla en una tarjeta, EL SISTEMA abrirá la nota sin cambiar el estado de la tarea (spec 001, RF-33).

**Búsqueda**
- RF-47: EL SISTEMA buscará en el texto de las tareas con las mismas reglas que en el resto del contenido (spec 004, RF-6; spec 006, RF-32 y RF-33).

**Accesibilidad**
- RF-48: EL SISTEMA dará a cada casilla del editor una etiqueta accesible con el texto de su tarea.
- RF-49: CUANDO VoiceOver enfoque la casilla de una tarea en el editor, EL SISTEMA anunciará si está completada o pendiente.
- RF-50: CUANDO el usuario active con VoiceOver la casilla de una tarea, EL SISTEMA cambiará su estado como en RF-23 y RF-24.
- RF-51: CUANDO el estado de una tarea cambie con VoiceOver activo, EL SISTEMA anunciará el nuevo estado.
- RF-52: CUANDO VoiceOver lea en el editor el texto de una tarea con formato, EL SISTEMA anunciará cada formato que tenga (spec 006, RF-34).

## Requisitos no funcionales
- **Datos:** activar esta funcionalidad no pierde ni altera el título, el contenido, las tareas, su estado, el formato, el color, la categoría ni el estado de fijada de ninguna nota existente.
- **Aspecto:** las casillas siguen el diseño de Figma `4:1656`: la pendiente con borde y fondo vacío, la completada rellena con el color de acento y con marca de verificación.
- **Aspecto:** el borde de la casilla pendiente y el relleno de la completada tienen un contraste mínimo de 3:1 con el fondo de cada uno de los ocho colores de nota (spec 005), en modo claro y oscuro.
- **Tamaño táctil:** la zona táctil de cada casilla del editor mide al menos 44 × 44 pt.
- **Accesibilidad:** el estado completada no depende solo del color: lleva marca de verificación y tachado.
- **Accesibilidad:** las casillas y el texto de las tareas se adaptan a todos los tamaños de texto dinámico.
- **Idioma:** los textos nuevos están en español y vienen del catálogo de textos de la app. Los estados se leen "completada" y "pendiente", como en las tarjetas (spec 001, RF-42).
- **Plataformas:** iPhone y iPad con iOS 27.0 o posterior.

## Casos límite
- Selección que mezcla tareas y texto normal: las líneas de texto pasan a ser tareas pendientes y las tareas conservan su estado (RF-7, RF-8).
- Selección de tareas completadas y pendientes, todas tareas: todas pasan a texto normal y pierden su estado (RF-9, RF-12).
- Selección que empieza o termina a mitad de una línea: esa línea cuenta como abarcada (RF-7, RF-9).
- Línea vacía convertida en tarea: queda una tarea vacía con su casilla y el cursor en ella (RF-5, RF-13).
- Contenido vacío al tocar el botón: la primera línea pasa a ser una tarea vacía.
- Línea larga que ocupa varias líneas en pantalla: se convierte entera en una sola tarea (RF-1).
- Intro en una tarea vacía en mitad de una lista: esa línea pasa a texto normal y las tareas de debajo siguen siendo tareas (RF-16).
- Intro con el cursor al inicio de una tarea con texto: queda encima una tarea pendiente vacía y debajo la tarea con todo su texto y su estado, también si estaba completada (RF-14; decidido el 2026-12-04 durante la implementación).
- Intro en mitad de una tarea completada: la nueva tarea con el texto de la derecha es pendiente y la original sigue completada (RF-14).
- Borrar todo el texto de una tarea sin pulsar borrar al inicio: queda una tarea vacía (RF-17 solo se aplica con el cursor al inicio).
- Borrar al inicio de una línea normal que sigue a una tarea completada: su texto se añade a la tarea, que sigue completada (RF-18).
- Pegar varias líneas dentro de una tarea: la primera se añade a esa tarea y cada línea siguiente es una tarea pendiente, sin formato de origen y con los formatos activos (RF-20; spec 006, RF-23 y RF-24).
- Tarea con texto en negrita: al completarla se ve en negrita y tachada; al desmarcarla, solo en negrita (RF-31).
- Tarea tachada por el usuario y pendiente: se ve tachada con la casilla vacía; al completarla y desmarcarla sigue tachada (RF-31).
- Tocar una casilla con el teclado oculto: la tarea cambia de estado sin que aparezca el teclado (RF-26).
- Nota nueva en la que solo se tocó "Lista de tareas" y se volvió: no se guarda (RF-42; spec 002, RF-32).
- Nota existente a la que se le borra el título y todo el texto de sus tareas: no se guarda ese estado y vuelve con lo último guardado (RF-42; spec 002, RF-36 y RF-37).
- Nota con título y solo tareas vacías: se guarda el título sin las tareas vacías (RF-43).
- Nota con texto y alguna tarea vacía entre medias: se guarda con la tarea vacía en su sitio.
- Marcar una tarea y volver a "Mis notas": la nota sube a la posición de última editada (RF-37; spec 002, RF-29).
- Eliminar una nota con tareas completadas y tocar "Deshacer": vuelve con sus tareas y estados (RF-40).
- Agitar para deshacer tras convertir y escribir: el resultado puede variar, pero al cerrar y reabrir la nota se ve lo mismo que mostraba el editor (RF-41).
- Tarea sobre una nota con color: la casilla se distingue con cualquiera de los ocho colores (RNF de aspecto).

## Fuera de alcance
- Marcar o desmarcar tareas desde la tarjeta de "Mis notas".
- Mover las tareas completadas al final o reordenar tareas arrastrándolas.
- Listas anidadas o con sangría, viñetas y listas numeradas.
- Tareas en el título de la nota.
- Fechas de vencimiento, recordatorios o asignación de tareas.
- Contadores de progreso ("2 de 5 completadas") en el editor o en la tarjeta.
- Filtrar o buscar por estado de las tareas.
- Convertir en tareas caracteres escritos o pegados como "☐", "☑", "[ ]" o "- [x]".
- Copiar o pegar tareas con su casilla entre apps o dentro de la misma nota (llegan como texto).
- Compartir o exportar notas con tareas (el botón de compartir sigue sin función).
- Atajos de teclado físico para crear o marcar tareas.
- Deshacer y rehacer desde la barra del editor (el botón "Deshacer" sigue sin función).
- Definir cómo se comportan con las tareas los gestos de deshacer del sistema (agitar, tres dedos, ⌘Z), más allá de RF-41.

## Criterios de finalización
- Todos los requisitos RF-1 a RF-52 tienen pruebas que los verifican y pasan.
- Los casos límite de esta spec tienen pruebas.
- Hay pruebas de UI del flujo principal: convertir una línea y varias líneas en tareas y volver a texto, escribir una lista con Intro y salir con Intro en una tarea vacía, borrar al inicio de una tarea, marcar y desmarcar, y reabrir la nota con el mismo estado.
- Las pruebas unitarias y de UI del proyecto pasan, y `architecture-reviewer` no encuentra violaciones.
- "La compra" y una nota creada antes de esta funcionalidad se abren igual que antes, comprobado con datos guardados por la versión anterior.
- Demo manual en el simulador `iPhone Duo`, en modo claro y oscuro:
  - convertir una línea y varias líneas en tareas y volver a texto;
  - escribir una lista con Intro y salir de ella con Intro en una tarea vacía;
  - borrar al inicio de una tarea;
  - aplicar formato a una tarea y completarla;
  - marcar y desmarcar, cerrar y reabrir la nota;
  - ver las tareas en la tarjeta y sobre una nota con color;
  - marcar y desmarcar una tarea con VoiceOver.

## Dudas abiertas
- Ninguna. Resueltas con el usuario el 2026-12-04: las tareas admiten formato (sustituye a RF-20 de la spec 006), los gestos de deshacer del sistema quedan fuera de alcance salvo RF-41 y un contenido con solo tareas vacías cuenta como vacío.
