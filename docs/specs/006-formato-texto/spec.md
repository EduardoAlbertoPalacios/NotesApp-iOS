# Spec 006 — Formato de texto en las notas

> **Cambiada por la [spec 015](../015-exportar-notas/spec.md) (exportar notas):** las notas con formato ya se pueden exportar como PDF ("Fuera de alcance").

> Estado: aprobada · Fecha: 2026-12-01 · Base: spec "Formato de texto en las notas" de la versión Android (2026-10-19), adaptada a iOS.

## Contexto y objetivo
El editor muestra en su barra el botón "Formato de texto" ("Aa") desde la spec 002 (RF-45), pero no hace nada: el contenido de una nota es solo texto plano. Sin formato, el usuario no puede destacar lo importante (una fecha, un acuerdo) ni marcar lo que ya no aplica sin borrarlo. Esta iteración permite aplicar negrita, subrayado y tachado al contenido de las notas desde el botón "Aa", conservar ese formato al guardar y verlo también en las tarjetas de "Mis notas". Respecto a Android se adapta a lo que ya existe en iOS: las tarjetas muestran el contenido completo sin recortarlo (spec 001, RF-14), la búsqueda ignora mayúsculas y acentos (spec 004) y una nota eliminada se puede recuperar con "Deshacer" (spec 003).

## Usuarios / actores
- Persona que toma notas de reuniones o tareas en iPhone o iPad y quiere destacar decisiones o fechas.
- Persona que lleva listas escritas como texto y quiere tachar lo que ya hizo sin perderlo de vista.
- Persona que usa VoiceOver y necesita saber qué partes del contenido tienen formato.

## Historias de usuario
- H1: Como usuario quiero seleccionar un fragmento del contenido y ponerlo en negrita, subrayado o tachado para destacarlo o marcarlo como hecho.
- H2: Como usuario quiero activar un formato antes de escribir para que lo siguiente que escriba salga con ese formato sin tener que volver atrás a seleccionarlo.
- H3: Como usuario quiero ver en las tarjetas de "Mis notas" el formato que apliqué para reconocer de un vistazo lo importante de cada nota.
- H4: Como usuario quiero que el formato se guarde con la nota para encontrarlo igual cuando la vuelva a abrir.
- H5: Como usuario de VoiceOver quiero que se me anuncie el formato del contenido en el editor para saber qué está destacado o tachado.

## Requisitos funcionales (criterios de aceptación en EARS)

**Botón y menú de formato**
- RF-1: MIENTRAS el cursor esté en el contenido de la nota, EL SISTEMA mostrará habilitado el botón "Formato de texto".
- RF-2: MIENTRAS el cursor esté en el título de la nota, EL SISTEMA mostrará deshabilitado el botón "Formato de texto".
- RF-3: MIENTRAS ningún campo del editor tenga el cursor, EL SISTEMA mostrará deshabilitado el botón "Formato de texto".
- RF-4: CUANDO el usuario toque el botón "Formato de texto", EL SISTEMA mostrará un menú emergente con las opciones "Negrita", "Subrayado" y "Tachado", en ese orden.
- RF-5: CUANDO el usuario elija una opción del menú, EL SISTEMA cerrará el menú.
- RF-6: CUANDO el usuario toque fuera del menú abierto, EL SISTEMA cerrará el menú sin cambiar ningún formato.
- RF-7: MIENTRAS haya texto seleccionado y el menú esté abierto, EL SISTEMA marcará como activa cada opción cuyo formato tenga todo el texto seleccionado.
- RF-8: MIENTRAS no haya texto seleccionado y el menú esté abierto, EL SISTEMA marcará como activa cada opción cuyo formato esté activo para lo que se escriba a continuación.

**Aplicar formato a una selección**
- RF-9: CUANDO el usuario elija un formato con un fragmento del contenido seleccionado que no lo tiene en todos sus caracteres, EL SISTEMA aplicará ese formato a todo el fragmento.
- RF-10: CUANDO el usuario elija un formato con un fragmento del contenido seleccionado que lo tiene en todos sus caracteres, EL SISTEMA quitará ese formato de todo el fragmento.
- RF-11: CUANDO el usuario aplique o quite un formato a una selección, EL SISTEMA conservará los demás formatos de cada carácter del fragmento (por ejemplo, un texto en negrita al que se añade subrayado queda en negrita y subrayado).
- RF-12: CUANDO el usuario aplique o quite un formato a una selección, EL SISTEMA mantendrá seleccionado el mismo fragmento.

**Formato activo al escribir**
- RF-13: CUANDO el usuario elija sin texto seleccionado un formato que no está activo, EL SISTEMA activará ese formato para lo que escriba a continuación.
- RF-14: CUANDO el usuario elija sin texto seleccionado un formato que ya está activo, EL SISTEMA lo desactivará para lo que escriba a continuación.
- RF-15: MIENTRAS un formato esté activo, EL SISTEMA aplicará ese formato a cada carácter que el usuario escriba.
- RF-16: CUANDO el usuario mueva el cursor a otra posición del contenido, EL SISTEMA tomará como formatos activos los del carácter inmediatamente anterior al cursor.
- RF-17: CUANDO el usuario mueva el cursor al inicio del contenido, EL SISTEMA dejará sin formatos activos lo que se escriba a continuación.
- RF-38: CUANDO el usuario escriba con un fragmento del contenido seleccionado, EL SISTEMA aplicará al texto escrito los formatos del primer carácter seleccionado (añadido el 2026-12-01 tras la prueba de concepto).

**Alcance del formato**
- RF-18: EL SISTEMA permitirá aplicar formato solo al contenido de la nota.
- RF-19: EL SISTEMA mostrará siempre el título de la nota en texto plano.
- RF-20: EL SISTEMA mostrará siempre sin formato el texto de las tareas de una lista de tareas.
- RF-21: EL SISTEMA no ofrecerá opciones de formato en el menú que aparece sobre el texto seleccionado.
- RF-22: SI el usuario pulsa ⌘B, ⌘I o ⌘U en un teclado físico, ENTONCES EL SISTEMA no cambiará el formato del contenido.

**Pegar texto**
- RF-23: CUANDO el usuario pegue texto en el contenido, EL SISTEMA lo insertará descartando cualquier formato de origen.
- RF-24: CUANDO el usuario pegue texto mientras haya formatos activos, EL SISTEMA aplicará los formatos activos al texto pegado.

**Guardado**
- RF-25: CUANDO el usuario aplique o quite un formato, EL SISTEMA lo guardará con el mismo guardado automático que un cambio de texto (spec 002, RF-24).
- RF-26: CUANDO el usuario aplique o quite un formato a una selección, EL SISTEMA actualizará la fecha de última edición de la nota.
- RF-27: SI el usuario activa o desactiva un formato sin texto seleccionado y no escribe nada, ENTONCES EL SISTEMA no cambiará la nota ni su fecha de última edición.
- RF-28: CUANDO el usuario vuelva a abrir una nota con formato, EL SISTEMA mostrará el contenido con el mismo formato con el que se guardó.
- RF-29: EL SISTEMA mostrará las notas guardadas antes de esta funcionalidad, incluidas las de ejemplo, con el mismo contenido que antes y sin formato.
- RF-30: CUANDO el usuario recupere con "Deshacer" una nota eliminada (spec 003, RF-17), EL SISTEMA la restaurará con el formato que tenía en el editor justo antes de eliminarla.

**Tarjetas de "Mis notas"**
- RF-31: EL SISTEMA mostrará el contenido de cada tarjeta con su negrita, subrayado y tachado.

**Búsqueda**
- RF-32: EL SISTEMA buscará en el contenido de las notas sin tener en cuenta el formato, con las mismas reglas de la spec 004.
- RF-33: CUANDO el texto buscado abarque caracteres con formatos distintos (por ejemplo, "reu" en negrita seguido de "nión" sin formato), EL SISTEMA mostrará la nota como resultado de "reunión".

**Accesibilidad**
- RF-34: CUANDO VoiceOver lea en el editor un fragmento del contenido con formato, EL SISTEMA anunciará cada formato que tenga ("negrita", "subrayado", "tachado").
- RF-35: CUANDO VoiceOver enfoque una tarjeta de "Mis notas", EL SISTEMA leerá su contenido sin anunciar el formato (spec 001, RF-40).
- RF-36: CUANDO VoiceOver enfoque una opción del menú de formato, EL SISTEMA leerá su nombre ("Negrita", "Subrayado", "Tachado").
- RF-37: CUANDO VoiceOver enfoque una opción del menú de formato que esté activa, EL SISTEMA anunciará que está seleccionada.

## Requisitos no funcionales
- **Datos:** activar esta funcionalidad no pierde ni altera el título, el contenido, el color, la categoría, las tareas ni el estado de fijada de ninguna nota existente.
- **Accesibilidad:** ningún formato depende solo del color para distinguirse.
- **Apariencia:** el menú de formato sigue el estilo actual de la app (colores, tipografía e iconos del tema) en modo claro y oscuro; no tiene un diseño propio en Figma.
- **Apariencia:** la negrita, el subrayado y el tachado se distinguen sobre el fondo de los ocho colores de nota en el editor y en las tarjetas (spec 005).
- **Accesibilidad:** el formato se conserva con todos los tamaños de texto dinámico.
- **Idioma:** los textos nuevos ("Negrita", "Subrayado", "Tachado") están en español y vienen del catálogo de textos de la app.
- **Plataformas:** iPhone y iPad con iOS 27.0 o posterior.

## Casos límite
- Selección que mezcla texto con y sin un formato: elegir ese formato lo aplica a todo el fragmento (RF-9).
- Selección que incluye saltos de línea: el formato se aplica a todas las líneas seleccionadas (RF-9).
- Los tres formatos aplicados al mismo fragmento: se muestran combinados (RF-11).
- Abrir una nota existente sin tocar ningún campo: "Aa" está deshabilitado hasta poner el cursor en el contenido (RF-1, RF-3).
- Pasar el cursor del contenido al título con el menú cerrado: "Aa" se deshabilita (RF-2).
- Contenido vacío con el cursor en él: se puede activar un formato para empezar a escribir con él (RF-13).
- Activar Negrita, no escribir nada y salir del editor: la nota no cambia y su fecha tampoco (RF-27).
- Nota nueva en la que solo se activó un formato, sin escribir: se descarta como cualquier nota vacía (spec 002).
- Seleccionar "Un café" en negrita y escribir "hola": "hola" queda en negrita (RF-38).
- Activar Negrita sin escribir y tocar otra parte del contenido: la Negrita deja de estar activa si el carácter anterior al cursor no la tiene (RF-16).
- Borrar todo el texto con formato del contenido: se aplican las reglas actuales de contenido y nota vacíos (spec 002).
- Pegar un texto con formato de otra app: llega sin formato (RF-23).
- Pegar con Negrita activa un texto con formato de otra app: llega solo en negrita (RF-23, RF-24).
- Copiar y pegar dentro de la misma nota un fragmento con formato: llega sin su formato original, con los formatos activos (RF-23, RF-24).
- Seleccionar texto: el menú sobre la selección no ofrece Negrita, Cursiva ni Subrayado (RF-21).
- Pulsar ⌘B en un iPad con teclado físico: el formato no cambia (RF-22).
- Nota con lista de tareas: las tareas se siguen mostrando sin formato (RF-20).
- Eliminar una nota con formato y tocar "Deshacer": vuelve con su formato (RF-30).
- Nota con formato y color de fondo (spec 005): el formato se distingue sobre cualquiera de los ocho colores.
- Nota de ejemplo o creada antes de esta funcionalidad: se abre igual que antes, sin formato (RF-29).
- Fallo al guardar un cambio de formato: se comporta igual que un fallo al guardar texto (spec 002).

## Fuera de alcance
- Cursiva, títulos o tamaños de letra, colores de texto, resaltado, enlaces y listas con viñetas o numeradas.
- Formato en el título de la nota y en el texto de las tareas.
- Aplicar formato desde el menú de la selección o con atajos de teclado.
- Conservar el formato al pegar texto de otras apps o de la propia nota.
- Copiar texto con formato desde la nota hacia otras apps.
- Deshacer y rehacer desde la barra del editor (el botón "Deshacer" sigue sin función).
- Cambiar cómo funcionan con el formato los gestos de deshacer del sistema (agitar, tres dedos, ⌘Z): se quedan como están hoy.
- Compartir o exportar notas con formato (el botón de compartir sigue sin función).
- Que VoiceOver anuncie el formato en las tarjetas de "Mis notas".
- Mostrar el formato en otros lugares que no sean el editor y las tarjetas de "Mis notas" (por ejemplo, la vista previa de las hojas de color de la spec 005, que solo muestra el título).
- Añadir formato a las notas de ejemplo.

## Criterios de finalización
- Todos los requisitos RF-1 a RF-38 tienen pruebas que los verifican y pasan.
- Los casos límite de esta spec tienen pruebas.
- Hay pruebas de UI del flujo principal: aplicar y quitar cada formato a una selección, activar un formato y escribir con él, y reabrir la nota con el mismo formato.
- Las pruebas unitarias y de UI del proyecto pasan, y `architecture-reviewer` no encuentra violaciones.
- Demo manual en el simulador `iPhone Duo`, en modo claro y oscuro:
  - aplicar y quitar cada formato a una selección;
  - activar un formato y escribir con él;
  - cerrar y reabrir la nota y ver el mismo formato;
  - ver el formato en la tarjeta de "Mis notas";
  - pegar un texto con formato y ver que llega sin él;
  - comprobar que el menú de la selección no ofrece formato;
  - recorrer con VoiceOver un contenido con formato en el editor.
- Una nota creada antes de esta funcionalidad se abre y se muestra igual que antes.

## Dudas abiertas
- Ninguna. La duda sobre los gestos de deshacer del sistema se resolvió el 2026-12-01: quedan fuera de alcance.
