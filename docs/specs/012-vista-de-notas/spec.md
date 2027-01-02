# Spec 012 — Vista de notas: cuadrícula o lista

> **Cambiada por la [spec 017](../017-ayuda-y-comentarios/spec.md) (ayuda y comentarios):** la fila "Ayuda y comentarios" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 016](../016-guardado-automatico/spec.md) (guardado automático activable):** la fila "Guardado automático" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 015](../015-exportar-notas/spec.md) (exportar notas):** la fila "Exportar notas" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 014](../014-papelera/spec.md) (papelera):** la fila "Papelera" ya funciona ("Fuera de alcance").

**Estado:** aprobada (2026-12-16)

## Contexto y objetivo
"Mis notas" solo se puede ver en cuadrícula. Cada tarjeta muestra la nota completa en una columna estrecha (spec 001, RF-14), así que las notas largas ocupan mucho alto y cuesta recorrerlas, y en ningún sitio se ve a qué categoría pertenece cada nota. En "Ajustes", la fila "Vista de notas" está atenuada y siempre indica "Cuadrícula" (spec 005, RF-10). Esta iteración permite elegir entre "Cuadrícula" y "Lista", desde "Mis notas" o desde "Ajustes", y conserva la elección. La cuadrícula sirve para leer las notas enteras; la lista, para recorrerlas con un resumen corto y su categoría. Toma como base la spec "Vista de notas: cuadrícula o lista" de la versión Android (2026-11-04), adaptada a iOS: aquí la cuadrícula no recorta el contenido y una nota puede tener varias imágenes.

Diseño: Figma `JyeMmyDAEO1Y52QnwKwgGH`. "Mis notas" en lista: 55:880 (claro) y 62:311 (oscuro). "Ajustes": 40:1211 (claro) y 4:1794 (oscuro).

Relación con otras specs: lo que las specs anteriores definen para "la cuadrícula" o "la tarjeta" de "Mis notas" vale para ambas vistas, salvo lo que indica esta spec.

## Usuarios / actores
- Usuario con muchas notas o con notas largas, que quiere recorrerlas sin desplazarse tanto.
- Usuario que organiza por categorías y quiere ver la de cada nota sin abrirla.
- Usuario que prefiere leer las notas enteras en la cuadrícula, como hasta ahora.
- Usuario de VoiceOver o de texto grande.

## Historias de usuario
- H1: Como usuario quiero cambiar la vista desde "Mis notas" para probar cuál me sirve sin salir de la pantalla.
- H2: Como usuario quiero cambiar la vista también desde "Ajustes" para encontrarla junto al resto de opciones de apariencia.
- H3: Como usuario quiero ver en la lista un resumen corto de cada nota para recorrerlas todas con menos desplazamiento.
- H4: Como usuario quiero ver en la lista la categoría de cada nota para distinguirlas sin abrirlas.
- H5: Como usuario quiero que la app recuerde mi vista para no elegirla cada vez que la abro.
- H6: Como usuario de VoiceOver quiero saber qué vista está elegida y oír el contenido completo de cada nota.

## Requisitos funcionales (criterios de aceptación en EARS)

**Selector en "Mis notas"**
- RF-1: EL SISTEMA mostrará en "Mis notas" un selector con las opciones "Cuadrícula" y "Lista", en ese orden, entre los filtros de categoría y la etiqueta "Última edición".
- RF-2: EL SISTEMA marcará en el selector la opción de la vista vigente.
- RF-3: CUANDO el usuario toque en el selector la opción no marcada, EL SISTEMA mostrará las notas en esa vista.
- RF-4: CUANDO el usuario toque en el selector la opción marcada, EL SISTEMA mantendrá la vista vigente.
- RF-5: EL SISTEMA mantendrá habilitado el selector en todo momento, también durante una búsqueda, sin ninguna nota, durante la carga y con el mensaje de error de carga.

**Fila y hoja en "Ajustes"**
- RF-6: EL SISTEMA mostrará habilitada la fila "Vista de notas" (reemplaza la parte de esa fila de la spec 005, RF-10).
- RF-7: EL SISTEMA mostrará en la fila "Vista de notas" el nombre de la vista vigente.
- RF-8: CUANDO el usuario toque la fila "Vista de notas", EL SISTEMA abrirá una hoja inferior titulada "Vista de notas".
- RF-9: EL SISTEMA mostrará en la hoja las opciones "Cuadrícula" y "Lista", en ese orden.
- RF-10: MIENTRAS la hoja esté abierta, EL SISTEMA mostrará marcada como elegida la opción de la vista vigente.
- RF-11: CUANDO el usuario toque en la hoja una opción distinta de la elegida, EL SISTEMA establecerá esa vista como vigente.
- RF-12: CUANDO el usuario toque cualquier opción de la hoja, EL SISTEMA cerrará la hoja.
- RF-13: CUANDO el usuario cierre la hoja sin tocar ninguna opción (deslizándola hacia abajo o tocando fuera de ella), EL SISTEMA mantendrá la vista vigente.
- RF-14: CUANDO el usuario vuelva a "Mis notas" tras cambiar la vista en "Ajustes", EL SISTEMA mostrará las notas en la vista nueva.

**Vista de cuadrícula**
- RF-15: MIENTRAS la vista vigente sea "Cuadrícula", EL SISTEMA mostrará las tarjetas y las columnas igual que antes de esta iteración.

**Vista de lista**
- RF-16: MIENTRAS la vista vigente sea "Lista", EL SISTEMA mostrará una tarjeta por fila, a todo el ancho del contenido, en iPhone y en iPad.
- RF-17: EL SISTEMA mostrará en cada tarjeta de lista el título completo de la nota.
- RF-18: EL SISTEMA mostrará en cada tarjeta de lista, como máximo, las cuatro primeras líneas visibles del texto y las tareas de la nota.
- RF-19: SI el texto y las tareas de una nota no caben en cuatro líneas, ENTONCES EL SISTEMA terminará la cuarta línea con puntos suspensivos.
- RF-20: EL SISTEMA mostrará las tareas consecutivas de una tarjeta de lista una a continuación de otra en la misma línea.
- RF-21: SI una tarea no cabe en lo que queda de la línea, ENTONCES EL SISTEMA la mostrará desde el principio de la línea siguiente.
- RF-22: EL SISTEMA conservará en la tarjeta de lista los saltos de línea del contenido que no separan dos tareas.
- RF-23: DONDE la nota tenga categoría, EL SISTEMA mostrará en la parte inferior de su tarjeta de lista una etiqueta con el nombre de la categoría.
- RF-24: DONDE la nota no tenga categoría, EL SISTEMA mostrará su tarjeta de lista sin etiqueta.
- RF-25: EL SISTEMA mostrará la fecha de última edición en la misma línea que la etiqueta, alineada a la derecha.
- RF-26: SI la etiqueta y la fecha no caben en la misma línea por el tamaño de texto del sistema, ENTONCES EL SISTEMA mostrará la fecha debajo de la etiqueta.
- RF-27: DONDE la nota tenga al menos una imagen, EL SISTEMA mostrará la primera en la parte superior de su tarjeta de lista, a todo el ancho de la tarjeta.
- RF-28: EL SISTEMA mostrará la imagen de la tarjeta de lista entera, con sus proporciones originales.
- RF-29: DONDE la nota tenga más de una imagen, EL SISTEMA mostrará en su tarjeta de lista solo la primera.
- RF-30: SI la primera imagen de la nota no se puede mostrar, ENTONCES EL SISTEMA mostrará en su lugar el recuadro "Imagen no disponible" (spec 010, RF-56).
- RF-31: EL SISTEMA mostrará en la tarjeta de lista el color de la nota, el icono de fijada, el formato del texto, las casillas y el tachado de las tareas completadas con el mismo aspecto que en la cuadrícula.
- RF-32: CUANDO el usuario toque una tarjeta de lista, EL SISTEMA abrirá la nota.

**Filtros, búsqueda y orden**
- RF-33: EL SISTEMA mostrará las notas en el mismo orden en ambas vistas.
- RF-34: CUANDO el usuario cambie de vista, EL SISTEMA conservará el filtro de categoría seleccionado.
- RF-35: CUANDO el usuario cambie de vista, EL SISTEMA conservará el texto buscado.
- RF-36: MIENTRAS haya texto en el buscador, EL SISTEMA mostrará los resultados en la vista vigente.
- RF-37: MIENTRAS haya texto en el buscador, EL SISTEMA mostrará en cada tarjeta de lista las mismas cuatro primeras líneas que sin búsqueda, aunque la coincidencia esté en la parte recortada.
- RF-38: CUANDO el usuario cambie de vista, EL SISTEMA no modificará las notas ni su fecha de última edición.

**Conservar la elección**
- RF-39: CUANDO el usuario cambie la vista, EL SISTEMA la guardará en el dispositivo.
- RF-40: CUANDO la app se abra con una vista guardada, EL SISTEMA mostrará las notas en esa vista, sin mostrarlas antes en la otra.
- RF-41: SI no hay ninguna vista guardada, ENTONCES EL SISTEMA usará la vista "Cuadrícula".
- RF-42: SI la vista guardada no se puede leer, ENTONCES EL SISTEMA usará la vista "Cuadrícula".

**Fallos al guardar**
- RF-43: SI la vista elegida no se puede guardar, ENTONCES EL SISTEMA la mantendrá vigente hasta que se cierre la app.
- RF-44: SI la vista elegida no se puede guardar, ENTONCES EL SISTEMA mostrará el aviso "No se pudo guardar la vista" en la pantalla donde se eligió, igual que el del tema (spec 011, RF-30).

**Accesibilidad**
- RF-45: CUANDO VoiceOver enfoque una opción del selector o de la hoja, EL SISTEMA leerá el nombre de la vista.
- RF-46: CUANDO VoiceOver enfoque una opción del selector o de la hoja, EL SISTEMA indicará si está elegida o no.
- RF-47: CUANDO VoiceOver enfoque la fila "Vista de notas", EL SISTEMA leerá su título, su descripción y la vista vigente.
- RF-48: CUANDO VoiceOver enfoque una tarjeta de lista, EL SISTEMA leerá lo mismo que en la cuadrícula, incluido el contenido que no se ve por estar recortado.
- RF-49: CUANDO VoiceOver enfoque la tarjeta de lista de una nota con categoría, EL SISTEMA leerá además el nombre de la categoría.
- RF-50: CUANDO el usuario cambie el tamaño de texto del sistema, EL SISTEMA ajustará el tamaño de los textos del selector, de la hoja y de la tarjeta de lista.

## Requisitos no funcionales
- Plataformas: iPhone y iPad con iOS 27 o posterior.
- Apariencia: el selector y la tarjeta de lista siguen los marcos 55:880 (claro) y 62:311 (oscuro). Los dos marcan "Cuadrícula" mientras muestran la lista; se considera un error del diseño y manda RF-2. El selector se ve igual en ambas vistas, aunque no hay marco de la cuadrícula con selector. La hoja no tiene marco propio: sigue la hoja "Tema" (spec 011). La fila sigue los marcos 40:1211 y 4:1794.
- Tema: todo lo nuevo sigue el tema elegido en la app (spec 011).
- Accesibilidad: la zona táctil de cada opción del selector, de la fila y de cada opción de la hoja mide al menos 44 × 44 pt.
- Contraste: el texto de la etiqueta de categoría tiene un contraste mínimo de 4,5:1 sobre cada uno de los ocho fondos de nota, en ambos temas.
- Datos y privacidad: la vista se guarda solo en el dispositivo y no se envía a ningún servicio.
- Idioma: todos los textos visibles nuevos en español.

## Casos límite
- Primera apertura tras actualizar la app: las notas se ven en "Cuadrícula", como antes (RF-41).
- Ninguna nota: el cambio de vista se acepta y se aplica a las notas que se creen después (RF-5).
- Búsqueda sin resultados, categoría sin notas, carga o error: se ve el mismo mensaje en ambas vistas.
- Nota sin categoría, como las de ejemplo: la fecha queda a la derecha, sin etiqueta (RF-24, RF-25).
- Nota sin contenido: la tarjeta de lista muestra el título, la etiqueta si la hay y la fecha.
- Nota sin título: la tarjeta de lista muestra "Sin título", como en la cuadrícula.
- Nota solo con imágenes: la tarjeta de lista muestra la primera imagen, el título, la etiqueta si la hay y la fecha.
- Imagen situada en medio o al final del contenido: en la lista se ve arriba (RF-27).
- Contenido de exactamente cuatro líneas: se ve entero, sin puntos suspensivos (RF-19).
- Líneas en blanco dentro del contenido: se conservan y cuentan para el límite de cuatro (RF-18, RF-22).
- Tarea más larga que una línea: ocupa las líneas que necesite dentro del límite de cuatro (RF-18, RF-21).
- Texto seguido de tareas, o tareas seguidas de texto: cada cambio empieza en una línea nueva (RF-22).
- Coincidencia de búsqueda en la parte recortada: la nota aparece en los resultados y su tarjeta no cambia (RF-37).
- Elegir en la hoja la vista vigente: la hoja se cierra y nada más cambia (RF-12).
- Cambiar de vista varias veces seguidas: queda vigente, y guardada, la última elegida.
- Pasar la app a segundo plano o girar el dispositivo con la hoja abierta: la hoja sigue abierta y la vista no cambia.
- Plegar o desplegar el iPhone Duo: la vista vigente no cambia.
- Fallo al guardar y cierre de la app: al reabrirla vuelve la última vista guardada, o "Cuadrícula" si no hay ninguna (RF-40, RF-41, RF-43).
- iPad con dos ventanas de la app: al cambiar la vista en una, la otra también la aplica, porque es un ajuste de la app y no de la ventana.

## Fuera de alcance
- Vistas distintas de "Cuadrícula" y "Lista", como una lista compacta solo con títulos.
- Elegir el número de columnas de la cuadrícula o el número de líneas de la lista.
- Cambiar la tarjeta de la cuadrícula: recortar su contenido, poner las tareas seguidas o añadirle la etiqueta de categoría.
- Limitar el ancho de las tarjetas de lista o repartirlas en columnas en pantallas anchas.
- Vistas distintas por categoría o por búsqueda.
- Resaltar o mostrar la coincidencia de una búsqueda dentro de la tarjeta.
- Conservar la misma nota visible en pantalla al cambiar de vista.
- Marcar o desmarcar tareas desde la tarjeta de lista.
- Indicar en la tarjeta de lista cuántas imágenes más tiene la nota.
- Acciones al deslizar una tarjeta de lista (eliminar, fijar).
- Hacer funcionar el botón de orden y la etiqueta "Última edición".
- Hacer funcionar las filas "Guardado automático", "Exportar notas", "Papelera" y "Ayuda y comentarios", que siguen atenuadas.
- Sincronizar la vista entre dispositivos o con la nube.

## Criterios de finalización
- Todos los RF con prueba en verde (unitarias y de UI).
- Los casos límite tienen prueba, salvo los que necesitan iPad (no hay simulador disponible) y plegar o desplegar el iPhone Duo, que se comprueba a mano.
- La app compila sin errores.
- El agente `architecture-reviewer` responde "Sin violaciones de arquitectura".
- Demo manual en el simulador de iPhone, en ambos temas:
  - Cambiar de vista desde "Mis notas" y desde "Ajustes", y comprobar que ambos lugares coinciden.
  - Ver en lista notas con texto largo, tareas, una y varias imágenes, formato, con y sin categoría, y fijadas.
  - Cambiar de vista con un filtro y con una búsqueda activos.
  - Cerrar la app por completo, volver a abrirla y comprobar que la vista se conserva.
  - Recorrer el selector, la hoja y la lista con VoiceOver y con el texto del sistema al tamaño más grande.
  - Comparar el selector y la tarjeta de lista con los marcos de Figma, salvo la opción marcada.
- Demo manual en iPad, si para entonces hay un simulador de iPad disponible.

## Dudas abiertas
Ninguna.

Resueltas con el usuario el 2026-12-16: la tarjeta de lista muestra hasta cuatro líneas, aunque la cuadrícula de iOS muestre la nota completa; solo se ve la primera imagen, arriba y a todo el ancho; la lista ocupa todo el ancho en todos los dispositivos; al buscar se ven siempre las cuatro primeras líneas; VoiceOver lee el contenido completo aunque esté recortado.

Propuestas en el borrador y aprobadas con la spec: la imagen se ve entera, con sus proporciones (RF-28, como la spec 010, RF-50); el selector está siempre habilitado, aunque sin notas los filtros y el buscador se deshabiliten (RF-5); el fallo al guardar se avisa también en "Mis notas" con una alerta (RF-44); el título se ve completo (RF-17, como la spec 001, RF-13).
