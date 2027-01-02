# Spec 005 — Color de las notas y color predeterminado

> **Cambiada por la [spec 017](../017-ayuda-y-comentarios/spec.md) (ayuda y comentarios):** la fila "Ayuda y comentarios" está habilitada y abre su pantalla (RF-10, RF-11 y "Fuera de alcance"). Ya no queda ninguna fila atenuada.

> **Cambiada por la [spec 016](../016-guardado-automatico/spec.md) (guardado automático activable):** la fila "Guardado automático" está habilitada y activa o desactiva el ajuste (sustituye RF-14, y RF-10, RF-11 y "Fuera de alcance" en lo relativo a esta fila).

> **Cambiada por la [spec 015](../015-exportar-notas/spec.md) (exportar notas):** la fila "Exportar notas" está habilitada y abre su pantalla (RF-10, RF-11 y "Fuera de alcance").

> **Cambiada por la [spec 014](../014-papelera/spec.md) (papelera):** la fila "Papelera" está habilitada (RF-10), muestra el número de notas o "Vacía" como descripción (RF-6) y RF-15 deja de aplicarse.

**Estado:** aprobada (2026-11-30)

## Contexto y objetivo
Hoy todas las notas nuevas se crean en aguamarina (decisión de la spec 002) y el usuario no puede cambiar el color de ninguna nota: el botón de color del editor se ve pero no hace nada (spec 002, RF-45/RF-46), y el botón de ajustes de "Mis notas" tampoco (spec 001, RF-29). Quien prefiere otro color, o una cuadrícula sobria, no tiene forma de conseguirlo. Esta iteración añade tres cosas: la pantalla de Ajustes del Figma, donde solo funciona la fila "Color predeterminado"; un selector para elegir en Ajustes el color con el que se crean las notas nuevas, y el mismo selector en el editor para cambiar el color de una nota concreta. La paleta pasa a las ocho opciones del diseño, con nombre visible. Toma como base la spec "Color predeterminado de las notas nuevas" de la versión Android (2026-11-03), adaptada a iOS. Aquí Ajustes y el cambio de color en el editor no existían, así que se incluyen en esta spec.

Diseño (Figma `JyeMmyDAEO1Y52QnwKwgGH`): Ajustes, marcos 40:1211 (claro) y 4:1794 (oscuro); selector de color, marcos 40:1115 (claro) y 4:1710 (oscuro).

## Usuarios / actores
- Usuario que suele usar un mismo color y quiere que sus notas nuevas salgan con él.
- Usuario que prefiere una cuadrícula sobria y quiere que sus notas nuevas salgan sin color.
- Usuario que quiere distinguir una nota concreta con un color propio.

## Historias de usuario
- H1: Como usuario quiero elegir el color de mis notas nuevas para no cambiarlo en cada una.
- H2: Como usuario quiero ver cómo quedará una nota antes de aplicar el color para no tener que probar varios.
- H3: Como usuario quiero poder cerrar el selector sin cambiar nada para no aplicar un color por accidente.
- H4: Como usuario quiero cambiar el color de una nota concreta desde el editor para distinguirla de las demás.
- H5: Como usuario quiero que mi color predeterminado se conserve al cerrar la app para no elegirlo cada vez.
- H6: Como usuario de VoiceOver quiero oír el nombre de cada color y cuál está elegido.

## Requisitos funcionales (criterios de aceptación en EARS)

**Abrir y cerrar Ajustes**
- RF-1: CUANDO el usuario toque el botón de ajustes de "Mis notas", EL SISTEMA abrirá la pantalla "Ajustes".
- RF-2: CUANDO el usuario toque el botón de volver de "Ajustes", EL SISTEMA regresará a "Mis notas".
- RF-3: CUANDO el usuario regrese de "Ajustes" a "Mis notas", EL SISTEMA conservará el texto buscado y los resultados que hubiera (spec 004).

**Contenido de Ajustes**
- RF-4: EL SISTEMA mostrará en "Ajustes" la tarjeta "Tus ideas, solo tuyas" con el texto "Tus notas se guardan en este dispositivo.", como en el diseño.
- RF-5: EL SISTEMA mostrará en la sección "Apariencia" las filas "Tema" ("Un espacio cómodo para escribir"), "Color predeterminado" ("Para tus nuevas notas") y "Vista de notas" ("Organiza tu pantalla de inicio"), en ese orden.
- RF-6: EL SISTEMA mostrará en la sección "Tus notas" las filas "Guardado automático" ("Guarda mientras escribes"), "Exportar notas" ("Crea una copia de tus ideas") y "Papelera" ("Las notas se conservan 30 días"), en ese orden.
- RF-7: EL SISTEMA mostrará en la sección "Acerca de" la fila "Ayuda y comentarios" ("Nos encanta escucharte").
- RF-8: EL SISTEMA mostrará al pie de "Ajustes" el texto "Notas · Versión <versión>", con la versión real instalada de la app (por ejemplo, "Notas · Versión 1.0").
- RF-9: EL SISTEMA mostrará habilitada la fila "Color predeterminado".
- RF-10: EL SISTEMA mostrará atenuadas las filas "Tema", "Vista de notas", "Guardado automático", "Exportar notas", "Papelera" y "Ayuda y comentarios".
- RF-11: CUANDO el usuario toque una fila atenuada, EL SISTEMA no cambiará la pantalla ni ningún ajuste.
- RF-12: EL SISTEMA mostrará en la fila "Tema" el nombre del modo vigente del dispositivo: "Claro" en modo claro y "Oscuro" en modo oscuro.
- RF-13: EL SISTEMA mostrará en la fila "Vista de notas" el valor "Cuadrícula".
- RF-14: EL SISTEMA mostrará el interruptor de "Guardado automático" activado.
- RF-15: EL SISTEMA mostrará la fila "Papelera" sin ningún valor a la derecha, porque no hay papelera (las notas eliminadas son definitivas, spec 003).
- RF-16: MIENTRAS "Ajustes" esté abierta, EL SISTEMA mostrará en la fila "Color predeterminado" el nombre del color predeterminado vigente.

**Paleta**
- RF-17: EL SISTEMA ofrecerá ocho opciones de color, en este orden: Sin color, Cielo, Rosa, Vainilla, Lavanda, Menta, Melocotón y Arena.
- RF-18: EL SISTEMA mostrará cada opción con el tono y el nombre del diseño.
- RF-19: EL SISTEMA mostrará con el color Cielo las notas guardadas antes de esta spec en aguamarina.
- RF-20: EL SISTEMA mostrará las notas guardadas antes de esta spec con el mismo tono que tenían, con estos nombres: rosa → Rosa, amarillo → Vainilla, lavanda → Lavanda, menta → Menta y melocotón → Melocotón.
- RF-21: DONDE una nota tenga "Sin color", EL SISTEMA mostrará su tarjeta con el mismo fondo gris neutro que la opción "Sin color" del selector en cada modo (gris claro en modo claro, gris oscuro en modo oscuro; marcos 40:1115 y 4:1710).

**Selector de color predeterminado (Ajustes)**
- RF-22: CUANDO el usuario toque la fila "Color predeterminado", EL SISTEMA mostrará una hoja inferior titulada "Color predeterminado" con la descripción "Para tus nuevas notas".
- RF-23: CUANDO se abra la hoja de RF-22, EL SISTEMA marcará como elegida la opción del color predeterminado vigente.
- RF-24: MIENTRAS la hoja de RF-22 esté abierta, EL SISTEMA mostrará "Nota nueva" como título de la vista previa.

**Selector de color de la nota (editor)**
- RF-25: EL SISTEMA mostrará en el botón de color del editor un círculo con el color actual de la nota, como en el diseño (marco 40:1037).
- RF-26: DONDE la nota tenga "Sin color", EL SISTEMA mostrará en el botón de color del editor el círculo de "Sin color" del selector.
- RF-27: DONDE la nota tenga un color distinto de "Sin color", EL SISTEMA mostrará el fondo del editor con ese color, el mismo en modo claro y oscuro (cambio aprobado el 2026-11-30; detalle en RF-66 a RF-69).
- RF-28: CUANDO el usuario toque el botón de color del editor, EL SISTEMA mostrará una hoja inferior titulada "Color de la nota" con la descripción "Dale a cada idea su propio color.".
- RF-29: CUANDO se abra la hoja de RF-28, EL SISTEMA marcará como elegida la opción del color actual de la nota.
- RF-30: MIENTRAS la hoja de RF-28 esté abierta, EL SISTEMA mostrará como título de la vista previa el título actual de la nota.
- RF-31: SI la nota tiene el título vacío mientras la hoja de RF-28 está abierta, ENTONCES EL SISTEMA mostrará "Sin título" como título de la vista previa.

**Comportamiento común de las dos hojas**
- RF-32: EL SISTEMA mostrará en la hoja las ocho opciones de RF-17 en dos filas de cuatro, como en el diseño.
- RF-33: CUANDO el usuario toque una opción, EL SISTEMA la marcará como elegida con una marca de verificación y su nombre resaltado.
- RF-34: CUANDO el usuario toque una opción, EL SISTEMA quitará la marca de la opción elegida antes.
- RF-35: MIENTRAS la hoja esté abierta, EL SISTEMA mostrará una vista previa de la tarjeta con el color elegido.
- RF-36: MIENTRAS la hoja esté abierta, EL SISTEMA mostrará bajo el título de la vista previa el texto "Así se verá en tus notas · <nombre del color elegido>".
- RF-37: MIENTRAS la hoja esté abierta, EL SISTEMA no aplicará el color elegido hasta que el usuario pulse "Aplicar color".
- RF-38: CUANDO el usuario pulse "Aplicar color", EL SISTEMA cerrará la hoja.
- RF-39: CUANDO el usuario cierre la hoja sin pulsar "Aplicar color" (con la X, deslizándola hacia abajo o tocando fuera de ella), EL SISTEMA no cambiará ningún color.
- RF-40: CUANDO el usuario vuelva a abrir la hoja tras cerrarla sin aplicar, EL SISTEMA marcará como elegido el color vigente, no el que había tocado.

**Aplicar el color predeterminado**
- RF-41: CUANDO el usuario pulse "Aplicar color" en la hoja de RF-22, EL SISTEMA establecerá el color elegido como predeterminado.
- RF-42: CUANDO cambie el color predeterminado, EL SISTEMA mantendrá sin cambios el color de las notas ya guardadas.

**Aplicar el color de una nota**
- RF-43: CUANDO el usuario pulse "Aplicar color" en la hoja de RF-28, EL SISTEMA cambiará el color de esa nota al elegido.
- RF-44: CUANDO el sistema cambie el color de una nota desde el editor, EL SISTEMA mostrará el color nuevo en el botón de color del editor.
- RF-45: CUANDO el sistema cambie el color de una nota desde el editor, EL SISTEMA lo guardará sin que el usuario tenga que hacer nada más, como el resto de cambios del editor (spec 002).
- RF-46: CUANDO el sistema cambie el color de una nota, EL SISTEMA actualizará su fecha de última edición.
- RF-47: CUANDO el usuario regrese a "Mis notas" tras cambiar el color de una nota, EL SISTEMA mostrará su tarjeta con el color nuevo en la posición que le corresponde por su fecha de última edición (RF-10 y RF-11 de la spec 001).
- RF-48: CUANDO el usuario aplique un color a una nota desde el editor, EL SISTEMA mantendrá sin cambios el color predeterminado.
- RF-49: SI el usuario pulsa "Aplicar color" con el mismo color que ya tenía la nota, ENTONCES EL SISTEMA cerrará la hoja sin cambiar la nota ni su fecha de última edición.

**Fondo del editor** (añadido el 2026-11-30, sustituye a la versión anterior de RF-27)
- RF-66: DONDE la nota tenga "Sin color", EL SISTEMA mostrará el fondo normal del editor del modo claro u oscuro.
- RF-67: MIENTRAS el fondo del editor tenga el color de la nota, EL SISTEMA mostrará los textos del editor con los mismos colores de texto que la tarjeta de esa nota en "Mis notas", en modo claro y oscuro.
- RF-68: CUANDO el usuario pulse "Aplicar color" en la hoja de RF-28, EL SISTEMA cerrará la hoja y mostrará en ese momento el fondo del editor con el color aplicado.
- RF-69: MIENTRAS la hoja de RF-28 esté abierta, EL SISTEMA mantendrá el fondo del editor con el color vigente de la nota, aunque el usuario toque otras opciones.

**Notas nuevas**
- RF-50: CUANDO el usuario toque "Nueva nota", EL SISTEMA abrirá el editor con el color predeterminado vigente.
- RF-51: CUANDO el usuario aplique otro color a una nota nueva, EL SISTEMA conservará ese color en esa nota.
- RF-52: SI el usuario regresa a "Mis notas" desde una nota nueva con el título y el contenido vacíos, ENTONCES EL SISTEMA no guardará la nota aunque se le haya aplicado un color (como RF-32 de la spec 002).

**Conservar el color predeterminado**
- RF-53: CUANDO el usuario aplique un color predeterminado, EL SISTEMA lo guardará en el dispositivo.
- RF-54: CUANDO la app se abra con un color predeterminado guardado, EL SISTEMA usará ese color como predeterminado.
- RF-55: SI no hay ningún color predeterminado guardado, ENTONCES EL SISTEMA usará Cielo como predeterminado.
- RF-56: SI el color predeterminado guardado no se puede leer, ENTONCES EL SISTEMA usará Cielo como predeterminado.

**Fallos al guardar**
- RF-57: SI el color predeterminado elegido no se puede guardar, ENTONCES EL SISTEMA lo mantendrá vigente hasta que se cierre la app.
- RF-58: SI el color predeterminado elegido no se puede guardar, ENTONCES EL SISTEMA mostrará en "Ajustes" el aviso "No se pudo guardar el color predeterminado".
- RF-59: SI el color de una nota no se puede guardar, ENTONCES EL SISTEMA aplicará el comportamiento de fallo de guardado del editor (RF-38 a RF-44 de la spec 002), conservando en el editor el color elegido.

**Accesibilidad**
- RF-60: CUANDO VoiceOver enfoque una opción de color, EL SISTEMA leerá el nombre del color.
- RF-61: CUANDO VoiceOver enfoque una opción de color, EL SISTEMA indicará si está elegida o no.
- RF-62: CUANDO VoiceOver enfoque el botón de cerrar la hoja, EL SISTEMA leerá "Cerrar".
- RF-63: CUANDO VoiceOver enfoque la fila "Color predeterminado", EL SISTEMA leerá su título, su descripción y el color vigente.
- RF-64: CUANDO VoiceOver enfoque una fila atenuada, EL SISTEMA indicará que no está disponible.
- RF-65: CUANDO el usuario cambie el tamaño de texto del sistema, EL SISTEMA ajustará el tamaño de los textos de "Ajustes" y de la hoja de color.

## Requisitos no funcionales
- Plataformas: iPhone y iPad con iOS 27 o posterior.
- Apariencia: "Ajustes" sigue los marcos 40:1211 (claro) y 4:1794 (oscuro). Las dos hojas siguen los marcos 40:1115 (claro) y 4:1710 (oscuro); la hoja de Ajustes cambia solo los textos de RF-22 y RF-24. Todo sigue el modo claro u oscuro del dispositivo. Los colores de las tarjetas son los mismos en ambos modos (spec 001), salvo "Sin color" (RF-21).
- Accesibilidad: la zona táctil de cada fila de "Ajustes" y de cada opción de color mide al menos 44 × 44 pt.
- Datos y privacidad: el color predeterminado se guarda solo en el dispositivo y no se envía a ningún servicio.
- Idioma: todos los textos visibles nuevos en español.

## Casos límite
- Primera apertura tras actualizar la app: el predeterminado es Cielo y las notas aguamarina se ven igual que antes, ahora llamadas Cielo (RF-19, RF-55).
- Las notas de ejemplo de la primera apertura conservan los colores del Figma (spec 001, RF-25).
- "Sin color" como predeterminado: la fila muestra "Sin color" y las notas nuevas se crean sin color, en ambos modos (RF-21, RF-50).
- Aplicar el color que ya era predeterminado: la hoja se cierra y no cambia nada en pantalla.
- Aplicar a una nota el color que ya tenía: la hoja se cierra y la nota no sube en "Mis notas" (RF-49).
- Nota nueva en la que solo se cambia el color, sin título ni contenido: no se guarda al volver (RF-52), y el predeterminado no cambia.
- Nota existente con el título vacío y contenido: la vista previa muestra "Sin título" (RF-31).
- Cambiar el predeterminado con una búsqueda activa: al volver a "Mis notas", la búsqueda sigue activa y las tarjetas no cambian (RF-3, RF-42).
- Cambiar el color de un resultado de búsqueda: al volver sigue en los resultados, porque el color no cuenta para la búsqueda (spec 004, RF-7).
- Eliminar una nota a la que se cambió el color y tocar "Deshacer": vuelve con el color nuevo (spec 003, RF-18).
- Girar el iPad o pasar a segundo plano con una hoja abierta: la hoja sigue abierta con la misma opción elegida.
- Fallo al guardar el predeterminado y cierre de la app: al reabrirla vuelve el último color guardado, o Cielo si no hay ninguno (RF-54, RF-55, RF-57).
- Fallo al guardar el color de una nota: mensaje del editor sin perder el color elegido (RF-59).

## Fuera de alcance
- Colores personalizados o distintos de las ocho opciones del diseño.
- Aplicar el predeterminado a las notas ya guardadas, o cambiar el color de varias notas a la vez.
- Recordar como predeterminado el último color usado en una nota.
- Predeterminados distintos por categoría.
- Hacer funcionar las filas "Tema", "Vista de notas", "Guardado automático", "Exportar notas", "Papelera" y "Ayuda y comentarios".
- Filtrar, buscar u ordenar notas por color.
- Cambiar el color de una nota desde "Mis notas" (sin abrir el editor).
- Los demás controles del editor que siguen sin función (compartir, formato, lista de tareas, imagen, deshacer).
- Sincronizar el color predeterminado entre dispositivos o con la nube.

## Criterios de finalización
- Todos los RF con prueba en verde (unitarias y de UI).
- Los casos límite tienen prueba, salvo girar el iPad (no hay simulador de iPad disponible).
- La app compila sin errores.
- El agente `architecture-reviewer` responde "Sin violaciones de arquitectura".
- Demo manual en el simulador de iPhone, en modo claro y oscuro:
  - Abrir "Ajustes", comprobar las filas atenuadas y volver a "Mis notas".
  - Elegir un color predeterminado, aplicarlo y comprobar la fila y una nota nueva.
  - Cerrar la hoja sin aplicar con cada una de las tres vías.
  - Usar "Sin color" como predeterminado.
  - Cambiar el color de una nota existente desde el editor y comprobar su tarjeta y su posición en "Mis notas".
  - Cerrar la app por completo, volver a abrirla y comprobar que el predeterminado se conserva.
  - Comprobar que las notas guardadas conservan su color.
  - Comparar "Ajustes" y las dos hojas con las capturas del Figma.
- Demo manual en iPad, si para entonces hay un simulador de iPad disponible.

## Dudas abiertas
Ninguna. Resueltas con el usuario el 2026-11-30: el pie muestra la versión real de la app (RF-8) y la fila "Papelera" no muestra ningún valor (RF-15).

Resueltas contra el Figma el 2026-11-30: "Tema" refleja el modo del dispositivo ("Claro"/"Oscuro" en cada marco); la correspondencia de colores (RF-19, RF-20), comparando los tonos de las tarjetas de "Inicio · Mis notas · Claro" con las opciones del selector; el aspecto de "Sin color", tomado del círculo del selector, porque no hay ninguna tarjeta sin color en el diseño (RF-21); y el botón de color del editor, que muestra el color de la nota (RF-25, RF-26). El 2026-11-30, ya implementada la spec, el usuario pidió que el fondo del editor sí tome el color de la nota (RF-27, RF-66 a RF-69): el mismo pastel en claro y oscuro, fondo normal con "Sin color" y cambio al pulsar "Aplicar color".
