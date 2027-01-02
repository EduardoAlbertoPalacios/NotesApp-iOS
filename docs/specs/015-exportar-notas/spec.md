# Spec 015 — Exportar notas

> **Cambiada por la [spec 017](../017-ayuda-y-comentarios/spec.md) (ayuda y comentarios):** la fila "Ayuda y comentarios" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 016](../016-guardado-automatico/spec.md) (guardado automático activable):** la fila "Guardado automático" ya funciona ("Fuera de alcance"). Se exporta la última versión guardada de cada nota.

> Estado: aprobada · Fecha: 2026-12-28 · Base: spec 011 "Exportar notas" de la versión Android (2026-11-12), adaptada a iOS · Diseño: fila "Exportar notas" de "Ajustes" en el Figma `JyeMmyDAEO1Y52QnwKwgGH`; la pantalla de selección no tiene marco, su referencia es una captura de la versión Android.

## Contexto y objetivo
Las notas solo se pueden leer dentro de la app. La spec 013 permite compartir una nota cada vez, como texto sin formato, pero no hay forma de sacar varias notas en documentos que se lean o se impriman fuera de la app. "Ajustes" ya muestra la fila "Exportar notas" ("Crea una copia de tus ideas"), pero atenuada. Esta iteración permite elegir una o varias notas y guardarlas como PDF, un archivo por nota, en el lugar que elija el usuario.

Respecto a Android se adapta a lo que ya existe en iOS:
- **Una sola nota:** se guarda el PDF directamente. Con dos o más se guarda un .zip, como en Android.
- **Imágenes:** en iOS cada imagen ocupa un lugar entre los párrafos (spec 010), así que el PDF la muestra en esa posición y no al final.
- **Volver durante la exportación:** la cancela y lleva a "Ajustes". La spec de Android no lo definía.
- **Papelera:** las notas eliminadas no se pueden exportar (spec 014, RF-8).

Relación con otras specs:
- **Spec 005:** la fila "Exportar notas" deja de estar atenuada (RF-10 y RF-11). Sustituye su mención en "Fuera de alcance".
- **Specs 006 y 007:** sustituye en parte sus líneas de "Fuera de alcance" sobre exportar con formato y con tareas.
- **Specs 011, 012, 013 y 014:** sustituye la mención a "Exportar notas" en su "Fuera de alcance".

## Usuarios / actores
- **Usuario que quiere leer sus notas fuera de la app:** en el ordenador, en otra app o en papel.
- **Usuario que quiere guardar una copia legible de algunas notas:** en el dispositivo o en un servicio de almacenamiento.
- **Selector de archivos del sistema:** permite elegir dónde se guarda el archivo y con qué nombre.

## Historias de usuario
- H1: Como usuario quiero elegir qué notas exportar para no sacar las que no me interesan.
- H2: Como usuario quiero que cada nota sea un PDF aparte para abrir o enviar solo la que necesito.
- H3: Como usuario quiero que el PDF conserve el formato, las tareas y las imágenes para leer la nota completa fuera de la app.
- H4: Como usuario quiero elegir dónde se guardan para encontrarlas luego.
- H5: Como usuario quiero poder cancelar una exportación larga para no tener que esperar a que termine.

## Definiciones
- **Archivo exportado:** el PDF de la nota si se exporta una sola, o el .zip si se exportan dos o más.
- **Preparar:** generar los PDF y, si corresponde, el .zip, antes de elegir dónde guardarlo.

## Requisitos funcionales (criterios de aceptación en EARS)

**Entrada**
- RF-1: EL SISTEMA mostrará habilitada la fila "Exportar notas" de "Ajustes".
- RF-2: CUANDO el usuario toque la fila "Exportar notas", EL SISTEMA abrirá la pantalla "Exportar notas".
- RF-3: CUANDO el usuario toque el botón de volver sin una exportación en curso, EL SISTEMA volverá a "Ajustes".
- RF-4: SI no hay ninguna nota, ENTONCES EL SISTEMA mostrará en la pantalla el texto "No hay notas para exportar" en lugar de la lista.
- RF-5: SI las notas no se pueden leer, ENTONCES EL SISTEMA mostrará en la pantalla el texto "No se pudieron cargar las notas" en lugar de la lista.

**Selección**
- RF-6: EL SISTEMA listará todas las notas de "Mis notas", en el mismo orden que con el filtro "Todas" (spec 001, RF-10 y RF-11).
- RF-7: EL SISTEMA excluirá de la lista las notas de la papelera.
- RF-8: EL SISTEMA mostrará en cada fila una casilla y el título de la nota, o "Sin título" si no lo tiene.
- RF-9: CUANDO el usuario abra la pantalla, EL SISTEMA mostrará todas las notas sin seleccionar.
- RF-10: CUANDO el usuario toque una fila, EL SISTEMA cambiará la nota entre seleccionada y no seleccionada.
- RF-11: CUANDO el usuario toque "Seleccionar todas", EL SISTEMA seleccionará todas las notas.
- RF-12: MIENTRAS todas las notas estén seleccionadas, EL SISTEMA mostrará "Quitar selección" en lugar de "Seleccionar todas".
- RF-13: CUANDO el usuario toque "Quitar selección", EL SISTEMA dejará todas las notas sin seleccionar.
- RF-14: EL SISTEMA mostrará sobre la lista el número de notas seleccionadas ("0 seleccionadas", "1 seleccionada", "2 seleccionadas").
- RF-15: MIENTRAS no haya ninguna nota seleccionada, EL SISTEMA mostrará deshabilitado el botón "Exportar".
- RF-16: MIENTRAS la pantalla muestre los textos de RF-4 o RF-5, EL SISTEMA no mostrará el contador, "Seleccionar todas" ni "Exportar".

**Preparar y cancelar**
- RF-17: CUANDO el usuario toque "Exportar", EL SISTEMA preparará el archivo exportado con las notas seleccionadas.
- RF-18: MIENTRAS se prepare o se guarde el archivo, EL SISTEMA mostrará un indicador de progreso.
- RF-19: MIENTRAS se prepare o se guarde el archivo, EL SISTEMA no permitirá cambiar la selección.
- RF-20: MIENTRAS se prepare o se guarde el archivo, EL SISTEMA no permitirá iniciar otra exportación.
- RF-21: CUANDO el usuario vuelva atrás mientras se prepara el archivo, EL SISTEMA cancelará la exportación sin guardar ningún archivo.
- RF-22: CUANDO el usuario cancele la exportación por RF-21, EL SISTEMA volverá a "Ajustes" sin mostrar ningún aviso.
- RF-23: CUANDO el usuario gire el dispositivo mientras se prepara el archivo, EL SISTEMA continuará la exportación.
- RF-24: CUANDO la app vuelva a primer plano con una exportación a medias, EL SISTEMA continuará la exportación.
- RF-25: SI la app se cierra mientras se prepara el archivo, ENTONCES EL SISTEMA no dejará ningún archivo en el destino.

**Guardar**
- RF-26: CUANDO termine de preparar el archivo, EL SISTEMA abrirá el selector de archivos del sistema para elegir dónde guardarlo.
- RF-27: DONDE se exporte una sola nota, EL SISTEMA guardará un PDF.
- RF-28: DONDE se exporten dos o más notas, EL SISTEMA guardará un .zip con un PDF por cada nota.
- RF-29: EL SISTEMA propondrá como nombre del .zip "Notas AAAA-MM-DD HH.MM.zip", con la fecha y la hora locales de la exportación, en formato de 24 horas. **Cambio (2026-12-28):** antes solo llevaba la fecha; con la hora se repite menos el nombre (CL-14).
- RF-30: SI el usuario cierra el selector sin guardar, ENTONCES EL SISTEMA volverá a la pantalla "Exportar notas" con la misma selección.
- RF-31: CUANDO termine de guardar el archivo, EL SISTEMA volverá a "Ajustes".
- RF-32: CUANDO termine de guardar el archivo, EL SISTEMA mostrará en "Ajustes" el aviso "N notas exportadas" ("1 nota exportada" con una sola).
- RF-33: SI el archivo no se puede preparar o el selector no se puede abrir, ENTONCES EL SISTEMA mostrará el aviso "No se pudieron exportar las notas". **Cambio (2026-12-28):** si falla el guardado en el destino, el error lo muestra iOS (CL-16).
- RF-34: SI el archivo no se puede preparar o guardar, ENTONCES EL SISTEMA mantendrá la pantalla "Exportar notas" con la misma selección.
- RF-35: SI el PDF de alguna nota no se puede generar, ENTONCES EL SISTEMA tratará toda la exportación como fallida (RF-33), sin guardar las demás.
- RF-36: SI el archivo no se puede guardar, ENTONCES EL SISTEMA no dejará en el destino un archivo incompleto.
- RF-37: CUANDO la exportación termine, falle o se cancele, EL SISTEMA borrará del almacenamiento de la app los archivos preparados.
- RF-38: CUANDO el usuario exporte notas, EL SISTEMA no modificará ninguna nota ni su fecha de última edición.

**Nombres de los PDF**
- RF-39: EL SISTEMA nombrará cada PDF con el título de la nota y la extensión ".pdf".
- RF-40: SI la nota no tiene título, ENTONCES EL SISTEMA nombrará su PDF "Sin título.pdf".
- RF-41: SI el título contiene saltos de línea o alguno de los caracteres `/ \ : * ? " < > |`, ENTONCES EL SISTEMA sustituirá cada uno por "_" en el nombre.
- RF-42: SI el título tiene más de 100 caracteres, ENTONCES EL SISTEMA usará solo los 100 primeros en el nombre.
- RF-43: SI dos PDF del mismo .zip tendrían el mismo nombre, sin distinguir mayúsculas, ENTONCES EL SISTEMA añadirá " (2)", " (3)"… a los siguientes, en el orden de la lista.

**Contenido de cada PDF**
- RF-44: DONDE la nota tenga título, EL SISTEMA lo mostrará como encabezado al principio del PDF.
- RF-45: SI la nota no tiene título, ENTONCES EL SISTEMA generará el PDF sin encabezado.
- RF-46: DONDE la nota tenga categoría, EL SISTEMA mostrará su nombre ("Trabajo" o "Personal") antes del contenido.
- RF-47: EL SISTEMA mostrará antes del contenido la fecha de última edición, siempre completa, como "12 nov 2026, 10:30", y nunca "Hoy" ni "Ayer".
- RF-48: EL SISTEMA mostrará el contenido con su negrita, subrayado y tachado, incluido el de las tareas.
- RF-49: EL SISTEMA mostrará delante de cada tarea una casilla, vacía si está pendiente o marcada si está completada.
- RF-50: EL SISTEMA mostrará tachado el texto de las tareas completadas, como en el editor (spec 007, RF-29).
- RF-51: DONDE la nota tenga imágenes, EL SISTEMA mostrará cada una en su posición dentro del contenido.
- RF-52: SI una imagen es más ancha que el espacio útil de la página, ENTONCES EL SISTEMA la reducirá a ese ancho con sus proporciones originales.
- RF-53: SI una imagen es más alta que el espacio útil de la página, ENTONCES EL SISTEMA la reducirá con sus proporciones originales hasta que quepa en una página.
- RF-54: SI una imagen es más pequeña que el espacio útil de la página, ENTONCES EL SISTEMA la mostrará a su tamaño, sin ampliarla (spec 010, RF-28).
- RF-55: EL SISTEMA no partirá ninguna imagen entre dos páginas.
- RF-56: SI el contenido no cabe en una página, ENTONCES EL SISTEMA lo continuará en las siguientes.
- RF-57: EL SISTEMA generará los PDF con fondo blanco y texto negro, sea cual sea el tema de la app o el color de la nota.
- RF-58: EL SISTEMA generará páginas verticales de tamaño A4 (210 × 297 mm).
- RF-59: EL SISTEMA generará el texto de los PDF como texto que se puede seleccionar y buscar.
- RF-60: EL SISTEMA generará los PDF con el mismo tamaño de letra, sea cual sea el tamaño de texto del sistema.
- RF-61: SI una imagen de la nota no se puede leer, ENTONCES EL SISTEMA generará el PDF sin ella.
- RF-62: SI se omitió alguna imagen, ENTONCES EL SISTEMA añadirá al aviso de RF-32 el texto "Algunas imágenes no se pudieron incluir".

**Accesibilidad**
- RF-63: CUANDO VoiceOver enfoque una fila de la lista, EL SISTEMA leerá el título de la nota e indicará si está seleccionada.
- RF-64: CUANDO VoiceOver enfoque "Seleccionar todas", "Quitar selección" o "Exportar", EL SISTEMA leerá ese mismo texto.
- RF-65: MIENTRAS el botón "Exportar" esté deshabilitado, EL SISTEMA hará que VoiceOver lo anuncie como atenuado.
- RF-66: CUANDO empiece la preparación del archivo, EL SISTEMA anunciará a VoiceOver "Exportando notas".
- RF-67: CUANDO aparezca el aviso de RF-32 o de RF-33, EL SISTEMA anunciará su texto a VoiceOver.
- RF-68: CUANDO el usuario cambie el tamaño de texto del sistema, EL SISTEMA ajustará el tamaño de los textos de la pantalla "Exportar notas".

## Requisitos no funcionales
- **Plataformas:** iPhone y iPad con iOS 27 o posterior.
- **Apariencia:** la pantalla sigue la captura de Android: botón de volver y título arriba, contador a la izquierda y "Seleccionar todas" a la derecha, filas agrupadas en un bloque con separadores, y "Exportar" fijo abajo a todo el ancho.
- **Tema:** la pantalla sigue el tema elegido en la app (spec 011).
- **Respuesta:** mientras se prepara una exportación de 20 notas con 5 fotos de 12 megapíxeles cada una, la interfaz no se bloquea más de 100 ms seguidos y la app no se cierra por falta de memoria, en el simulador `iPhone Duo`.
- **Accesibilidad:** la zona táctil de cada fila y botón mide al menos 44 × 44 pt.
- **Privacidad:** los archivos solo se guardan en el destino que elige el usuario; la app no los envía a ningún servicio por su cuenta.
- **Idioma:** todos los textos visibles nuevos en español.

## Casos límite
- CL-1: Una sola nota en la app y seleccionada: se guarda un PDF, y se muestra "Quitar selección" (RF-12, RF-27).
- CL-2: Nota solo con imágenes: "Sin título.pdf", con la fecha y las imágenes (RF-40, RF-45).
- CL-3: Nota solo con título: PDF con el encabezado y la fecha.
- CL-4: Tres notas "Compra", "compra" y "Compra": "Compra.pdf", "compra (2).pdf" y "Compra (3).pdf" (RF-43).
- CL-5: Dos títulos de más de 100 caracteres con los 100 primeros iguales: el segundo lleva " (2)" (RF-42, RF-43).
- CL-6: Notas "A", "A" y "A (2)": ningún nombre se repite dentro del .zip (RF-43).
- CL-7: Título "///": "___.pdf" (RF-41).
- CL-8: Título con tildes o emojis: se conservan en el nombre y en el PDF.
- CL-9: Título que empieza por punto, como ".ideas": el archivo queda visible en la app Archivos.
- CL-10: Tarea vacía: casilla sin texto (RF-49).
- CL-11: Captura de pantalla muy larga: se reduce a una página (RF-53).
- CL-12: Imagen que el editor muestra como "Imagen no disponible": se omite con aviso (RF-61, RF-62).
- CL-13: Nota cuya única parte es una imagen que no se puede leer: PDF solo con la fecha, con aviso (RF-61, RF-62).
- CL-14: Archivo con el mismo nombre en el destino: lo resuelve el selector del sistema. **Nota (2026-12-28):** en el simulador (iOS 27.1), "Conservar ambos" sustituye el archivo anterior; ocurre también en una app mínima, sin código de esta app. Por eso el .zip lleva la hora (RF-29). Sigue pudiendo ocurrir con dos .zip del mismo minuto y con los PDF de una sola nota.
- CL-15: Cambiar el nombre propuesto en el selector: se guarda con el nombre que ponga el usuario.
- CL-16: Destino lleno o sin permiso de escritura: aviso de error, sin archivo incompleto (RF-36). **Decidido con el usuario (2026-12-28):** si falla al guardar en el destino, el error lo muestra iOS en su propio selector; el aviso de RF-33 aparece si falla la preparación o si el selector no se puede abrir.
- CL-17: Sin espacio en el dispositivo para preparar el archivo: aviso de error (RF-33).
- CL-18: Gesto de volver desde el borde durante la preparación: cancela igual que el botón (RF-21).
- CL-19: Volver sin exportar y abrir de nuevo la pantalla: ninguna nota seleccionada (RF-9).
- CL-20: En iPad con dos ventanas, una nota seleccionada que se elimina en la otra: desaparece de la lista y de la selección.
- CL-21: En iPad con dos ventanas, una nota que se edita en la otra durante la preparación: se exporta como estaba guardada al tocar "Exportar".
- CL-22: Título con muchos emojis cuyo nombre supera lo que admite el sistema aunque no pase de 100 caracteres: se corta en el último carácter completo que cabe (matiza RF-42; añadido el 2026-12-28 con el plan).

## Fuera de alcance
- Importar notas o restaurar una copia de seguridad.
- Otros formatos (texto, Markdown, HTML) o un solo PDF con todas las notas.
- Exportar con el color de la nota como fondo.
- Seleccionar por categoría o con búsqueda en la pantalla "Exportar notas".
- Exportar desde "Mis notas", desde el editor o desde la papelera.
- Enviar los PDF por el menú de compartir del sistema.
- Proteger los PDF o el .zip con contraseña.
- Elegir el tamaño de página, o usar Carta u otro tamaño según la región.
- Exportaciones programadas o automáticas.
- Seguir preparando el archivo con la app cerrada o en segundo plano.
- Mostrar un porcentaje de progreso o el tiempo restante.
- Hacer funcionar las filas "Guardado automático" y "Ayuda y comentarios", que siguen atenuadas.

## Criterios de finalización
- Todos los RF con prueba en verde (unitarias y de UI), salvo lo que ocurre dentro del selector del sistema, que se comprueba en la demo.
- Los casos límite tienen prueba, salvo los de iPad (CL-20 y CL-21) en pantalla, porque no hay simulador de iPad disponible.
- La app compila sin errores.
- El agente `architecture-reviewer` responde "Sin violaciones de arquitectura".
- Specs 005, 006, 007, 011, 012, 013 y 014 anotadas donde esta las sustituye.
- Demo manual en el simulador `iPhone Duo`, en tema claro y oscuro:
  - Exportar varias notas con formato, tareas, categoría e imágenes, descomprimir el .zip en Archivos y abrir los PDF.
  - Exportar una sola nota y abrir su PDF.
  - Exportar notas con títulos repetidos y una sin título.
  - Cerrar el selector sin guardar y comprobar que se conserva la selección.
  - Volver atrás durante una exportación larga y comprobar que no queda ningún archivo.
  - Recorrer la pantalla con VoiceOver y con texto grande.

## Dudas abiertas
Ninguna. Resueltas con el usuario el 2026-12-28: con una nota se guarda el PDF directamente y con dos o más un .zip (RF-27, RF-28); volver atrás durante la preparación cancela la exportación y lleva a "Ajustes" (RF-21, RF-22).

Propuestas en el borrador y aprobadas con la spec: las imágenes van en su posición (RF-51); el texto de las tareas completadas sale tachado (RF-50); si falla el PDF de una nota no se exporta ninguna (RF-35); las imágenes pequeñas no se amplían (RF-54); el texto de los PDF se puede seleccionar y buscar (RF-59); el aviso final aparece en "Ajustes" e incluye el de las imágenes omitidas (RF-32, RF-62).
