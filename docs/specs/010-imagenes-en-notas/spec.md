# Spec 010 — Imágenes en las notas

> **Cambiada por la [spec 014](../014-papelera/spec.md) (papelera):** las imágenes de una nota eliminada se conservan en la papelera y se borran al eliminarla definitivamente (RF-48).

## Contexto y objetivo
Desde la spec 002 el editor muestra un botón "Imagen", pero no hace nada (RF-45 y RF-49 de la spec 002). La spec 008 dejó las imágenes fuera de deshacer porque todavía no existían. Hoy una nota solo admite texto y tareas, y el usuario no puede guardar junto a sus ideas una foto de una pizarra, un recibo o una captura que encontró en Safari. Esta iteración hace funcionar el botón "Imagen". El usuario podrá insertar imágenes de la fototeca, de la cámara o del portapapeles dentro del contenido, en la posición del cursor, entre párrafos y tareas. Las imágenes se ven en el editor y en las tarjetas de "Mis notas", se borran como cualquier otro contenido y entran en deshacer y rehacer.

## Usuarios / actores
- Persona que usa la app en iPhone o iPad y quiere guardar fotos y capturas junto al texto de sus notas.

## Historias de usuario
- H1: Como usuario quiero insertar una foto de mi fototeca en medio de una nota para tenerla junto al texto que la explica.
- H2: Como usuario quiero hacer una foto con la cámara desde el editor para guardar algo que tengo delante sin salir de la app.
- H3: Como usuario quiero pegar una imagen que copié en otra app para no tener que guardarla antes en Fotos.
- H4: Como usuario quiero ver las imágenes en las tarjetas de "Mis notas" para reconocer mis notas de un vistazo.
- H5: Como usuario quiero borrar una imagen que inserté por error y poder deshacerlo si me equivoco.

## Requisitos funcionales (criterios de aceptación en EARS)

**Botón "Imagen"**
- RF-1: CUANDO el usuario toque el botón "Imagen" del editor, EL SISTEMA ofrecerá elegir entre "Fototeca" y "Cámara".
- RF-2: SI el dispositivo no tiene cámara disponible, ENTONCES EL SISTEMA no ofrecerá la opción "Cámara".
- RF-3: CUANDO el usuario cierre el selector de origen sin elegir, EL SISTEMA no cambiará la nota.

**Desde la fototeca**
- RF-4: CUANDO el usuario elija "Fototeca", EL SISTEMA mostrará las fotos del dispositivo para elegir.
- RF-5: EL SISTEMA permitirá elegir una sola foto cada vez.
- RF-6: CUANDO el usuario elija una foto, EL SISTEMA la insertará en el contenido de la nota.
- RF-7: CUANDO el usuario cancele la elección de foto, EL SISTEMA no cambiará la nota.

**Desde la cámara**
- RF-8: CUANDO el usuario elija "Cámara", EL SISTEMA abrirá la cámara para hacer una foto.
- RF-9: CUANDO el usuario acepte la foto hecha, EL SISTEMA la insertará en el contenido de la nota.
- RF-10: CUANDO el usuario cancele la cámara sin aceptar una foto, EL SISTEMA no cambiará la nota.
- RF-11: SI el usuario denegó el acceso a la cámara, ENTONCES EL SISTEMA mostrará un mensaje que explique que la app no tiene acceso a la cámara.
- RF-12: MIENTRAS se muestre el mensaje de RF-11, EL SISTEMA ofrecerá un botón que abra los ajustes de la app en Ajustes del sistema.

**Desde el portapapeles**
- RF-13: CUANDO el usuario pegue en el contenido mientras el portapapeles contiene una imagen, EL SISTEMA insertará esa imagen.
- RF-14: CUANDO el usuario pegue en el título mientras el portapapeles contiene solo una imagen, EL SISTEMA no cambiará la nota.
- RF-15: MIENTRAS el portapapeles contenga texto y no una imagen, EL SISTEMA seguirá pegando el texto sin formato (spec 006).

**Posición de la imagen**
- RF-16: MIENTRAS el cursor esté en un párrafo del contenido, EL SISTEMA insertará la imagen en la posición del cursor.
- RF-17: CUANDO el usuario inserte una imagen con el cursor en medio de un párrafo, EL SISTEMA partirá el párrafo en dos en la posición del cursor.
- RF-18: CUANDO el sistema parta un párrafo para insertar una imagen, EL SISTEMA colocará la imagen entre las dos partes.
- RF-19: MIENTRAS el cursor esté en una tarea, EL SISTEMA insertará la imagen al final del contenido.
- RF-20: CUANDO el usuario elija una imagen desde el botón "Imagen" con el cursor en el título, EL SISTEMA la insertará al final del contenido.
- RF-21: CUANDO el usuario elija una imagen desde el botón "Imagen" sin ningún campo del editor enfocado, EL SISTEMA la insertará al final del contenido.
- RF-22: EL SISTEMA colocará el cursor justo después de la imagen insertada.
- RF-23: EL SISTEMA permitirá escribir texto antes y después de cada imagen.
- RF-24: EL SISTEMA permitirá varias imágenes seguidas, sin texto entre ellas.
- RF-25: EL SISTEMA no pondrá límite al número de imágenes de una nota.

**Aspecto en el editor**
- RF-26: EL SISTEMA mostrará cada imagen en el contenido con sus proporciones originales.
- RF-27: EL SISTEMA mostrará cada imagen sin superar el ancho del contenido.
- RF-28: SI una imagen es más estrecha que el contenido, ENTONCES EL SISTEMA la mostrará a su tamaño, sin ampliarla.
- RF-29: SI la imagen elegida o pegada es un GIF animado, ENTONCES EL SISTEMA insertará solo su primer fotograma, como imagen fija.
- RF-30: SI la foto elegida es una Live Photo, ENTONCES EL SISTEMA insertará solo su foto principal, como imagen fija.

**Borrar una imagen**
- RF-31: CUANDO el usuario pulse la tecla de borrar con el cursor justo después de una imagen, EL SISTEMA borrará esa imagen.
- RF-32: CUANDO el usuario mantenga pulsada una imagen, EL SISTEMA mostrará un menú con la opción "Eliminar imagen".
- RF-33: CUANDO el usuario toque "Eliminar imagen", EL SISTEMA borrará esa imagen de la nota.
- RF-34: CUANDO el usuario borre una selección que incluye imágenes, EL SISTEMA borrará también esas imágenes.
- RF-35: CUANDO el usuario toque una imagen, EL SISTEMA no abrirá ninguna otra pantalla.

**Deshacer y rehacer (spec 008)**
- RF-36: CUANDO el usuario inserte una imagen, EL SISTEMA registrará la inserción como un paso de deshacer.
- RF-37: CUANDO el usuario borre una o varias imágenes, EL SISTEMA registrará el borrado como un paso de deshacer.
- RF-38: CUANDO el usuario deshaga la inserción de una imagen, EL SISTEMA quitará esa imagen de la nota.
- RF-39: CUANDO el usuario deshaga el borrado de una imagen, EL SISTEMA devolverá la imagen a su posición.
- RF-40: CUANDO el usuario rehaga un paso de imagen, EL SISTEMA volverá a aplicar la inserción o el borrado.
- RF-41: EL SISTEMA no agrupará la inserción de una imagen con el texto escrito antes ni después.

**Formato y tareas**
- RF-42: CUANDO el usuario aplique negrita, subrayado o tachado a una selección que incluye imágenes, EL SISTEMA aplicará el formato solo al texto de la selección.
- RF-43: EL SISTEMA no mostrará ninguna imagen dentro de una tarea.

**Guardado**
- RF-44: CUANDO el usuario inserte o borre una imagen, EL SISTEMA guardará la nota sin que el usuario pulse ningún botón, como cualquier otro cambio (spec 002, RF-23).
- RF-45: CUANDO la app se cierre y se vuelva a abrir, EL SISTEMA mostrará cada imagen en la misma posición de la nota.
- RF-46: EL SISTEMA considerará que una nota con al menos una imagen no está vacía, aunque no tenga título ni texto.
- RF-47: CUANDO el usuario recupere con "Deshacer" una nota eliminada (spec 003), EL SISTEMA recuperará también sus imágenes.
- RF-48: CUANDO una eliminación de nota sea definitiva (spec 003, RF-23), EL SISTEMA borrará también sus imágenes del almacenamiento del dispositivo.

**Tarjetas en "Mis notas"**
- RF-49: EL SISTEMA mostrará en la tarjeta de una nota cada imagen en su posición dentro del contenido.
- RF-50: EL SISTEMA mostrará cada imagen de una tarjeta con sus proporciones originales, ajustada al ancho de la tarjeta.

**Búsqueda (spec 004)**
- RF-51: EL SISTEMA no considerará las imágenes al buscar: una nota coincide solo por su texto.

**Errores**
- RF-52: SI la imagen elegida no se puede leer, ENTONCES EL SISTEMA no la insertará.
- RF-53: SI la imagen elegida no se puede leer, ENTONCES EL SISTEMA mostrará un mensaje comprensible para el usuario, sin detalles técnicos.
- RF-54: SI no hay espacio suficiente en el dispositivo para guardar la imagen, ENTONCES EL SISTEMA no la insertará.
- RF-55: SI no hay espacio suficiente en el dispositivo para guardar la imagen, ENTONCES EL SISTEMA mostrará un mensaje que lo explique.
- RF-56: SI una imagen guardada no se puede mostrar, ENTONCES EL SISTEMA mostrará en su lugar un recuadro que indique "Imagen no disponible".
- RF-57: SI una imagen guardada no se puede mostrar, ENTONCES EL SISTEMA seguirá mostrando el resto de la nota.
- RF-58: CUANDO falle la inserción de una imagen, EL SISTEMA conservará el título y el contenido que había en el editor.

**Imágenes que tardan en añadirse** (añadido el 2026-12-30: una foto de iCloud se perdía al volver antes de que terminara de descargarse)
- RF-62: MIENTRAS se esté añadiendo una imagen elegida o pegada, EL SISTEMA mostrará "Añadiendo imagen…" en el editor si tarda más de 0,4 s.
- RF-63: CUANDO el usuario toque el botón de volver mientras se está añadiendo una imagen, EL SISTEMA esperará a que se añada antes de salir del editor.
- RF-64: MIENTRAS el editor espere a una imagen para salir, EL SISTEMA ofrecerá "Salir sin la imagen", que sale sin añadirla y conserva el resto de los cambios como al volver sin imágenes pendientes.
- RF-65: SI la imagen falla mientras el editor la espera para salir, ENTONCES EL SISTEMA se quedará en el editor mostrando el aviso (RF-53, RF-55).

**Accesibilidad**
- RF-59: CUANDO VoiceOver enfoque una imagen del editor o de una tarjeta, EL SISTEMA leerá "Imagen".
- RF-60: CUANDO VoiceOver enfoque una imagen del editor, EL SISTEMA ofrecerá la acción "Eliminar imagen".
- RF-61: CUANDO VoiceOver enfoque el botón "Imagen", EL SISTEMA leerá "Imagen" (spec 002, RF-49).

## Requisitos no funcionales
- **Plataformas:** iPhone y iPad con iOS 27 o posterior.
- **Respuesta:** una foto de 12 megapíxeles aparece en el editor en menos de 1 s desde que el usuario la elige, en el simulador `iPhone Duo`.
- **Desplazamiento:** "Mis notas" con 20 notas de 5 fotos de 12 megapíxeles cada una se desplaza sin bloquear la interfaz más de 100 ms seguidos, en el simulador `iPhone Duo`.
- **Privacidad:** las imágenes se guardan solo en el dispositivo. No se envían a ningún servicio. Elegir una foto de la fototeca no pide acceso a toda la fototeca.
- **Datos:** activar esta funcionalidad no pierde ni altera el título, el contenido, el formato, las tareas, el color, la categoría ni el estado de fijada de ninguna nota existente.
- **Idioma:** los textos nuevos están en español y localizados como el resto de la app.

## Casos límite
- CL-1: Nota nueva con solo una imagen, sin título ni texto: se guarda y aparece en "Mis notas" (RF-46).
- CL-2: Nota con solo una imagen a la que se le borra la imagen: queda vacía y se trata como cualquier nota vacía (spec 002, RF-32).
- CL-3: Imagen insertada al principio del contenido, con el cursor antes de todo el texto: el texto queda después de la imagen (RF-16).
- CL-4: Imagen insertada al final del contenido: el cursor queda después y se puede seguir escribiendo (RF-22, RF-23).
- CL-5: Varias imágenes seguidas: se ven una debajo de otra y se borran una a una con la tecla de borrar (RF-24, RF-31).
- CL-6: Foto muy alta (por ejemplo, una captura de pantalla larga): se muestra completa con sus proporciones, y la tarjeta crece con ella (RF-26, RF-50).
- CL-7: Imagen muy pequeña (por ejemplo, un icono de 32 × 32 px): no se amplía (RF-28).
- CL-8: Imagen de una nota eliminada y recuperada con "Deshacer": vuelve en su sitio (RF-47).
- CL-9: Deshacer la inserción de una imagen y rehacerla: la imagen vuelve en la misma posición (RF-38, RF-40).
- CL-10: Pegar con el portapapeles vacío o con un tipo que no es texto ni imagen: la nota no cambia.
- CL-11: Simulador o dispositivo sin cámara: solo se ofrece "Fototeca" (RF-2).
- CL-12: El usuario deniega el permiso de la cámara y después lo concede en Ajustes: al volver a tocar "Cámara", se abre la cámara.
- CL-13: Archivo de imagen dañado en el almacenamiento: la nota se abre con el recuadro "Imagen no disponible" en su lugar (RF-56, RF-57).
- CL-14: Buscar un texto que solo aparece en el nombre de un archivo de imagen: no coincide (RF-51).
- CL-15: Imagen insertada con el cursor en medio de "Llamar mañana": quedan "Llamar ", la imagen y "mañana" en ese orden, cada parte con su formato (RF-17, RF-18).
- CL-16: Imagen insertada con el cursor en una tarea de "La compra": la tarea no cambia y la imagen aparece al final del contenido (RF-19).
- CL-17: Imagen elegida con el cursor en el título: el título no cambia, la imagen va al final del contenido y el cursor queda después de ella (RF-20, RF-22).
- CL-18: Pegar una imagen con el cursor en el título: no cambia nada (RF-14).
- CL-19: Deshacer la inserción de una imagen que partió un párrafo: el párrafo vuelve a quedar unido, como antes (RF-17, RF-38).
- CL-20: GIF animado o Live Photo: se ve una imagen fija (RF-29, RF-30).

## Fuera de alcance
- Ver una imagen a pantalla completa o con zoom.
- Mover una imagen arrastrándola a otra posición.
- Cambiar el tamaño, recortar, girar o editar una imagen.
- Texto alternativo o pie de foto escrito por el usuario.
- Vídeos, audio, documentos PDF u otros archivos adjuntos.
- Guardar una imagen de la nota en Fotos, copiarla o compartirla desde la nota.
- Compartir la nota completa (el botón de compartir sigue sin función).
- Reconocer el texto de las imágenes para buscarlo.
- Reducir automáticamente el tamaño de las imágenes guardadas.
- Arrastrar imágenes desde otra app (por ejemplo, en iPad con Split View).
- Sincronizar imágenes entre dispositivos o con la nube.
- Imágenes dentro del título o dentro de una tarea.
- Elegir varias fotos a la vez en la fototeca.
- Imágenes animadas o Live Photos con movimiento.

## Criterios de finalización
- Todos los requisitos RF-1 a RF-61 y los casos límite CL-1 a CL-20 tienen pruebas que los verifican y pasan. Los que dependen de la cámara (RF-8 a RF-12, CL-12) se comprueban a mano en un iPhone físico, porque el simulador no tiene cámara.
- Pruebas unitarias del paquete y pruebas de UI en verde, incluidas las existentes del editor, deshacer, formato, tareas, búsqueda y eliminación.
- El agente `architecture-reviewer` no encuentra violaciones de arquitectura.
- Las notas guardadas antes de esta funcionalidad se abren igual que antes.
- Demo manual en el simulador `iPhone Duo`, en modo claro y oscuro:
  - insertar una foto de la fototeca en medio de un párrafo, al principio y al final;
  - pegar una imagen copiada desde Safari o Fotos;
  - borrar una imagen con la tecla de borrar y con el menú, y deshacer y rehacer;
  - cerrar y abrir la app y ver las imágenes en su sitio, en el editor y en la tarjeta;
  - eliminar una nota con imágenes y recuperarla con "Deshacer";
  - recorrer las imágenes con VoiceOver.
- Demo manual en un iPhone físico: hacer una foto con la cámara, y denegar y conceder el permiso.

## Dudas abiertas
- Ninguna. Resueltas con el usuario el 2026-12-10: imágenes dentro del contenido en la posición del cursor; origen fototeca, cámara y portapapeles; tarjetas con las imágenes en su sitio; solo borrar (sin pantalla completa, mover ni redimensionar); sin límite de imágenes; deshacer y rehacer incluyen las imágenes; una sola foto cada vez desde la fototeca; la imagen parte el párrafo si el cursor está en medio; con el cursor en una tarea, en el título o sin foco, la imagen va al final del contenido; GIF y Live Photos como imagen fija.
