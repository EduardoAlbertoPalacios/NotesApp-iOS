# Spec 009 — Filtrar notas por categoría

## Contexto y objetivo
Desde la spec 002 cada nota puede tener la categoría "Trabajo" o "Personal", o ninguna. Pero los filtros "Todas", "Trabajo" y "Personal" de "Mis notas" solo se ven: no hacen nada (RF-29 a RF-31 de la spec 001, RF-39 de la spec 004). Cuando el usuario mezcla notas de trabajo y personales, ver solo un tipo obliga a recorrer toda la cuadrícula. Esta iteración hace funcionar esos tres filtros con las dos categorías fijas que ya existen. Así el usuario separa sus notas con un toque, combina el filtro con la búsqueda y crea notas que ya llevan la categoría que está viendo. Esta spec sustituye RF-30 y RF-31 de la spec 001 (solo en lo que se refiere a los filtros) y RF-39 de la spec 004.

## Usuarios / actores
- Persona que usa la app en iPhone o iPad y guarda notas de trabajo y personales.

## Historias de usuario
- H1: Como usuario quiero ver solo mis notas de Trabajo o solo las Personales para centrarme en un ámbito cada vez.
- H2: Como usuario quiero buscar dentro de la categoría que estoy viendo para encontrar antes lo que busco.
- H3: Como usuario quiero que una nota creada mientras veo "Trabajo" sea de Trabajo para no tener que elegir la categoría cada vez.
- H4: Como usuario quiero saber cuántas notas tiene la categoría que estoy viendo.

## Requisitos funcionales (criterios de aceptación en EARS)

**Selección del filtro**
- RF-1: EL SISTEMA mostrará los filtros "Todas", "Trabajo" y "Personal" en "Mis notas", como en el diseño.
- RF-2: EL SISTEMA mantendrá siempre un único filtro seleccionado.
- RF-3: CUANDO el usuario toque un filtro no seleccionado, EL SISTEMA lo marcará como seleccionado.
- RF-4: CUANDO el usuario toque un filtro no seleccionado, EL SISTEMA quitará la marca de seleccionado al filtro anterior.
- RF-5: CUANDO el usuario toque el filtro que ya está seleccionado, EL SISTEMA no cambiará el filtro ni las notas mostradas.
- RF-6: EL SISTEMA mostrará los filtros "Trabajo" y "Personal", cuando estén seleccionados, con el mismo aspecto que tiene hoy "Todas" seleccionado.
- RF-7: EL SISTEMA mostrará los filtros no seleccionados con el aspecto que tienen hoy "Trabajo" y "Personal".

**Notas mostradas**
- RF-8: MIENTRAS esté seleccionado "Todas", EL SISTEMA mostrará todas las notas, tengan categoría o no.
- RF-9: MIENTRAS esté seleccionado "Trabajo", EL SISTEMA mostrará solo las notas con la categoría "Trabajo".
- RF-10: MIENTRAS esté seleccionado "Personal", EL SISTEMA mostrará solo las notas con la categoría "Personal".
- RF-11: EL SISTEMA mostrará las notas sin categoría solo con el filtro "Todas".
- RF-12: EL SISTEMA ordenará las notas filtradas con el mismo criterio que "Mis notas" sin filtro: primero las fijadas y después el resto, cada grupo de la última editada a la más antigua (RF-10 y RF-11 de la spec 001).

**Contador**
- RF-13: MIENTRAS esté seleccionado "Trabajo" o "Personal" y el buscador esté vacío, EL SISTEMA mostrará bajo el título el número de notas de esa categoría seguido de "· un espacio para tus ideas" (ej. "2 notas · un espacio para tus ideas").
- RF-14: SI la categoría seleccionada tiene exactamente una nota, ENTONCES EL SISTEMA mostrará el contador de RF-13 en singular ("1 nota · un espacio para tus ideas").
- RF-15: SI la categoría seleccionada no tiene ninguna nota, ENTONCES EL SISTEMA mostrará el contador de RF-13 con "0 notas · un espacio para tus ideas".
- RF-16: MIENTRAS esté seleccionado "Todas" y el buscador esté vacío, EL SISTEMA mostrará el contador con el total de notas, como hasta ahora.

**Categoría sin notas**
- RF-17: SI la categoría seleccionada no tiene ninguna nota y sí hay notas de otras categorías o sin categoría, ENTONCES EL SISTEMA mostrará en lugar de la cuadrícula el mensaje "No tienes notas de Trabajo" o "No tienes notas de Personal", según el filtro seleccionado.
- RF-18: MIENTRAS se muestre el mensaje de RF-17, EL SISTEMA no mostrará el mensaje "Aún no tienes notas. Crea la primera." (RF-24 de la spec 003).
- RF-19: MIENTRAS no haya ninguna nota, EL SISTEMA mostrará el mensaje "Aún no tienes notas. Crea la primera." (RF-24 de la spec 003), sea cual sea el filtro seleccionado.

**Combinación con la búsqueda**
- RF-20: MIENTRAS haya texto en el buscador y esté seleccionado "Trabajo" o "Personal", EL SISTEMA mostrará solo las notas de esa categoría que coincidan con el texto buscado.
- RF-21: MIENTRAS haya texto en el buscador, EL SISTEMA contará en "N resultados" (RF-15 de la spec 004) solo las notas que cumplan a la vez el filtro y la búsqueda.
- RF-22: CUANDO el usuario cambie de filtro con texto en el buscador, EL SISTEMA conservará el texto buscado.
- RF-23: CUANDO el usuario cambie de filtro con texto en el buscador, EL SISTEMA recalculará los resultados con el filtro nuevo.
- RF-24: CUANDO el usuario vacíe el buscador, EL SISTEMA conservará el filtro seleccionado.
- RF-25: SI hay texto en el buscador y ninguna nota cumple a la vez el filtro y la búsqueda, ENTONCES EL SISTEMA mostrará el mensaje "No hay notas que coincidan con «texto»" (RF-18 de la spec 004) en lugar del mensaje de RF-17.

**Nueva nota**
- RF-26: CUANDO el usuario toque "Nueva nota" con el filtro "Trabajo" seleccionado, EL SISTEMA abrirá el editor con la categoría "Trabajo" seleccionada.
- RF-27: CUANDO el usuario toque "Nueva nota" con el filtro "Personal" seleccionado, EL SISTEMA abrirá el editor con la categoría "Personal" seleccionada.
- RF-28: CUANDO el usuario toque "Nueva nota" con el filtro "Todas" seleccionado, EL SISTEMA abrirá el editor sin ninguna categoría seleccionada (RF-2 de la spec 002).
- RF-29: EL SISTEMA permitirá cambiar en el editor la categoría asignada por RF-26 o RF-27, como cualquier otra categoría.
- RF-30: CUANDO el usuario deshaga todos los pasos de una nota nueva, EL SISTEMA conservará la categoría asignada por RF-26 o RF-27.
- RF-31: SI una nota nueva solo tiene la categoría asignada por RF-26 o RF-27, sin título ni contenido, ENTONCES EL SISTEMA la descartará al salir del editor sin aviso, como cualquier nota nueva vacía (RF-32 de la spec 002).

**Volver a "Mis notas"**
- RF-32: CUANDO el usuario vuelva a "Mis notas" desde el editor, EL SISTEMA conservará el filtro seleccionado.
- RF-33: CUANDO el usuario vuelva a "Mis notas" tras cambiar la categoría de una nota, EL SISTEMA mostrará esa nota solo si su categoría nueva cumple el filtro seleccionado.
- RF-34: CUANDO el usuario vuelva a "Mis notas" tras crear una nota, EL SISTEMA la mostrará solo si su categoría cumple el filtro seleccionado.
- RF-35: CUANDO el usuario recupere con "Deshacer" una nota eliminada (spec 003), EL SISTEMA la mostrará solo si su categoría cumple el filtro seleccionado.
- RF-36: SI el usuario elimina la última nota de la categoría seleccionada y quedan otras notas, ENTONCES EL SISTEMA mostrará el mensaje de RF-17.

**Apertura de la app**
- RF-37: CUANDO la app se abra, EL SISTEMA mostrará "Mis notas" con el filtro "Todas" seleccionado.
- RF-38: CUANDO el usuario vuelva a la app después de que el sistema la cerrara en segundo plano, EL SISTEMA mostrará el filtro "Todas" seleccionado, aunque restaure el texto buscado (RF-30 de la spec 004).

**Filtros deshabilitados**
- RF-39: MIENTRAS las notas se estén cargando, EL SISTEMA mostrará los filtros deshabilitados.
- RF-40: MIENTRAS se muestre el mensaje de error de carga (RF-35 de la spec 001), EL SISTEMA mostrará los filtros deshabilitados.
- RF-41: MIENTRAS no haya ninguna nota, EL SISTEMA mostrará los filtros deshabilitados.
- RF-42: CUANDO el usuario toque un filtro deshabilitado, EL SISTEMA no cambiará el filtro seleccionado ni las notas mostradas.
- RF-43: CUANDO pase a haber al menos una nota, EL SISTEMA habilitará los filtros.
- RF-52: SI el usuario elimina la última nota con "Trabajo" o "Personal" seleccionado, ENTONCES EL SISTEMA seleccionará el filtro "Todas".

**Posición de la cuadrícula**
- RF-44: CUANDO el usuario cambie de filtro, EL SISTEMA mostrará la cuadrícula desde su principio.

**Accesibilidad**
- RF-45: CUANDO VoiceOver enfoque un filtro, EL SISTEMA leerá su nombre.
- RF-46: CUANDO VoiceOver enfoque un filtro, EL SISTEMA indicará si está seleccionado.
- RF-47: CUANDO VoiceOver enfoque un filtro deshabilitado, EL SISTEMA indicará que no está disponible.
- RF-48: CUANDO el usuario cambie de filtro con el buscador vacío, EL SISTEMA anunciará a VoiceOver el número de notas visibles ("1 nota", "3 notas").
- RF-49: CUANDO el usuario cambie de filtro con texto en el buscador, EL SISTEMA anunciará a VoiceOver el número de resultados ("1 resultado", "3 resultados").
- RF-50: SI tras cambiar de filtro se muestra el mensaje de RF-17 o el de RF-25, ENTONCES EL SISTEMA anunciará a VoiceOver ese mensaje en lugar del número de notas o de resultados.
- RF-51: CUANDO el usuario cambie el tamaño de texto del sistema, EL SISTEMA ajustará el tamaño del texto de los filtros y del mensaje de RF-17.

## Requisitos no funcionales
- **Plataformas:** iPhone y iPad con iOS 27 o posterior.
- **Respuesta:** tras tocar un filtro, la cuadrícula muestra las notas filtradas en menos de 100 ms con 500 notas en el simulador `iPhone Duo`.
- **Accesibilidad:** la zona táctil de cada filtro mide al menos 44 × 44 pt.
- **Apariencia:** los filtros y el mensaje de RF-17 siguen el modo claro u oscuro del dispositivo, como el resto de "Mis notas".
- **Datos:** activar esta funcionalidad no altera el título, el contenido, el formato, las tareas, el color, la categoría ni el estado de fijada de ninguna nota existente. El filtro seleccionado no se guarda entre aperturas.
- **Idioma:** los textos nuevos están en español y localizados como el resto de la app.

## Casos límite
- CL-1: Notas de ejemplo: todas son sin categoría (decisión de la spec 002), así que en la primera apertura "Trabajo" y "Personal" muestran el mensaje de RF-17 y "0 notas".
- CL-2: Ninguna nota: se muestra "Aún no tienes notas. Crea la primera." con cualquier filtro, nunca el mensaje de RF-17 (RF-19), y los filtros están deshabilitados (RF-41).
- CL-3: Con "Trabajo" seleccionado, el usuario abre una nota y la cambia a "Personal": al volver ya no aparece y el contador baja en uno (RF-33, RF-13).
- CL-4: Con "Trabajo" seleccionado, el usuario crea una nota y en el editor la cambia a "Personal": al volver no aparece (RF-34).
- CL-5: Con "Personal" seleccionado, el usuario toca "Nueva nota" y sale sin escribir nada: la nota se descarta (RF-31) y la lista no cambia.
- CL-6: Con "Trabajo" seleccionado, el usuario elimina la única nota de Trabajo: aparece el mensaje de RF-17 con "0 notas". Si toca "Deshacer", la nota vuelve y el mensaje desaparece (RF-35, RF-36).
- CL-7: Con "Trabajo" seleccionado, el usuario elimina la última nota que existe: aparece "Aún no tienes notas. Crea la primera.", el filtro pasa a "Todas" y los filtros se deshabilitan (RF-19, RF-41, RF-52). Si toca "Deshacer", los filtros se habilitan de nuevo con "Todas" seleccionado (RF-43). Si en lugar de eso toca "Nueva nota", la nota se crea sin categoría (RF-28).
- CL-13: La app abre y la carga falla: los filtros están deshabilitados con "Todas" seleccionado. Al reintentar con éxito se habilitan (RF-40, RF-43).
- CL-14: El usuario está al final de una cuadrícula larga y cambia de filtro: la cuadrícula nueva empieza arriba (RF-44).
- CL-15: El usuario toca el filtro que ya está seleccionado: no cambia nada, la cuadrícula no se mueve y VoiceOver no anuncia nada (RF-5).
- CL-8: Búsqueda activa con "Personal", sin coincidencias en Personal aunque sí en Trabajo: se ven "0 resultados" y "No hay notas que coincidan con «texto»" (RF-21, RF-25).
- CL-9: Búsqueda activa y categoría seleccionada sin ninguna nota: se ve el mensaje de búsqueda, no el de RF-17 (RF-25).
- CL-10: El usuario cambia de filtro varias veces seguidas con la búsqueda activa: el texto no cambia y los resultados corresponden siempre al último filtro tocado (RF-22, RF-23).
- CL-11: El sistema cierra la app en segundo plano con "Trabajo" y una búsqueda activos: al volver se restaura el texto, pero el filtro es "Todas" (RF-38).
- CL-12: Una nota fijada de Trabajo aparece antes que las no fijadas con el filtro "Trabajo" (RF-12).

## Fuera de alcance
- Crear, renombrar, borrar o reordenar categorías, o añadir categorías distintas de "Trabajo" y "Personal".
- Asignar más de una categoría a una nota.
- Filtrar por "sin categoría", por color, por fecha o por estado de fijada.
- Mostrar la cuadrícula agrupada en secciones por categoría.
- Recordar el filtro seleccionado entre aperturas de la app, también tras un cierre del sistema.
- Cambiar la categoría desde la tarjeta o con selección múltiple, sin abrir el editor.
- Mostrar en la tarjeta una etiqueta con la categoría.
- Buscar por el nombre de la categoría (sigue vigente RF-7 de la spec 004).
- Cambiar el color predeterminado según la categoría (fuera de alcance desde la spec 005).
- El botón de orden y la etiqueta "Última edición", que siguen sin función.

## Criterios de finalización
- Todos los requisitos RF-1 a RF-52 y los casos límite CL-1 a CL-15 tienen pruebas que los verifican y pasan, salvo RF-38, que solo se comprueba a mano (`@SceneStorage` no se puede probar con XCUITest).
- Pruebas unitarias del paquete y pruebas de UI en verde, incluidas las existentes de búsqueda, creación y eliminación.
- El agente `architecture-reviewer` no encuentra violaciones de arquitectura.
- Demo manual en el simulador `iPhone Duo`, en modo claro y oscuro:
  - cambiar entre los tres filtros con las notas de ejemplo y ver el mensaje de RF-17;
  - crear una nota desde "Trabajo" y otra desde "Personal", y comprobar en qué filtros aparece cada una;
  - cambiar la categoría de una nota con un filtro activo;
  - buscar con un filtro activo y cambiar de filtro sin borrar la búsqueda;
  - eliminar la única nota de una categoría y recuperarla con "Deshacer";
  - recorrer los filtros con VoiceOver.

## Dudas abiertas
- Ninguna. Resueltas con el usuario el 2026-12-09: alcance con las dos categorías fijas; filtro y búsqueda combinados; nota nueva con la categoría del filtro; la app abre siempre en "Todas"; contador por categoría; mensaje propio para una categoría vacía; filtros deshabilitados al cargar, con error o sin notas; la cuadrícula vuelve al principio al cambiar de filtro; VoiceOver anuncia el número de notas al cambiar de filtro; al eliminar la última nota, el filtro vuelve a "Todas". Spec aprobada el 2026-12-09.
