# Spec 014 — Papelera de notas eliminadas

> **Cambiada por la [spec 017](../017-ayuda-y-comentarios/spec.md) (ayuda y comentarios):** la fila "Ayuda y comentarios" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 016](../016-guardado-automatico/spec.md) (guardado automático activable):** con el guardado automático desactivado, a la papelera va la última versión guardada (RF-2), salvo en una nota que nunca se guardó. La fila "Guardado automático" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 015](../015-exportar-notas/spec.md) (exportar notas):** la fila "Exportar notas" ya funciona ("Fuera de alcance").

> Estado: aprobada · Fecha: 2026-12-24 · Base: spec 012 "Papelera de notas eliminadas" de la versión Android (2026-11-17), adaptada a iOS · Diseño: sin marco en Figma; referencia, tres capturas de la versión Android (confirmación de "Vaciar papelera", hoja "Vaciar automáticamente" y hoja de acciones de una nota).

## Contexto y objetivo
Hoy, al eliminar una nota, el usuario tiene 5 segundos para tocar "Deshacer"; después la nota y sus imágenes se pierden para siempre (spec 003, RF-14 y RF-23). Quien se arrepiente más tarde no tiene remedio. "Ajustes" ya muestra la fila "Papelera", pero atenuada. Esta iteración hace que eliminar sea reversible: la nota pasa a una papelera, desde la que se puede restaurar o eliminar definitivamente, y se borra sola cuando se cumple el plazo que el usuario elige en la propia papelera.

Respecto a Android se adapta a lo que ya existe en iOS:
- El guardado automático siempre está activo (spec 002, RF-24). La papelera guarda lo que el usuario veía en el editor, incluidos los últimos cambios sin guardar, y no la última versión guardada.
- No existe la pantalla de exportar, así que no aparece en los requisitos.
- El aviso con "Deshacer" conserva la duración y el comportamiento con VoiceOver de la spec 003.
- El borrado automático se comprueba también cuando la app vuelve a primer plano, porque en iOS puede pasar días sin cerrarse.

Relación con otras specs:
- **Spec 003:** cambia el texto del aviso (RF-10 y RF-32). Ocultar el aviso ya no hace definitiva la eliminación (RF-14, RF-20 a RF-23), y tampoco lo hace un fallo de "Deshacer" (RF-31). Sustituye su línea de "Fuera de alcance" sobre la papelera.
- **Spec 005:** la fila "Papelera" deja de estar atenuada (RF-10), cambia su descripción (RF-6) y deja de aplicarse RF-15.
- **Spec 010:** las imágenes ya no se borran al ocultarse el aviso, sino al eliminar la nota definitivamente (RF-48).
- **Specs 011 y 012:** sustituye la mención a "Papelera" en su "Fuera de alcance".

## Usuarios / actores
- Persona que usa la app en iPhone o iPad para guardar notas personales y de trabajo.

## Historias de usuario
- H1: Como usuario quiero deshacer una eliminación al momento para corregir un toque equivocado sin buscar la nota.
- H2: Como usuario quiero restaurar una nota que eliminé hace días para recuperarla tal como estaba.
- H3: Como usuario quiero eliminar notas definitivamente, una a una o todas a la vez, para que no queden en el dispositivo.
- H4: Como usuario quiero elegir cuánto tiempo se guardan las notas en la papelera para decidir entre poder recuperar más y acumular menos.

## Definiciones
- **Plazo vigente:** el tiempo que una nota puede estar en la papelera ("7 días", "30 días", "90 días" o "Nunca").
- **Nota vencida:** nota que lleva en la papelera más tiempo que el plazo vigente. Con "Nunca" no hay notas vencidas.
- **Días que faltan:** días de calendario entre hoy y el día en que la nota vence.
- **Eliminar definitivamente:** borrar del dispositivo la nota y sus imágenes, sin forma de recuperarlas.

## Requisitos funcionales (criterios de aceptación en EARS)

**Mover a la papelera**
- RF-1: CUANDO el usuario elija "Eliminar nota" en el editor, EL SISTEMA moverá la nota a la papelera sin pedir confirmación.
- RF-2: CUANDO el sistema mueva una nota a la papelera, EL SISTEMA guardará en ella el título y el contenido que se veían en el editor, incluidos los cambios que aún no se habían guardado.
- RF-3: CUANDO el usuario elimine una nota nueva con texto o imágenes que aún no se había guardado, EL SISTEMA la moverá a la papelera.
- RF-4: SI el usuario elimina una nota nueva sin título ni contenido, ENTONCES EL SISTEMA la descartará sin moverla a la papelera (spec 003, RF-9).
- RF-5: SI el usuario elimina una nota existente a la que había vaciado el título y el contenido, ENTONCES EL SISTEMA moverá a la papelera su última versión guardada.
- RF-6: CUANDO el sistema mueva una nota a la papelera, EL SISTEMA registrará la fecha y la hora en que entró.
- RF-7: CUANDO el sistema mueva una nota a la papelera, EL SISTEMA conservará sus imágenes.
- RF-8: EL SISTEMA excluirá las notas de la papelera de "Mis notas", de su contador, de la búsqueda y de los filtros de categoría.
- RF-9: SI la nota no se puede mover a la papelera, ENTONCES EL SISTEMA se comportará como en una eliminación fallida de la spec 003 (RF-27 a RF-29).

**Aviso y deshacer**
- RF-10: CUANDO el sistema regrese a "Mis notas" tras mover una nota a la papelera, EL SISTEMA mostrará el aviso "Nota movida a la papelera" con el botón "Deshacer".
- RF-11: CUANDO el aviso se oculte sin que el usuario haya tocado "Deshacer", EL SISTEMA mantendrá la nota en la papelera.
- RF-12: CUANDO el usuario abra "Ajustes" con el aviso visible, EL SISTEMA ocultará el aviso.
- RF-13: CUANDO el usuario toque "Deshacer", EL SISTEMA devolverá la nota a "Mis notas" tal como establece RF-29.
- RF-14: SI "Deshacer" falla, ENTONCES EL SISTEMA mantendrá la nota en la papelera.
- RF-15: SI "Deshacer" falla, ENTONCES EL SISTEMA mostrará en "Mis notas" el mensaje "No se pudo recuperar la nota".

**Fila "Papelera" en Ajustes**
- RF-16: EL SISTEMA mostrará habilitada la fila "Papelera" de "Ajustes".
- RF-17: MIENTRAS la papelera tenga notas, EL SISTEMA mostrará su número como descripción de la fila ("8 notas", "1 nota").
- RF-18: MIENTRAS la papelera esté vacía, EL SISTEMA mostrará "Vacía" como descripción de la fila.
- RF-19: SI no se puede saber cuántas notas hay en la papelera, ENTONCES EL SISTEMA mostrará la fila sin descripción.
- RF-20: CUANDO el usuario toque la fila "Papelera", EL SISTEMA abrirá la pantalla "Papelera".
- RF-21: CUANDO el usuario toque el botón de volver de la papelera, EL SISTEMA regresará a "Ajustes".

**Pantalla "Papelera"**
- RF-22: EL SISTEMA mostrará las notas de la papelera en una sola columna, con independencia de la vista elegida en "Mis notas".
- RF-23: EL SISTEMA ordenará las notas de la papelera de la eliminada más recientemente a la más antigua.
- RF-24: EL SISTEMA mostrará en cada tarjeta el título, el resumen, la primera imagen y el color de la nota con el mismo aspecto que la tarjeta de lista de "Mis notas" (spec 012, RF-17 a RF-22 y RF-27 a RF-31), sin icono de fijada, categoría ni fecha de edición.
- RF-25: MIENTRAS el plazo vigente no sea "Nunca", EL SISTEMA mostrará en la parte inferior de cada tarjeta los días que faltan: "Se eliminará en N días", "Se eliminará mañana" si falta 1 o "Se eliminará hoy" si faltan 0.
- RF-26: MIENTRAS la papelera tenga notas, EL SISTEMA mostrará encima de la lista cuántas hay ("8 notas", "1 nota").
- RF-27: MIENTRAS la papelera esté vacía, EL SISTEMA mostrará el mensaje "La papelera está vacía" en lugar de la lista.
- RF-28: SI no se pueden leer las notas de la papelera, ENTONCES EL SISTEMA mostrará el mensaje "No se pudo cargar la papelera" en lugar de la lista.

**Restaurar**
- RF-29: CUANDO el sistema devuelva una nota a "Mis notas", EL SISTEMA conservará el título, el contenido, el formato, las tareas, las imágenes, el color, la categoría, el estado de fijada y la fecha de última edición con los que entró en la papelera.
- RF-30: CUANDO el usuario toque una nota de la papelera, EL SISTEMA abrirá, en lugar de la nota, una hoja inferior titulada con el título de la nota y con las acciones "Restaurar" y "Eliminar definitivamente", en ese orden.
- RF-31: CUANDO el usuario cierre la hoja de acciones sin elegir ninguna, EL SISTEMA mantendrá la nota en la papelera.
- RF-32: CUANDO el usuario toque "Restaurar", EL SISTEMA devolverá la nota a "Mis notas".
- RF-33: CUANDO el sistema restaure una nota, EL SISTEMA mostrará en la papelera durante 5 segundos el aviso "Nota restaurada".
- RF-34: SI la nota no se puede restaurar, ENTONCES EL SISTEMA la mantendrá en la papelera.
- RF-35: SI la nota no se puede restaurar, ENTONCES EL SISTEMA mostrará el aviso "No se pudo restaurar la nota".

**Eliminar definitivamente**
- RF-36: CUANDO el usuario toque "Eliminar definitivamente", EL SISTEMA pedirá confirmación con el título "¿Eliminar definitivamente?", el texto "No podrás recuperarla." y los botones "Cancelar" y "Eliminar".
- RF-37: CUANDO el usuario confirme, EL SISTEMA eliminará definitivamente la nota.
- RF-38: CUANDO el usuario cancele, EL SISTEMA mantendrá la nota en la papelera.
- RF-39: SI la nota no se puede eliminar, ENTONCES EL SISTEMA la mantendrá en la papelera.
- RF-40: SI la nota no se puede eliminar, ENTONCES EL SISTEMA mostrará el aviso "No se pudo eliminar la nota".

**Vaciar la papelera**
- RF-41: MIENTRAS la papelera tenga notas, EL SISTEMA mostrará encima de la lista la acción "Vaciar papelera".
- RF-42: MIENTRAS la papelera esté vacía, EL SISTEMA ocultará la acción "Vaciar papelera".
- RF-43: CUANDO el usuario toque "Vaciar papelera", EL SISTEMA pedirá confirmación con el título "¿Vaciar la papelera?", el texto "Se eliminarán definitivamente N notas." ("Se eliminará definitivamente 1 nota." con una sola) y los botones "Cancelar" y "Vaciar".
- RF-44: CUANDO el usuario confirme, EL SISTEMA eliminará definitivamente todas las notas de la papelera.
- RF-45: CUANDO el usuario cancele, EL SISTEMA mantendrá todas las notas en la papelera.
- RF-46: SI alguna nota no se puede eliminar al vaciar, ENTONCES EL SISTEMA la mantendrá en la papelera.
- RF-47: SI alguna nota no se puede eliminar al vaciar, ENTONCES EL SISTEMA mostrará el aviso "No se pudo vaciar la papelera".

**Plazo**
- RF-48: EL SISTEMA mostrará en la barra superior de la papelera un botón para elegir el plazo, también cuando la papelera esté vacía.
- RF-49: CUANDO el usuario toque el botón del plazo, EL SISTEMA abrirá una hoja inferior titulada "Vaciar automáticamente" con las opciones "7 días", "30 días", "90 días" y "Nunca", en ese orden.
- RF-50: MIENTRAS la hoja del plazo esté abierta, EL SISTEMA mostrará marcado el plazo vigente.
- RF-51: CUANDO el usuario toque una opción de la hoja del plazo, EL SISTEMA cerrará la hoja.
- RF-52: CUANDO el usuario cierre la hoja del plazo sin tocar ninguna opción, EL SISTEMA mantendrá el plazo vigente.
- RF-53: CUANDO el usuario elija un plazo con el que ninguna nota de la papelera quede vencida, EL SISTEMA lo aplicará sin pedir confirmación.
- RF-54: CUANDO el usuario elija un plazo con el que alguna nota de la papelera quede vencida, EL SISTEMA pedirá confirmación con el texto "N notas llevan más de P días en la papelera y se eliminarán definitivamente." ("1 nota lleva más de P días en la papelera y se eliminará definitivamente." con una sola).
- RF-55: CUANDO el usuario confirme el cambio de plazo, EL SISTEMA aplicará el plazo nuevo.
- RF-56: CUANDO el usuario confirme el cambio de plazo, EL SISTEMA eliminará definitivamente las notas que queden vencidas.
- RF-57: CUANDO el usuario cancele el cambio de plazo, EL SISTEMA mantendrá el plazo anterior sin eliminar ninguna nota.
- RF-58: EL SISTEMA aplicará el plazo vigente a todas las notas de la papelera, contando desde que entró cada una.
- RF-59: EL SISTEMA conservará el plazo elegido al cerrar y volver a abrir la app.
- RF-60: SI el usuario no ha elegido ningún plazo, ENTONCES EL SISTEMA usará "30 días".
- RF-61: SI el plazo guardado no se puede leer, ENTONCES EL SISTEMA usará "Nunca" hasta que el usuario elija otro.
- RF-62: SI el plazo elegido no se puede guardar, ENTONCES EL SISTEMA mantendrá el plazo anterior sin eliminar ninguna nota.
- RF-63: SI el plazo elegido no se puede guardar, ENTONCES EL SISTEMA mostrará el aviso "No se pudo guardar el plazo".

**Borrado automático**
- RF-64: CUANDO la app se abra o vuelva a primer plano, EL SISTEMA eliminará definitivamente las notas vencidas.
- RF-65: EL SISTEMA excluirá las notas vencidas de la papelera y de su número de notas, aunque todavía no se hayan borrado.
- RF-66: SI una nota vencida no se puede borrar, ENTONCES EL SISTEMA volverá a intentarlo la siguiente vez que la app se abra o vuelva a primer plano, sin mostrar ningún aviso.

**Accesibilidad**
- RF-67: CUANDO aparezca el aviso "Nota movida a la papelera" o "Nota restaurada", EL SISTEMA anunciará su texto a VoiceOver.
- RF-68: CUANDO VoiceOver enfoque una nota de la papelera, EL SISTEMA leerá su título, su contenido y el texto de los días que faltan.
- RF-69: CUANDO VoiceOver enfoque el botón del plazo, EL SISTEMA leerá "Vaciar automáticamente" y el plazo vigente.
- RF-70: CUANDO VoiceOver enfoque una opción de la hoja del plazo, EL SISTEMA leerá su nombre e indicará si está elegida.
- RF-71: CUANDO VoiceOver enfoque la fila "Papelera" de "Ajustes", EL SISTEMA leerá su título y su descripción.
- RF-72: CUANDO el usuario cambie el tamaño de texto del sistema, EL SISTEMA ajustará el tamaño de los textos de la papelera y de sus hojas.

## Requisitos no funcionales
- Plataformas: iPhone y iPad con iOS 27 o posterior.
- Datos del usuario: al actualizar la app, todas las notas existentes se conservan con sus imágenes y quedan fuera de la papelera.
- Apariencia: la papelera sigue las capturas de Android adaptadas a iOS: botón de volver y título arriba, botón del plazo a la derecha, contador a la izquierda y "Vaciar papelera" a la derecha sobre la lista. Las hojas siguen el estilo de la hoja "Tema" (spec 011). En la hoja de acciones cada acción lleva un icono a la izquierda (flecha de deshacer y papelera), y las dos usan el color de texto normal, no rojo. Las confirmaciones usan la alerta del sistema.
- Tema: todo lo nuevo sigue el tema elegido en la app (spec 011).
- Accesibilidad: la zona táctil de cada botón, tarjeta y opción mide al menos 44 × 44 pt.
- Contraste: el texto de los días que faltan tiene un contraste mínimo de 4,5:1 sobre cada uno de los ocho fondos de nota, en ambos temas.
- Datos y privacidad: la papelera y el plazo se guardan solo en el dispositivo.
- Idioma: todos los textos visibles nuevos en español.

## Casos límite
- CL-1: La app se cierra a la fuerza con el aviso visible: la nota está en la papelera (RF-1, RF-11).
- CL-2: Eliminar la última nota: "Mis notas" muestra su estado vacío aunque haya notas en la papelera (RF-8).
- CL-3: Todas las notas están en la papelera y se reabre la app: no vuelven a aparecer las notas de ejemplo.
- CL-4: Nota fijada: en la papelera no se ve como fijada y al restaurarla vuelve fijada (RF-24, RF-29).
- CL-5: Nota restaurada: ocupa en "Mis notas" el lugar que le da su fecha de última edición, no el primero (RF-29).
- CL-6: Restaurar una nota y volver a eliminarla: el plazo cuenta desde la última eliminación (RF-6).
- CL-7: Nota nueva que llegó a guardarse y que el usuario vacía antes de volver: se descarta sin pasar por la papelera (spec 002, RF-33).
- CL-8: Nota sin título: la tarjeta y la hoja de acciones muestran "Sin título", como en "Mis notas" (RF-24, RF-30).
- CL-9: Nota con solo una imagen: la tarjeta muestra la imagen (RF-24).
- CL-10: Pasar de "Nunca" a "7 días" con notas de hace meses: se pide confirmación (RF-54).
- CL-11: Alargar el plazo: las notas que siguen en la papelera cuentan con el plazo nuevo desde que entraron (RF-58).
- CL-12: Reloj del dispositivo atrasado después de eliminar: los días que faltan nunca superan el plazo vigente.
- CL-13: Reloj del dispositivo adelantado: las notas que resulten vencidas se eliminan definitivamente, como si hubiera pasado el tiempo (RF-64).
- CL-14: Una nota vence con la hoja de acciones abierta y la app vuelve a primer plano: la nota desaparece y la hoja se cierra.
- CL-15: Girar el dispositivo con una hoja o una confirmación abiertas: se mantienen.
- CL-16: Nota con un título largo: la hoja de acciones lo muestra en 2 líneas como máximo, terminado en puntos suspensivos si no cabe (RF-30).
- CL-17: Notas eliminadas antes de esta versión: se borraron para siempre y no aparecen en la papelera.

## Fuera de alcance
- Abrir, leer completa, editar o compartir una nota de la papelera.
- Seleccionar varias notas de la papelera para restaurarlas o eliminarlas a la vez.
- Buscar, filtrar o cambiar el orden dentro de la papelera.
- Mostrar la papelera en cuadrícula.
- Eliminar notas desde "Mis notas" (deslizar, pulsación larga o selección múltiple).
- Eliminar una nota existente cuando el usuario vacía su título y su contenido (sigue pendiente desde la spec 002).
- Elegir el plazo desde "Ajustes".
- Plazos distintos de 7, 30 y 90 días y "Nunca".
- Avisar antes de que una nota se borre automáticamente.
- Borrar notas vencidas con la app cerrada o en segundo plano.
- Mostrar cuánto espacio ocupa la papelera.
- Hacer funcionar las filas "Guardado automático", "Exportar notas" y "Ayuda y comentarios", que siguen atenuadas.
- Sincronizar la papelera entre dispositivos o con la nube.

## Criterios de finalización
- Todos los RF con prueba en verde (unitarias y de UI), incluidas las existentes de eliminación, imágenes y "Ajustes".
- Actualización desde la versión anterior probada con notas e imágenes existentes, sin pérdida de datos.
- La app compila sin errores.
- El agente `architecture-reviewer` responde "Sin violaciones de arquitectura".
- Demo manual en el simulador de iPhone, en ambos temas:
  - eliminar una nota y deshacer;
  - eliminar otra, dejar pasar el aviso y restaurarla con sus imágenes;
  - eliminar definitivamente una nota y vaciar la papelera;
  - cambiar el plazo, incluido acortarlo con notas afectadas;
  - comprobar que una nota vencida se borra al abrir la app.
- Demo manual en iPad, si para entonces hay un simulador de iPad disponible.
- Specs 003, 005, 010, 011 y 012 anotadas donde esta las sustituye.

## Dudas abiertas
Ninguna. Resueltas con el usuario el 2026-12-24: la papelera guarda lo que se veía en el editor (RF-2) y se muestra siempre en lista, según las capturas de Android (RF-22).

Propuestas en el borrador y aprobadas con la spec: la tarjeta muestra la primera imagen y omite la categoría (RF-24); los días que faltan se cuentan por días de calendario (RF-25); un plazo ilegible se trata como "Nunca" para no borrar nada por error (RF-61); las notas vencidas se borran también al volver a primer plano (RF-64); abrir "Ajustes" oculta el aviso (RF-12); el título de la hoja de acciones se corta a 2 líneas (CL-16).
