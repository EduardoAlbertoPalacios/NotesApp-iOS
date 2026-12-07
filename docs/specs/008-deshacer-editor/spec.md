# Spec 008 — Deshacer y rehacer en el editor

> **Estado:** borrador · **Fecha:** 2026-12-07 · **Origen:** spec 005 de Android («Deshacer en el editor»), adaptada a iOS

## Contexto y objetivo

La barra del editor muestra el botón «Deshacer» desde la spec 002 (RF-45), pero no hace nada (RF-46). Si el usuario borra un párrafo por error, pega encima de un texto, quita un formato o convierte líneas en tareas sin querer, solo puede rehacerlo a mano, y como la nota se guarda sola, ese error queda guardado enseguida. Además, los gestos de deshacer del sistema (agitar, tres dedos, ⌘Z) ya actúan sobre el contenido con un historial propio y reglas no definidas (specs 006 y 007 los dejaron fuera de alcance; la 007 solo exigió guardar lo que muestra el editor, RF-41).

**Objetivo:** que el usuario pueda volver atrás, paso a paso, los cambios que hizo en el título y el contenido de la nota mientras la tiene abierta, con un único historial y las mismas reglas tanto desde el botón como desde los gestos y atajos del sistema, y que pueda rehacer lo deshecho con esos gestos.

**Diferencias respecto a Android** (decididas con el usuario el 2026-12-07):

- Los gestos y atajos de deshacer del sistema comparten historial y reglas con el botón (en Android no existen).
- Se puede rehacer, pero solo con los gestos y atajos del sistema; la barra no gana ningún botón.
- Las acciones del sistema se nombran solo «Deshacer» y «Rehacer», sin indicar el tipo de cambio.
- Deshacer con el teclado oculto lo muestra y desplaza el editor hasta el cambio; los gestos y atajos del sistema también funcionan con el teclado oculto.
- Las imágenes no existen en iOS (el botón «Imagen» sigue sin función), así que no aparecen en los requisitos.

## Usuarios / actores

- **Usuario que escribe o edita una nota:** quiere recuperar lo que borró o cambió por error sin reescribirlo.
- **Usuario con teclado físico o que usa gestos de edición del sistema:** espera que ⌘Z, ⇧⌘Z, agitar y los gestos de tres dedos funcionen como el botón.

## Historias de usuario

- H1: Como usuario quiero deshacer lo último que escribí o borré para recuperar el texto tal como estaba.
- H2: Como usuario quiero deshacer un formato o un cambio en las tareas para volver al aspecto anterior de la nota.
- H3: Como usuario quiero deshacer varios pasos seguidos para volver a un punto anterior de la edición.
- H4: Como usuario quiero saber si hay algo que deshacer para no tocar un botón que no hará nada.
- H5: Como usuario quiero que agitar, los gestos de tres dedos y ⌘Z deshagan lo mismo que el botón para no obtener resultados distintos según cómo deshaga.
- H6: Como usuario quiero rehacer lo que deshice por error para no tener que volver a escribirlo.

## Requisitos funcionales (criterios de aceptación en EARS)

**Botón «Deshacer»**
- RF-1: CUANDO el usuario toque el botón «Deshacer» de la barra del editor con pasos que deshacer, EL SISTEMA deshará el último paso (sustituye a RF-46 de la spec 002 para este botón).
- RF-2: MIENTRAS no haya ningún paso que deshacer, EL SISTEMA mostrará deshabilitado el botón «Deshacer».
- RF-3: MIENTRAS haya pasos que deshacer, EL SISTEMA mostrará habilitado el botón «Deshacer», tenga el cursor el título, el contenido o ningún campo.
- RF-4: CUANDO el usuario abra una nota, nueva o existente, EL SISTEMA empezará con el historial de deshacer vacío.
- RF-5: CUANDO el usuario abra una nota, nueva o existente, EL SISTEMA empezará con el historial de rehacer vacío.

**Gestos y atajos del sistema**
- RF-6: CUANDO el usuario use un gesto o atajo de deshacer del sistema (agitar y elegir «Deshacer», deslizar con tres dedos hacia la izquierda, ⌘Z en un teclado físico), EL SISTEMA hará lo mismo que al tocar el botón «Deshacer», tenga el cursor el título, el contenido o ningún campo.
- RF-7: EL SISTEMA usará un único historial de deshacer para el título y el contenido, compartido por el botón y los gestos y atajos del sistema.
- RF-8: SI el usuario usa un gesto o atajo de deshacer del sistema sin pasos que deshacer, ENTONCES EL SISTEMA no cambiará la nota.
- RF-9: EL SISTEMA nombrará las acciones que ofrece el sistema (alerta al agitar, menús con teclado físico) solo como «Deshacer» y «Rehacer», sin indicar el tipo de cambio.
- RF-10: EL SISTEMA aplicará a los gestos y atajos del sistema las reglas de RF-17 a RF-46 igual que al botón (sustituye a RF-41 de la spec 007).

**Rehacer**
- RF-11: CUANDO el usuario use un gesto o atajo de rehacer del sistema (agitar y elegir «Rehacer», deslizar con tres dedos hacia la derecha, ⇧⌘Z en un teclado físico) con pasos que rehacer, EL SISTEMA volverá a aplicar el último paso deshecho, tenga el cursor el título, el contenido o ningún campo.
- RF-12: CUANDO el usuario deshaga un paso, EL SISTEMA añadirá ese paso al historial de rehacer.
- RF-13: CUANDO el usuario rehaga un paso, EL SISTEMA lo devolverá al historial de deshacer.
- RF-14: CUANDO el usuario rehaga varias veces, EL SISTEMA rehará los pasos uno a uno, del último deshecho al primero.
- RF-15: CUANDO se registre un paso nuevo en el historial de deshacer, EL SISTEMA vaciará el historial de rehacer.
- RF-16: SI el usuario usa un gesto o atajo de rehacer del sistema sin pasos que rehacer, ENTONCES EL SISTEMA no cambiará la nota.
- RF-17: EL SISTEMA no mostrará ningún botón de rehacer en la barra del editor.

**Qué entra en el historial**
- RF-18: CUANDO el usuario escriba o borre texto en el título, EL SISTEMA lo registrará como un cambio deshacible.
- RF-19: CUANDO el usuario escriba o borre texto en el contenido, EL SISTEMA lo registrará como un cambio deshacible.
- RF-20: CUANDO el usuario pegue o corte texto en el título o el contenido, EL SISTEMA lo registrará como un paso propio.
- RF-21: CUANDO el usuario aplique o quite un formato a una selección del contenido, EL SISTEMA lo registrará como un paso propio.
- RF-22: CUANDO el usuario toque el botón «Lista de tareas» y cambien las tareas, EL SISTEMA lo registrará como un paso propio.
- RF-23: CUANDO el usuario marque o desmarque una tarea, EL SISTEMA lo registrará como un paso propio.
- RF-24: CUANDO el usuario active o desactive un formato sin texto seleccionado, EL SISTEMA no registrará ningún paso.
- RF-25: CUANDO el usuario cambie el color, la categoría o el estado de fijada de la nota, EL SISTEMA no registrará ningún paso.

**Agrupación de lo escrito**
- RF-26: MIENTRAS el usuario escriba caracteres seguidos en un mismo campo, EL SISTEMA los agrupará en un solo paso.
- RF-27: MIENTRAS el usuario borre caracteres seguidos en un mismo campo, EL SISTEMA los agrupará en un solo paso.
- RF-28: CUANDO el usuario escriba un espacio, EL SISTEMA cerrará el paso de escritura en curso, incluido ese espacio.
- RF-29: CUANDO el usuario escriba un salto de línea, EL SISTEMA cerrará el paso de escritura en curso, incluido ese salto y los cambios que provoque en las tareas.
- RF-30: CUANDO pase 1 segundo sin que el usuario escriba ni borre, EL SISTEMA cerrará el paso en curso.
- RF-31: CUANDO el usuario pase de escribir a borrar, o de borrar a escribir, EL SISTEMA cerrará el paso en curso.
- RF-32: CUANDO el usuario mueva el cursor a otra posición o a otro campo, EL SISTEMA cerrará el paso en curso.
- RF-33: CUANDO el usuario haga un cambio que es un paso propio (RF-20 a RF-23), EL SISTEMA cerrará antes el paso de escritura en curso.
- RF-34: CUANDO el usuario deshaga un paso con un paso de escritura en curso, EL SISTEMA cerrará antes ese paso y lo deshará completo.

**Deshacer y rehacer**
- RF-35: CUANDO el usuario deshaga un paso, EL SISTEMA devolverá el título y el contenido al estado anterior a ese paso.
- RF-36: CUANDO el usuario rehaga un paso, EL SISTEMA devolverá el título y el contenido al estado posterior a ese paso.
- RF-37: CUANDO el usuario deshaga o rehaga un paso, EL SISTEMA restaurará el formato del contenido tal como estaba en el estado al que vuelve.
- RF-38: CUANDO el usuario deshaga o rehaga un paso, EL SISTEMA restaurará las tareas, con su estado de completada o pendiente, tal como estaban en el estado al que vuelve.
- RF-39: CUANDO el usuario toque «Deshacer» varias veces, EL SISTEMA deshará los pasos uno a uno, del más reciente al más antiguo.
- RF-40: CUANDO el usuario deshaga un paso, EL SISTEMA colocará el cursor en el campo y la posición donde estaba antes de ese paso.
- RF-41: CUANDO el usuario rehaga un paso, EL SISTEMA colocará el cursor en el campo y la posición donde estaba después de ese paso.
- RF-42: CUANDO el usuario deshaga o rehaga un paso, EL SISTEMA tomará como formatos activos los del carácter inmediatamente anterior al cursor, como al mover el cursor (spec 006, RF-16 y RF-17).
- RF-43: SI el usuario deshace o rehace un paso con el teclado oculto, ENTONCES EL SISTEMA mostrará el teclado.
- RF-44: CUANDO el usuario deshaga o rehaga un paso, EL SISTEMA desplazará el editor hasta que la posición del cursor quede visible.
- RF-45: CUANDO el usuario deshaga o rehaga un paso, EL SISTEMA no cambiará el color, la categoría ni el estado de fijada de la nota.
- RF-46: SI el historial de deshacer supera los 100 pasos, ENTONCES EL SISTEMA descartará el paso más antiguo.

**Duración del historial**
- RF-47: CUANDO el usuario gire el dispositivo, EL SISTEMA conservará los historiales de deshacer y rehacer.
- RF-48: CUANDO la app vuelva de segundo plano sin que el sistema la haya cerrado, EL SISTEMA conservará los historiales de deshacer y rehacer.
- RF-49: CUANDO el usuario salga del editor, EL SISTEMA descartará los historiales de deshacer y rehacer de esa nota.

**Guardado**
- RF-50: CUANDO el usuario deshaga o rehaga un paso, EL SISTEMA guardará la nota con el mismo guardado automático que un cambio de texto (spec 002, RF-24).
- RF-51: CUANDO el usuario deshaga o rehaga un paso, EL SISTEMA actualizará la fecha de última edición de la nota (spec 002, RF-27).
- RF-52: SI tras deshacer o rehacer un paso la nota queda igual que al abrirla (título, contenido, formato, tareas, color, categoría y estado de fijada), ENTONCES EL SISTEMA restaurará la fecha de última edición que tenía al abrirla, en lugar de aplicar RF-51.

## Requisitos no funcionales

- **Aspecto:** el botón «Deshacer» sigue el diseño del editor (spec 002, RF-45); deshabilitado, se ve como los demás botones deshabilitados de la barra.
- **Respuesta:** deshacer o rehacer un paso se refleja en pantalla en menos de 100 ms en una nota de 10 000 caracteres en el simulador `iPhone Duo`.
- **Accesibilidad:** VoiceOver anuncia el botón como «Deshacer», el mismo nombre que el botón del aviso de «Mis notas» (spec 003), e indica cuándo está deshabilitado. La zona táctil mide al menos 44 × 44 pt.
- **Datos:** los historiales no se guardan en la base de datos ni fuera de la sesión de edición. Activar esta funcionalidad no altera ninguna nota existente.
- **Idioma:** los textos nuevos, si los hay, están en español y localizados como el resto de la app.

## Casos límite

- CL-1. Escribir «Hola mundo» de corrido: dos pasos, «Hola » y «mundo»; el primer «Deshacer» deja «Hola » (RF-28).
- CL-2. Escribir una palabra larga con una pausa de más de 1 segundo a la mitad: dos pasos, uno por cada parte (RF-30).
- CL-3. Pegar texto encima de una selección: un solo paso; al deshacerlo vuelve el texto seleccionado con su formato y sus tareas (RF-20, RF-37, RF-38).
- CL-4. Intro en una tarea con texto, que crea una tarea nueva (spec 007, RF-14): un paso; al deshacerlo desaparecen el salto y la tarea nueva (RF-29).
- CL-5. Intro en una tarea vacía, que la convierte en texto normal (spec 007, RF-16): un paso; al deshacerlo la línea vuelve a ser tarea.
- CL-6. Borrar al inicio de una tarea, que la convierte en texto (spec 007, RF-17): un paso; al deshacerlo vuelve a ser tarea.
- CL-7. Marcar una tarea con la casilla mientras el cursor está en el título: se registra el paso, y al deshacerlo el cursor va al contenido, a donde estaba antes del paso (RF-40).
- CL-8. Escribir en el contenido, cambiar el color y tocar «Deshacer»: se deshace la escritura y el color se queda (RF-25, RF-45).
- CL-9. Escribir en el título y luego en el contenido, y tocar «Deshacer» dos veces: primero se deshace el contenido y después el título, aunque el cursor esté en el contenido (RF-7).
- CL-10. Deshacer todos los pasos de una nota nueva: queda vacía y se aplican las reglas de nota vacía (spec 002, RF-32 y RF-33; spec 007, RF-42); el botón queda deshabilitado.
- CL-11. Deshacer hasta el estado de apertura en una nota existente: título, contenido, formato y tareas iguales a los del momento de abrirla; el botón queda deshabilitado y la nota recupera su fecha de última edición original (RF-52).
- CL-12. Activar negrita sin selección y escribir: el texto escrito en negrita es un paso de escritura normal; deshacerlo lo quita, y los formatos activos se calculan según RF-42.
- CL-13. Escribir sin pausa ni espacios más de 1 segundo seguido: un solo paso hasta el primer espacio, salto de línea o pausa.
- CL-14. Seleccionar texto y borrarlo con la tecla de borrar: un paso de borrado; al deshacerlo vuelve el texto con su formato y sus tareas.
- CL-15. Deshacer hasta el estado de apertura después de cambiar el color: el color sigue siendo el nuevo, así que la nota no es igual que al abrirla y la fecha no se restaura (se aplica RF-51).
- CL-16. Hacer 101 pasos y deshacer 101 veces: se deshacen los 100 más recientes y el botón queda deshabilitado; el primer paso no se puede deshacer (RF-46).
- CL-17. Deshacer con el botón y después con ⌘Z: se deshacen dos pasos consecutivos del mismo historial (RF-6, RF-7).
- CL-18. Escribir en el título y agitar con el cursor en el contenido: la alerta ofrece «Deshacer» y deshace lo escrito en el título; el cursor vuelve al título (RF-7, RF-40).
- CL-19. Deshacer dos pasos, rehacer uno con tres dedos hacia la derecha y escribir: el paso que quedaba por rehacer se pierde; ⇧⌘Z no cambia la nota (RF-15, RF-16).
- CL-20. Rehacer hasta el último paso: la nota vuelve a como estaba antes de deshacer, con formato, tareas y cursor (RF-36 a RF-38, RF-41).
- CL-21. Cerrar el teclado, desplazarse al final de una nota larga y tocar «Deshacer» sobre un cambio del principio: se abre el teclado y el editor se desplaza hasta el cambio (RF-43, RF-44).
- CL-22. Escribir y tocar «Deshacer» antes de que pase 1 segundo: se deshace todo lo escrito desde el último cierre de paso (RF-34).
- CL-23. Eliminar la nota desde el menú ⋯ y recuperarla con el «Deshacer» del aviso de «Mis notas» (spec 003): son cosas distintas; al reabrirla, el botón «Deshacer» del editor aparece deshabilitado (RF-4, RF-49).
- CL-24. Agitar sin pasos que deshacer ni rehacer: la nota no cambia (RF-8, RF-16).
- CL-25. Escribir, cerrar el teclado y agitar o pulsar ⌘Z: se deshace lo escrito, se abre el teclado y el editor se desplaza hasta el cambio (RF-6, RF-43, RF-44).

## Fuera de alcance

- Un botón o elemento visible de rehacer en la barra del editor.
- Nombrar el tipo de cambio en las acciones de deshacer y rehacer del sistema.
- Deshacer o rehacer cambios de color, categoría o estado de fijada.
- Deshacer el borrado de una nota completa desde el editor (ya existe el aviso de «Mis notas», spec 003).
- Conservar los historiales al salir del editor, entre sesiones o si el sistema cierra la app en segundo plano.
- Mostrar una lista o vista previa del historial de cambios.
- Deshacer desde la pantalla «Mis notas».
- Imágenes (siguen sin función).

## Criterios de finalización

- Todos los requisitos RF-1 a RF-52 y los casos límite CL-1 a CL-25 tienen pruebas que los verifican y pasan, salvo los que solo se pueden comprobar a mano (agitar el dispositivo, gestos de tres dedos), que se listan como verificación manual.
- Pruebas unitarias del paquete y pruebas de UI en verde; `architecture-reviewer` sin violaciones.
- Demo manual en el simulador `iPhone Duo`:
  - escribir varias palabras y deshacerlas una a una;
  - pegar y deshacer;
  - aplicar negrita a una selección y deshacer;
  - crear tareas con Intro, marcar una y deshacer ambos pasos;
  - deshacer con el botón, con ⌘Z, agitando (Dispositivo › Agitar) y con tres dedos, y rehacer con ⇧⌘Z y tres dedos;
  - deshacer con el teclado oculto y la nota desplazada;
  - girar el dispositivo y seguir deshaciendo;
  - salir y reabrir la nota: el botón aparece deshabilitado.
- VoiceOver comprobado en el botón (nombre y estado deshabilitado).

## Dudas abiertas

- Ninguna. Resueltas con el usuario el 2026-12-07: los gestos y atajos del sistema funcionan también con el teclado oculto (RF-6, RF-11), y el botón del editor se llama «Deshacer», igual que el del aviso de «Mis notas».
