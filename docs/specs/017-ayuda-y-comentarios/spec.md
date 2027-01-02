# Spec 017 — Ayuda y comentarios

> Estado: aprobada · Fecha: 2027-01-01 · Base: spec 013 "Ayuda y comentarios" de la versión Android (2026-11-18), adaptada a iOS · Diseño: Figma `JyeMmyDAEO1Y52QnwKwgGH`, "Ayuda y comentarios": `102:2` (claro) y `102:68` (oscuro); búsqueda sin resultados, captura de la versión Android aportada por el usuario el 2027-01-01.

## Contexto y objetivo
La sección "Acerca de" de "Ajustes" muestra la fila "Ayuda y comentarios" ("Nos encanta escucharte"), pero atenuada y sin acción: es la última fila de "Ajustes" que no funciona. Quien tiene una duda sobre la app (dónde están sus notas, cómo recuperar una eliminada, cómo cambiar un color) no tiene dónde consultarla. Esta iteración hace que la fila abra una pantalla de ayuda con preguntas frecuentes que se pueden buscar y desplegar.

Respecto a Android se adapta a lo que ya existe en iOS:
- **Valorar la app:** la sección "Valora la app" no aparece. Se añadirá en otra spec cuando la app esté publicada, para no mostrar una fila que no responde.
- **Búsqueda:** sigue las reglas de la búsqueda de "Mis notas" (spec 004), también con varias palabras, y VoiceOver lee la "x" que la vacía como "Borrar búsqueda", igual que en "Mis notas".
- **Respuestas:** describen la app de iOS. Cambian respecto a Android las respuestas 1, 5, 6, 7, 8, 9 y 11.
- **Nombre:** la fila y la pantalla conservan el nombre y la descripción del diseño, aunque todavía no se puedan enviar comentarios (decidido con el usuario el 2027-01-01).

Relación con otras specs:
- **Spec 005:** la fila "Ayuda y comentarios" deja de estar atenuada (sustituye RF-10 y RF-11 en lo relativo a esta fila, y su mención en "Fuera de alcance").
- **Specs 011, 012, 014, 015 y 016:** sustituye la mención a "Ayuda y comentarios" en su "Fuera de alcance".
- **Spec 004:** sus reglas de coincidencia (RF-8 a RF-13) se aplican también a esta búsqueda; la búsqueda de notas no cambia.

## Usuarios / actores
- Usuario con una duda puntual, que busca una palabra y lee la respuesta.
- Usuario que explora la app y recorre las preguntas para descubrir funciones.
- Usuario de VoiceOver o de texto grande.

## Historias de usuario
- H1: Como usuario quiero abrir la ayuda desde "Ajustes" para resolver dudas sin salir de la app.
- H2: Como usuario quiero buscar entre las preguntas para encontrar la mía sin leerlas todas.
- H3: Como usuario quiero desplegar solo las preguntas que me interesan para leer sus respuestas sin ruido.

## Requisitos funcionales (criterios de aceptación en EARS)

**Entrar y salir**
- RF-1: EL SISTEMA mostrará habilitada la fila "Ayuda y comentarios" de "Ajustes", con la descripción "Nos encanta escucharte".
- RF-2: CUANDO el usuario toque la fila "Ayuda y comentarios", EL SISTEMA abrirá la pantalla "Ayuda y comentarios".
- RF-3: CUANDO el usuario toque el botón de volver, EL SISTEMA regresará a "Ajustes".
- RF-4: CUANDO el usuario deslice desde el borde para volver, EL SISTEMA regresará a "Ajustes".

**Pantalla**
- RF-5: EL SISTEMA mostrará en la parte superior el botón de volver y el título "Ayuda y comentarios".
- RF-6: EL SISTEMA mostrará la cabecera "¿En qué podemos ayudarte?" con el texto "Un poco de ayuda para que tus ideas sigan fluyendo.".
- RF-7: EL SISTEMA mostrará un buscador con el texto de ayuda "Buscar una pregunta".
- RF-8: EL SISTEMA mostrará la sección "Preguntas frecuentes" con las preguntas de la tabla [Preguntas frecuentes](#preguntas-frecuentes), en ese orden.
- RF-9: EL SISTEMA mostrará la pantalla con el tema elegido en "Ajustes" (spec 011), según el diseño de cada tema.

**Desplegar preguntas**
- RF-10: CUANDO el usuario abra la ayuda desde "Ajustes", EL SISTEMA mostrará todas las preguntas cerradas, sin respuesta visible.
- RF-11: CUANDO el usuario toque una pregunta cerrada, EL SISTEMA mostrará su respuesta debajo de ella.
- RF-12: CUANDO el usuario toque una pregunta abierta, EL SISTEMA ocultará su respuesta.
- RF-13: CUANDO el usuario abra o cierre una pregunta, EL SISTEMA mantendrá las demás como estaban.
- RF-14: MIENTRAS una pregunta esté cerrada, EL SISTEMA mostrará en ella una flecha hacia la derecha.
- RF-15: MIENTRAS una pregunta esté abierta, EL SISTEMA mostrará en ella una flecha hacia arriba.

**Buscar**
- RF-16: CUANDO el usuario cambie el texto del buscador, EL SISTEMA mostrará solo las preguntas que coincidan con él.
- RF-17: EL SISTEMA considerará que una pregunta coincide cuando todas las palabras buscadas aparezcan en su texto o en su respuesta, en cualquier orden y repartidas entre ambos.
- RF-18: EL SISTEMA comparará el texto con las reglas de la spec 004 (RF-8 a RF-11 y RF-13): ignora mayúsculas, tildes, diéresis y espacios sobrantes, distingue "ñ" de "n" y acepta partes de una palabra.
- RF-19: EL SISTEMA mostrará los resultados en el mismo orden que la tabla de preguntas.
- RF-20: MIENTRAS el buscador esté vacío o solo tenga espacios, EL SISTEMA mostrará todas las preguntas.
- RF-21: SI ninguna pregunta coincide, ENTONCES EL SISTEMA mostrará bajo el título "Preguntas frecuentes", en lugar de la lista, el mensaje "No hay preguntas que coincidan con «texto»", con el texto buscado sin los espacios exteriores.
- RF-22: MIENTRAS haya texto en el buscador, EL SISTEMA mostrará en su extremo derecho un botón con una "x" para borrarlo.
- RF-23: CUANDO el usuario toque la "x", EL SISTEMA vaciará el buscador.
- RF-24: CUANDO cambien los resultados de la búsqueda, EL SISTEMA conservará abierta o cerrada cada pregunta, también las que dejen de verse.
- RF-25: CUANDO el usuario toque la tecla "Buscar" del teclado, EL SISTEMA ocultará el teclado sin cambiar el texto buscado.
- RF-26: CUANDO el usuario desplace la pantalla, EL SISTEMA ocultará el teclado sin cambiar el texto buscado.

**Conservar el estado**
- RF-27: CUANDO el usuario gire, pliegue o despliegue el dispositivo, EL SISTEMA conservará el texto buscado.
- RF-28: CUANDO el usuario gire, pliegue o despliegue el dispositivo, EL SISTEMA conservará las preguntas abiertas.
- RF-29: CUANDO el usuario vuelva a la app desde otra sin que se haya cerrado, EL SISTEMA conservará el texto buscado y las preguntas abiertas.
- RF-30: CUANDO el usuario salga de la ayuda y vuelva a entrar, EL SISTEMA mostrará el buscador vacío y todas las preguntas cerradas.

**Accesibilidad**
- RF-31: CUANDO VoiceOver enfoque una pregunta, EL SISTEMA leerá su texto e indicará si está abierta o cerrada.
- RF-32: CUANDO VoiceOver enfoque el buscador, EL SISTEMA leerá "Buscar una pregunta" y el texto buscado, si lo hay.
- RF-33: CUANDO el usuario deje de cambiar el texto buscado durante 1 segundo, EL SISTEMA anunciará a VoiceOver el número de resultados ("1 resultado", "3 resultados").
- RF-34: SI ninguna pregunta coincide cuando pasa ese segundo, ENTONCES EL SISTEMA anunciará a VoiceOver el mensaje de RF-21 en lugar del número.
- RF-35: CUANDO VoiceOver enfoque la "x" del buscador, EL SISTEMA leerá "Borrar búsqueda".
- RF-36: CUANDO el usuario cambie el tamaño de texto del sistema, EL SISTEMA ajustará el tamaño de los textos de la pantalla sin cortarlos.

## Preguntas frecuentes
Contenido que muestra la pantalla (RF-8). Las tres primeras son las del diseño.

| # | Pregunta | Respuesta |
|---|---|---|
| 1 | ¿Dónde se guardan mis notas? | Tus notas se guardan en este dispositivo. Para tener una copia en PDF, ve a Ajustes → Exportar notas. |
| 2 | ¿Cómo recupero una nota eliminada? | Al eliminar una nota, pasa a la papelera. Toca «Deshacer» en el aviso que aparece, o ve a Ajustes → Papelera, toca la nota y elige «Restaurar». Las notas de la papelera se eliminan definitivamente cuando se cumple el plazo de «Vaciar automáticamente» (30 días si no lo cambias). |
| 3 | ¿Cómo cambio el color de mis notas? | En la nota, toca «Color de la nota» en la barra inferior, elige un color y toca «Aplicar color». Para elegir el color de las notas nuevas, ve a Ajustes → Color predeterminado. |
| 4 | ¿Cómo organizo mis notas por categoría? | En la nota, elige Trabajo o Personal en la sección «Categoría». En Mis notas, usa los filtros Todas, Trabajo y Personal. |
| 5 | ¿Cómo fijo una nota? | En la nota, toca «Fijar nota» en la barra superior. Para dejar de fijarla, toca el mismo botón otra vez. |
| 6 | ¿Cómo creo una lista de tareas? | Con el cursor en el contenido de la nota, toca «Lista de tareas» en la barra inferior. Toca la casilla de una tarea para marcarla como hecha. |
| 7 | ¿Cómo doy formato al texto? | Selecciona el texto en el contenido de la nota, toca «Aa» en la barra inferior y elige negrita, subrayado o tachado. |
| 8 | ¿Puedo deshacer un cambio? | Sí. En la nota, toca «Deshacer» en la barra inferior o desliza tres dedos hacia la izquierda. Para rehacer, desliza tres dedos hacia la derecha. Los cambios que puedes deshacer se pierden al salir de la nota. |
| 9 | ¿Se guardan mis cambios automáticamente? | Sí, mientras el guardado automático esté activado, que es lo predeterminado. Si lo desactivas en Ajustes → Guardado automático, toca «Guardar» en la nota. Si sales con cambios sin guardar, la app te preguntará qué hacer. |
| 10 | ¿Cómo comparto una nota? | En la nota, toca «Compartir nota» en la barra superior y elige la app con la que compartirla. Se comparten el título, el texto y las imágenes. |
| 11 | ¿Cómo exporto mis notas? | Ve a Ajustes → Exportar notas, elige las notas y toca «Exportar». Una sola nota se guarda como PDF; si eliges varias, se guarda un archivo .zip con un PDF por nota. Después eliges dónde guardarlo. |
| 12 | ¿Cómo cambio entre tema claro y oscuro? | Ve a Ajustes → Tema y elige Claro u Oscuro. |

## Requisitos no funcionales
- **Sin conexión:** la pantalla funciona sin red; las preguntas y respuestas van dentro de la app.
- **Idioma:** todos los textos en español.
- **Contraste:** mínimo 4,5:1 entre texto y fondo en ambos temas.
- **Plataformas:** iPhone y iPad, en vertical y horizontal.

## Casos límite
- CL-1: Búsqueda que coincide solo con la respuesta (por ejemplo, "restaurar"): la pregunta aparece, cerrada si lo estaba (RF-17, RF-24).
- CL-2: Palabras repartidas entre pregunta y respuesta (por ejemplo, "eliminada plazo"): la pregunta 2 aparece (RF-17).
- CL-3: Búsqueda con "ñ": "n" no encuentra "ñ" (RF-18).
- CL-4: Pregunta abierta que deja de coincidir y vuelve a coincidir: reaparece abierta (RF-24).
- CL-5: Texto de búsqueda muy largo: el buscador no limita la longitud, y el mensaje de RF-21 se reparte en varias líneas.
- CL-6: Las 12 preguntas abiertas con el tamaño de texto de accesibilidad más grande: la pantalla se desplaza hasta el final sin cortar contenido (RF-36).
- CL-7: El sistema cierra la app en segundo plano con la ayuda abierta: no se conservan la búsqueda ni las preguntas abiertas.
- CL-8: Una función cambia y su respuesta deja de ser cierta: la spec que cambia la función actualiza también la respuesta.

## Fuera de alcance
- La sección "Valora la app" y abrir App Store o pedir una reseña: irá en otra spec cuando la app esté publicada.
- Enviar comentarios (correo, formulario o similar).
- Enlaces desde las respuestas a las pantallas que mencionan.
- Resaltar el texto coincidente en las preguntas o respuestas.
- Preguntas descargadas de internet o editables por el usuario.
- Otras filas en "Acerca de" (licencias, política de privacidad) y el pie con la versión, que no cambia.
- Traducciones a otros idiomas.

## Criterios de finalización
- Todos los RF con prueba en verde, salvo los que solo se puedan comprobar a mano, que se indicarán.
- Prueba de UI que abre la ayuda desde la fila de "Ajustes", y de la pantalla en ambos temas.
- Demo manual en el simulador, en ambos temas: buscar con y sin tildes, sin resultados, borrar la búsqueda, abrir varias preguntas, girar y volver a entrar.
- Specs 005, 011, 012, 014, 015 y 016 con la nota de cambio que remite a esta spec.
- Pantalla revisada con el usuario frente al diseño, junto con el texto de las 12 respuestas.

## Dudas abiertas
Ninguna. Resueltas con el usuario el 2027-01-01: no se muestra "Valora la app" hasta publicar la app; no se pueden enviar comentarios y se conservan los textos del diseño.
