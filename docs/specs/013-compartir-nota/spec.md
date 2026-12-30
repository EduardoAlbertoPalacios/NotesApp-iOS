# Spec 013 — Compartir una nota

> **Cambiada por la [spec 016](../016-guardado-automatico/spec.md) (guardado automático activable):** el guardado automático se puede desactivar. Compartir no cambia: se comparte lo que se ve en el editor, esté guardado o no (RF-6).

> **Cambiada por la [spec 015](../015-exportar-notas/spec.md) (exportar notas):** la fila "Exportar notas" ya funciona ("Fuera de alcance").

> Estado: aprobada · Fecha: 2026-12-22 · Base: spec 010 "Compartir una nota" de la versión Android (2026-11-10), adaptada a iOS · Diseño: Figma `JyeMmyDAEO1Y52QnwKwgGH`, botón Compartir en la barra superior del editor, entre Fijar y Más opciones: `4:1656` (oscuro) y `40:1037` (claro).

## Contexto y objetivo
Las notas solo se pueden leer dentro de la app. Para enviar a otra persona una lista de la compra o las ideas de una reunión, el usuario tiene que copiar el texto a mano, y las imágenes no las puede enviar. El editor ya muestra el botón Compartir desde la spec 002 (RF-45), pero no hace nada (spec 002, RF-46). Esta iteración permite enviar la nota que se está editando a otras apps (mensajería, correo, almacenamiento) a través del menú de compartir del sistema, con su texto y sus imágenes.

Respecto a Android se adapta a lo que ya existe en iOS:
- El guardado automático siempre está activo (spec 002, RF-24), así que no aplica el requisito de mostrar el botón igual con el guardado encendido o apagado. Compartir no fuerza el guardado: el guardado automático sigue su curso.
- El menú de compartir de iOS siempre ofrece al menos una opción del sistema (por ejemplo, "Copiar"), así que no se incluye el aviso "No hay apps para compartir esta nota".
- El menú de compartir sigue el tema de la app (spec 011, RF-19); esta spec no lo cambia.
- El editor de iOS recibe la nota completa al abrirse, sin estado de carga ni de error, así que no aplica el requisito de ocultar el botón mientras la nota se carga o no se pudo abrir. El botón sigue RF-2 y RF-3 desde que se abre el editor.

Relación con otras specs: esta spec sustituye la línea de "Fuera de alcance" de la spec 002 sobre compartir la nota, y el RF-46 de la 002 deja de aplicarse al botón Compartir. También sustituye en parte las líneas de "Fuera de alcance" de las specs 006 y 007: las notas con tareas ya se pueden compartir, como texto con "☐" y "☑"; compartir con formato sigue fuera de alcance.

## Usuarios / actores
- **Usuario que coordina con otras personas:** quiere enviar una lista o unas notas por mensajería o correo.
- **Usuario que guarda copias fuera de la app:** quiere mandar una nota a su correo o a un servicio de almacenamiento.
- **Apps de destino:** reciben el texto y las imágenes a través del menú de compartir del sistema.

## Historias de usuario
- H1: Como usuario quiero compartir una nota desde el editor para enviarla sin copiar el texto a mano.
- H2: Como usuario quiero que se compartan también sus imágenes para que quien la reciba vea la nota completa.
- H3: Como usuario quiero que las tareas se vean como tareas al compartirlas para que se entienda qué está hecho.
- H4: Como usuario quiero compartir lo que estoy viendo aunque aún no se haya guardado para no tener que esperar al guardado automático.

## Requisitos funcionales (criterios de aceptación en EARS)

**Botón**
- RF-1: EL SISTEMA mostrará el botón Compartir en la barra superior del editor, entre Fijar y Más opciones.
- RF-2: MIENTRAS la nota no tenga título, contenido ni imágenes, EL SISTEMA mostrará el botón Compartir deshabilitado.
- RF-3: MIENTRAS la nota tenga título, contenido o alguna imagen, EL SISTEMA mostrará el botón Compartir habilitado.

**Compartir**
- RF-4: CUANDO el usuario toque el botón Compartir habilitado, EL SISTEMA abrirá el menú de compartir del sistema.
- RF-5: DONDE el dispositivo sea un iPad, EL SISTEMA mostrará el menú de compartir señalando el botón Compartir.
- RF-6: EL SISTEMA compartirá la nota tal como se ve en el editor en el momento del toque, incluidos los cambios que el guardado automático aún no haya guardado.
- RF-7: CUANDO el usuario toque el botón Compartir, EL SISTEMA no guardará la nota por ese motivo.
- RF-8: CUANDO el usuario comparta una nota, EL SISTEMA no cambiará su fecha de última edición.
- RF-9: CUANDO el usuario comparta una nota, EL SISTEMA no añadirá ningún paso a deshacer ni a rehacer.
- RF-10: CUANDO el usuario cierre el menú de compartir sin elegir una app, EL SISTEMA volverá al editor sin cambios en la nota.

**Texto compartido**
- RF-11: DONDE la nota tenga título y contenido, EL SISTEMA compartirá el título, una línea en blanco y el contenido.
- RF-12: DONDE la nota tenga solo título, EL SISTEMA compartirá solo el título.
- RF-13: DONDE la nota tenga solo contenido, EL SISTEMA compartirá solo el contenido, sin el título "Sin título".
- RF-14: EL SISTEMA compartirá cada tarea pendiente como una línea que empieza por "☐ ".
- RF-15: EL SISTEMA compartirá cada tarea completada como una línea que empieza por "☑ ".
- RF-16: EL SISTEMA compartirá el texto sin formato (sin negrita, cursiva, subrayado ni tachado).
- RF-17: EL SISTEMA no incluirá en el texto compartido ninguna marca en el lugar que ocupan las imágenes.
- RF-18: EL SISTEMA no incluirá en el texto compartido la categoría, el color ni el estado de fijada de la nota.
- RF-19: DONDE la nota tenga título, EL SISTEMA lo usará como asunto en las apps de destino que lo admitan, como Mail.

**Imágenes**
- RF-20: DONDE la nota tenga imágenes, EL SISTEMA las compartirá junto con el texto.
- RF-21: EL SISTEMA compartirá las imágenes en el mismo orden en que aparecen en la nota.
- RF-22: EL SISTEMA compartirá las imágenes que se vean en el editor aunque aún no se hayan guardado.
- RF-23: EL SISTEMA no compartirá las imágenes que el usuario quitó, aunque el cambio aún no se haya guardado.
- RF-24: SI alguna imagen no se puede compartir (por ejemplo, una que el editor muestra como "Imagen no disponible"), ENTONCES EL SISTEMA compartirá el texto y las demás imágenes.
- RF-25: SI alguna imagen no se puede compartir, ENTONCES EL SISTEMA mostrará el aviso "Algunas imágenes no se pudieron compartir".
- RF-26: SI ninguna imagen se puede compartir y la nota no tiene título ni contenido, ENTONCES EL SISTEMA no abrirá el menú de compartir.
- RF-27: SI ninguna imagen se puede compartir y la nota no tiene título ni contenido, ENTONCES EL SISTEMA mostrará el aviso "No se pudo compartir la nota".

**Accesibilidad**
- RF-28: CUANDO VoiceOver enfoque el botón Compartir, EL SISTEMA leerá "Compartir nota".
- RF-29: MIENTRAS el botón Compartir esté deshabilitado, EL SISTEMA hará que VoiceOver lo anuncie como atenuado.

## Requisitos no funcionales
- **Aspecto:** el botón sigue los marcos `4:1656` (oscuro) y `40:1037` (claro) del Figma, en la posición y con el ícono del diseño. El estado deshabilitado usa el atenuado habitual de la app, porque el Figma no lo define.
- **Accesibilidad:** la zona táctil del botón mide al menos 44 × 44 pt.
- **Privacidad:** la app solo envía la nota cuando el usuario elige una app de destino en el menú del sistema; no envía nada por su cuenta. Las apps de destino reciben solo el texto y las imágenes de la nota compartida, nunca acceso a otras notas o imágenes guardadas.
- **Idioma:** todos los textos nuevos en español, en el String Catalog de la app.
- **Plataformas:** iPhone y iPad, iOS 27.0 o posterior.

## Casos límite
- **Nota nueva vacía:** el botón está deshabilitado (RF-2).
- **Nota solo con imágenes:** se comparten las imágenes, sin texto (RF-20).
- **Título o contenido solo con espacios o saltos de línea:** cuentan como vacíos para RF-2, RF-3 y RF-11 a RF-13.
- **Nota que se vacía mientras el usuario la edita:** el botón pasa a deshabilitado (RF-2); si vuelve a tener texto o imágenes, a habilitado (RF-3).
- **Tarea vacía:** se comparte como "☐ " o "☑ " sin texto.
- **Nota con todas sus imágenes como "Imagen no disponible" y con texto:** se comparte el texto y se muestra el aviso (RF-24, RF-25).
- **Nota con muchas imágenes o imágenes grandes:** se comparten todas; cada app de destino decide cuántas acepta.
- **App de destino que solo acepta texto o solo imágenes:** recibe lo que acepta; lo decide cada app.
- **Tocar Compartir justo después de escribir:** se comparte lo escrito (RF-6); el guardado automático lo guarda 1 s después del último cambio, como siempre (spec 002, RF-24).
- **Volver a "Mis notas" con el menú de compartir abierto:** no aplica, porque el menú tapa el editor hasta que se cierra.
- **Compartir dos veces seguidas:** cada toque abre el menú de nuevo con el contenido de ese momento.
- **Girar el dispositivo, o plegar o desplegar el `iPhone Duo`, con el menú abierto:** el menú es del sistema; al cerrarlo, el editor y la nota siguen igual.

## Fuera de alcance
- Compartir desde "Mis notas" o compartir varias notas a la vez.
- Compartir con formato (negrita, cursiva, subrayado, tachado) o como archivo (PDF, documento).
- Conservar la posición de las imágenes dentro del texto compartido.
- Elegir qué partes compartir, como solo el texto o solo algunas imágenes.
- Recibir notas, texto o imágenes compartidos desde otras apps.
- Enlaces para compartir o colaboración en tiempo real.
- Exportar notas ("Exportar notas" en Ajustes sigue atenuado).
- Recordar a qué apps se compartió una nota.
- El aviso "No hay apps para compartir esta nota" de Android.

## Criterios de finalización
- Todos los RF con prueba en verde: unitarias del paquete y de UI en `NotesAppUITests`, salvo lo que ocurre dentro del menú del sistema, que se comprueba en la demo.
- Demo manual en el simulador `iPhone Duo`, en tema claro y oscuro:
  - Compartir una nota con título, contenido, tareas, formato e imágenes, y comprobar lo recibido en otra app (por ejemplo, "Copiar" y pegar en Notas, o Mail para el asunto).
  - Compartir una nota solo con texto y otra solo con imágenes.
  - Compartir justo después de escribir y de insertar o quitar una imagen, y comprobar que se comparte lo que se ve.
  - Cerrar el menú sin elegir app y comprobar que la nota no cambia.
- El botón comparado con los marcos `4:1656` y `40:1037` del Figma.
- iPad (RF-5) sin probar mientras no haya simulador de iPad disponible; se indica en el cierre de la spec.

## Dudas abiertas
Ninguna.
