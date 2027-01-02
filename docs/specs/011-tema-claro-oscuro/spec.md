# Spec 011 — Elegir el tema claro u oscuro

> **Cambiada por la [spec 017](../017-ayuda-y-comentarios/spec.md) (ayuda y comentarios):** la fila "Ayuda y comentarios" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 016](../016-guardado-automatico/spec.md) (guardado automático activable):** la fila "Guardado automático" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 015](../015-exportar-notas/spec.md) (exportar notas):** la fila "Exportar notas" ya funciona ("Fuera de alcance").

> **Cambiada por la [spec 014](../014-papelera/spec.md) (papelera):** la fila "Papelera" ya funciona ("Fuera de alcance").

**Estado:** aprobada (2026-12-14)

## Contexto y objetivo
Hoy la app sigue siempre el modo claro u oscuro del dispositivo, y el usuario no puede elegir otro. En "Ajustes" la fila "Tema" se ve pero está atenuada y no hace nada (spec 005, RF-10); solo muestra el modo del dispositivo (spec 005, RF-12). Quien quiere escribir con la app en oscuro y tener el resto del teléfono en claro, o al revés, no tiene forma de hacerlo. Esta iteración activa la fila "Tema" para que el usuario elija entre "Claro" y "Oscuro". Desde ese momento la app deja de seguir al dispositivo y aplica el tema elegido en todas partes, también en el teclado y en los elementos del sistema que abre. Toma como referencia la hoja "Tema" de la versión Android (captura aportada por el usuario el 2026-12-14), adaptada a iOS.

Diseño: el Figma (`JyeMmyDAEO1Y52QnwKwgGH`) no tiene marco de la hoja "Tema". La estructura de la hoja sale de la captura de Android; sus colores salen de los marcos de "Ajustes" (40:1211 claro, 4:1794 oscuro) y de la hoja de color (40:1115 claro, 4:1710 oscuro).

## Usuarios / actores
- Usuario que prefiere escribir con fondo oscuro aunque el dispositivo esté en modo claro.
- Usuario que prefiere la app en claro aunque el dispositivo esté en modo oscuro.

## Historias de usuario
- H1: Como usuario quiero elegir el tema de la app para escribir con el que me resulte más cómodo, sin cambiar el del dispositivo.
- H2: Como usuario quiero que el tema cambie y la hoja se cierre en cuanto elijo una opción para no dar pasos extra.
- H3: Como usuario quiero que mi tema se conserve al cerrar la app para no elegirlo cada vez.
- H4: Como usuario quiero que el teclado y las pantallas del sistema sigan el mismo tema para que la app no mezcle claro y oscuro.
- H5: Como usuario de VoiceOver quiero oír cuál es el tema vigente y cuál está elegido en la hoja.

## Requisitos funcionales (criterios de aceptación en EARS)

**Fila "Tema" en Ajustes**
- RF-1: EL SISTEMA mostrará habilitada la fila "Tema" de "Ajustes" (reemplaza la parte de "Tema" de la spec 005, RF-10).
- RF-2: EL SISTEMA mostrará en la fila "Tema" el nombre del tema vigente de la app, "Claro" u "Oscuro" (reemplaza la spec 005, RF-12).
- RF-3: CUANDO el usuario toque la fila "Tema", EL SISTEMA mostrará una hoja inferior titulada "Tema".

**Hoja "Tema"**
- RF-4: EL SISTEMA mostrará en la hoja "Tema" dos opciones, en este orden: "Claro" y "Oscuro".
- RF-5: CUANDO se abra la hoja "Tema", EL SISTEMA marcará como elegida la opción del tema vigente.
- RF-6: EL SISTEMA mostrará la opción elegida con una marca de verificación a la derecha.
- RF-7: EL SISTEMA mostrará el nombre de la opción elegida en el color de acento de la app.
- RF-8: EL SISTEMA mostrará el nombre de la opción no elegida en el color de texto normal, sin marca.
- RF-9: CUANDO el usuario toque una opción distinta de la elegida, EL SISTEMA aplicará ese tema a toda la app.
- RF-10: CUANDO el usuario toque una opción, sea "Claro" u "Oscuro", EL SISTEMA cerrará la hoja.
- RF-11: CUANDO el usuario toque la opción que ya está elegida, EL SISTEMA no cambiará el tema.
- RF-12: CUANDO el usuario cierre la hoja sin tocar ninguna opción (deslizándola hacia abajo o tocando fuera de ella), EL SISTEMA no cambiará el tema.
- RF-13: CUANDO se cierre la hoja, EL SISTEMA mostrará en la fila "Tema" el tema vigente.

**Alcance del tema**
- RF-14: MIENTRAS el tema elegido sea "Claro", EL SISTEMA mostrará la app en modo claro aunque el dispositivo esté en modo oscuro.
- RF-15: MIENTRAS el tema elegido sea "Oscuro", EL SISTEMA mostrará la app en modo oscuro aunque el dispositivo esté en modo claro.
- RF-16: CUANDO el usuario cambie el modo claro u oscuro del dispositivo con la app abierta, EL SISTEMA mantendrá el tema elegido en la app.
- RF-17: EL SISTEMA aplicará el tema elegido a todas las pantallas de la app: "Mis notas", el editor, "Ajustes", las hojas, los menús, los avisos y las alertas.
- RF-18: EL SISTEMA aplicará el tema elegido al teclado en pantalla mientras se escribe en la app.
- RF-19: EL SISTEMA aplicará el tema elegido a las pantallas del sistema que abre la app: el selector de fotos, la cámara y el menú de compartir.
- RF-20: EL SISTEMA aplicará el tema elegido a los menús del sistema que se abren dentro de la app, como el de copiar, cortar y pegar. Excepción (aprobada el 2026-12-15): DONDE la nota tenga un color distinto de "Sin color", EL SISTEMA mostrará el menú de copiar, cortar y pegar del editor con el aspecto claro en ambos temas, porque el oscuro no se lee sobre el color de la nota (contraste medido de 2,0 sobre Rosa y 1,9 sobre Vainilla).
- RF-21: DONDE una nota tenga un color distinto de "Sin color", EL SISTEMA mostrará el fondo del editor con ese color, el mismo con ambos temas (sin cambios respecto a la spec 005, RF-27).
- RF-22: DONDE una nota tenga "Sin color", EL SISTEMA mostrará su tarjeta con el gris neutro del tema elegido (spec 005, RF-21, con el tema de la app en lugar del modo del dispositivo).

**Tema inicial y conservación**
- RF-23: CUANDO el usuario elija un tema, EL SISTEMA lo guardará en el dispositivo.
- RF-24: CUANDO la app se abra con un tema guardado, EL SISTEMA aplicará ese tema desde la primera pantalla.
- RF-25: SI no hay ningún tema guardado, ENTONCES EL SISTEMA tomará como tema el modo que tenga el dispositivo en ese momento ("Claro" si está en claro, "Oscuro" si está en oscuro).
- RF-26: CUANDO el sistema tome el tema del dispositivo por no haber ninguno guardado, EL SISTEMA lo guardará como tema elegido.
- RF-27: CUANDO el usuario cambie el modo del dispositivo después de que la app haya guardado un tema, EL SISTEMA no cambiará el tema guardado.
- RF-28: SI el tema guardado no se puede leer, ENTONCES EL SISTEMA aplicará RF-25 y RF-26 como si no hubiera ninguno guardado.

**Fallos al guardar**
- RF-29: SI el tema elegido no se puede guardar, ENTONCES EL SISTEMA lo mantendrá aplicado hasta que se cierre la app.
- RF-30: SI el tema elegido no se puede guardar, ENTONCES EL SISTEMA mostrará en "Ajustes" el aviso "No se pudo guardar el tema", igual que el del color predeterminado (spec 005, RF-58).

**Accesibilidad**
- RF-31: CUANDO VoiceOver enfoque la fila "Tema", EL SISTEMA leerá su título, su descripción y el tema vigente.
- RF-32: CUANDO VoiceOver enfoque una opción de la hoja "Tema", EL SISTEMA leerá su nombre.
- RF-33: CUANDO VoiceOver enfoque una opción de la hoja "Tema", EL SISTEMA indicará si está elegida o no.
- RF-34: CUANDO el usuario cambie el tamaño de texto del sistema, EL SISTEMA ajustará el tamaño de los textos de la hoja "Tema".

## Requisitos no funcionales
- Plataformas: iPhone y iPad con iOS 27 o posterior.
- Apariencia: la hoja "Tema" sigue la captura de la versión Android, adaptada a iOS: asa superior, título "Tema" a la izquierda, sin descripción, sin botón de cerrar y sin vista previa; una fila por opción con el nombre a la izquierda y la marca a la derecha. La hoja ocupa solo la altura que necesita su contenido. Sus colores de fondo, texto, acento y marca son los de la hoja de color del Figma en cada tema (40:1115 en claro, 4:1710 en oscuro). "Ajustes" sigue los marcos 40:1211 (claro) y 4:1794 (oscuro), ahora según el tema de la app y no el del dispositivo.
- Aspecto del cambio: al cerrarse la hoja, "Ajustes" y el resto de la app ya muestran el tema elegido, sin volver a abrir "Ajustes" y sin reiniciar la app.
- Accesibilidad: la zona táctil de cada opción de la hoja mide al menos 44 × 44 pt.
- Datos y privacidad: el tema se guarda solo en el dispositivo y no se envía a ningún servicio.
- Idioma: todos los textos visibles nuevos en español.

## Casos límite
- Primera apertura tras actualizar la app, con el dispositivo en oscuro: la app se ve en oscuro y queda guardado "Oscuro"; si después el dispositivo pasa a claro, la app sigue en oscuro (RF-25 a RF-27).
- Primera apertura de la app recién instalada: mismo comportamiento que tras actualizar (RF-25, RF-26).
- Tocar la opción ya elegida: la hoja se cierra y el tema no cambia (RF-10, RF-11).
- Cambiar de tema varias veces seguidas (abrir la hoja, elegir, volver a abrirla y elegir el otro): la app termina en el último tema elegido, y ese es el guardado.
- Fallo al guardar el tema: la hoja se cierra, el tema elegido se ve en toda la app y "Ajustes" muestra el aviso (RF-29, RF-30).
- Cambiar el modo del dispositivo desde el Centro de control con la hoja "Tema" abierta: la app y la hoja no cambian (RF-16).
- Volver a "Mis notas" tras cambiar el tema: las tarjetas con color se ven igual y las de "Sin color" usan el gris del tema elegido (RF-21, RF-22).
- Abrir el editor de una nota con color con el tema "Oscuro" en un dispositivo en claro: el fondo de la nota es el mismo pastel de siempre (RF-21).
- Escribir en el editor con un tema distinto del modo del dispositivo: el teclado sigue el tema de la app (RF-18).
- Insertar una imagen desde el selector de fotos o la cámara (spec 010) con un tema distinto del modo del dispositivo: esas pantallas siguen el tema de la app (RF-19).
- Pasar la app a segundo plano con la hoja "Tema" abierta y volver: la hoja sigue abierta con el tema vigente marcado.
- Girar el iPad con la hoja abierta: la hoja sigue abierta con el tema vigente marcado.
- Fallo al guardar el tema y cierre de la app: al reabrirla vuelve el último tema guardado o, si no hay ninguno, el modo del dispositivo (RF-24, RF-25, RF-29).
- iPad con dos ventanas de la app: al cambiar el tema en una, la otra también lo aplica, porque es un ajuste de la app y no de la ventana.

## Fuera de alcance
- Una opción "Automático" o "Sistema" que siga el modo del dispositivo.
- Programar el cambio de tema por horario o según la luz ambiente.
- Temas o colores de acento personalizados, o más temas que "Claro" y "Oscuro".
- Cambiar el tema desde fuera de "Ajustes" (por ejemplo, desde "Mis notas" o el editor).
- Cambiar los colores de las notas según el tema, más allá de "Sin color" (RF-21, RF-22).
- Hacer funcionar las filas "Vista de notas", "Guardado automático", "Exportar notas", "Papelera" y "Ayuda y comentarios", que siguen atenuadas.
- Sincronizar el tema entre dispositivos o con la nube.
- Cambiar el icono de la app o la pantalla de arranque según el tema.

## Criterios de finalización
- Todos los RF con prueba en verde (unitarias y de UI).
- Los casos límite tienen prueba, salvo girar el iPad y las dos ventanas (no hay simulador de iPad disponible) y el cambio desde el Centro de control.
- La app compila sin errores.
- El agente `architecture-reviewer` responde "Sin violaciones de arquitectura".
- Demo manual en el simulador de iPhone, con el dispositivo en modo claro y después en modo oscuro:
  - Primera apertura con la app recién instalada: el tema coincide con el del dispositivo y la fila "Tema" lo muestra.
  - Elegir "Oscuro" en la hoja: la hoja se cierra y toda la app cambia sin reiniciarla; repetir eligiendo "Claro".
  - Tocar la opción ya elegida: la hoja se cierra sin cambiar el tema.
  - Cerrar la hoja deslizándola y tocando fuera, sin elegir: el tema no cambia.
  - Cambiar el modo del dispositivo: la app no cambia.
  - Recorrer "Mis notas", el editor (con y sin color), el teclado, el selector de fotos, la cámara, el menú de compartir y el de copiar y pegar: todos siguen el tema de la app, salvo la excepción de RF-20.
  - Cerrar la app por completo, volver a abrirla y comprobar que el tema se conserva.
  - Comparar la hoja "Tema" con la captura de Android (estructura) y con la hoja de color del Figma (colores), en ambos temas.
- Demo manual en iPad, si para entonces hay un simulador de iPad disponible.

## Dudas abiertas
Ninguna.

Resueltas con el usuario el 2026-12-14: solo dos opciones, "Claro" y "Oscuro", sin "Automático"; sin tema guardado se toma el modo del dispositivo y queda fijo; la elección se hace en una hoja inferior (captura de Android); el tema cambia al tocar una opción, sin botón de aplicar, y la hoja se cierra al tocar cualquiera de las dos (cambio pedido por el usuario tras el primer borrador); si el tema no se puede guardar se avisa en "Ajustes" como con el color predeterminado; el tema se aplica a todo, también al teclado y a los elementos del sistema.

Resuelta contra el Figma el 2026-12-14: no hay marco de la hoja "Tema"; la hoja toma la estructura de la captura de Android y los colores de la hoja de color en claro y oscuro (40:1115, 4:1710).
