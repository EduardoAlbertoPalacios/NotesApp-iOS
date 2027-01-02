# Spec 016 — Guardado automático activable

> **Cambiada por la [spec 017](../017-ayuda-y-comentarios/spec.md) (ayuda y comentarios):** la fila "Ayuda y comentarios" ya funciona ("Fuera de alcance").

> Estado: aprobada · Fecha: 2026-12-29 · Base: spec 009 "Guardado automático activable" de la versión Android (2026-11-06), adaptada a iOS · Diseño: fila "Guardado automático" de "Ajustes" en el Figma `JyeMmyDAEO1Y52QnwKwgGH`, `4:1794` (oscuro) y `40:1211` (claro). El botón "Guardar", el estado "Cambios sin guardar" y el diálogo de salida no tienen marco: su referencia son dos capturas de la versión Android.

## Contexto y objetivo
El editor siempre guarda solo: 1 segundo después del último cambio y al volver a "Mis notas" (spec 002, RF-24 y RF-25). "Ajustes" muestra la fila "Guardado automático" con el interruptor activado, pero atenuada y sin función. Quien quiere probar cambios sin que queden guardados, o decidir cuándo cambia una nota, no puede hacerlo. Esta iteración permite desactivar el guardado automático y, con él desactivado, guardar los cambios de cada nota solo cuando el usuario lo pida, sin que los pierda por salir sin querer.

**Diferencias con la versión Android**
- **Espera del guardado automático:** se mantiene 1 segundo (spec 002, RF-24), no 500 ms.
- **Salida del editor:** solo con la flecha de volver; el editor de iOS no admite el gesto de volver.
- **Nota existente vaciada:** el botón "Guardar" se deshabilita y el diálogo no ofrece "Guardar". En Android el botón está activo pero no hace nada.
- **Nota nueva nunca guardada que se elimina:** va a la papelera como se ve en el editor.
- **Cerrar la app desde la multitarea:** los cambios sin guardar también se recuperan. En Android se descartan.
- **Error al guardar:** se muestra el mensaje que ya existe en el editor (spec 002, RF-38), no un aviso nuevo.

**Relación con otras specs**
- **Spec 005:** sustituye RF-14, y RF-10 y RF-11 en lo relativo a esta fila. También su mención en "Fuera de alcance".
- **Specs 002, 003, 005, 006, 007, 008, 009, 010 y 014:** lo que dicen sobre cuándo se guarda una nota sigue igual con el guardado automático activado. Con él desactivado manda esta spec; en concreto, sustituye:
  - RF-23 a RF-25, RF-33, RF-42 y RF-43 de la spec 002.
  - RF-17 de la spec 003 y RF-2 de la spec 014, para las notas que ya se habían guardado.
- **Spec 013:** compartir no cambia: se comparte lo que se ve en el editor, esté guardado o no (RF-6).
- **Specs 011, 012, 013, 014 y 015:** sustituye la mención a "Guardado automático" en su "Fuera de alcance", donde aparezca.

**Términos**
- **Cambios sin guardar:** diferencias entre la nota que se ve en el editor y su última versión guardada. En una nota nueva nunca guardada los hay si tiene título, contenido o alguna imagen.
- **Nota vacía:** sin título, sin contenido y sin imágenes, aunque tenga color, categoría o esté fijada.

## Usuarios / actores
- Usuario que prefiere confirmar sus cambios y decidir cuándo se guarda una nota.
- Usuario que prueba ideas sobre una nota existente y quiere poder volver a la versión anterior.
- Usuario actual, que espera que todo siga igual si no toca el ajuste.
- Usuario de VoiceOver o de texto grande.

## Historias de usuario
- H1: Como usuario quiero desactivar el guardado automático para que mis notas solo cambien cuando yo lo decida.
- H2: Como usuario quiero un botón para guardar para confirmar los cambios cuando estén listos.
- H3: Como usuario quiero que la app me avise si salgo con cambios sin guardar para no perderlos sin querer.
- H4: Como usuario quiero descartar los cambios de una nota para volver a su última versión guardada.
- H5: Como usuario quiero recuperar los cambios sin guardar si la app se cierra mientras uso otra para no perder trabajo sin haber hecho nada.

## Requisitos funcionales (criterios de aceptación en EARS)

**Fila en "Ajustes"**
- RF-1: EL SISTEMA mostrará habilitada la fila "Guardado automático".
- RF-2: MIENTRAS "Ajustes" esté abierta, EL SISTEMA mostrará el interruptor activado o desactivado según el estado vigente del guardado automático.
- RF-3: CUANDO el usuario toque la fila "Guardado automático", incluido su interruptor, EL SISTEMA cambiará el estado del guardado automático.
- RF-4: CUANDO el usuario cambie el estado del guardado automático, EL SISTEMA lo guardará en el dispositivo.
- RF-5: SI no hay ningún estado guardado, ENTONCES EL SISTEMA mantendrá activado el guardado automático.
- RF-6: SI el estado guardado no se puede leer, ENTONCES EL SISTEMA mantendrá activado el guardado automático.
- RF-7: SI el estado elegido no se puede guardar, ENTONCES EL SISTEMA lo mantendrá vigente hasta que se cierre la app.
- RF-8: SI el estado elegido no se puede guardar, ENTONCES EL SISTEMA mostrará en "Ajustes" el aviso "No se pudo guardar el ajuste de guardado automático".
- RF-9: CUANDO el usuario cambie el estado del guardado automático, EL SISTEMA lo aplicará a las notas que se abran después.

**Guardado automático activado**
- RF-10: MIENTRAS el guardado automático esté activado, EL SISTEMA guardará las notas igual que antes de esta iteración.
- RF-11: MIENTRAS el guardado automático esté activado, EL SISTEMA no mostrará en el editor el botón "Guardar".

**Guardado automático desactivado: editor**
- RF-12: MIENTRAS el guardado automático esté desactivado, EL SISTEMA no modificará la última versión guardada de una nota por los cambios hechos en el editor hasta que el usuario pida guardarlos.
- RF-13: EL SISTEMA aplicará RF-12 a los cambios de título, contenido, formato, tareas, imágenes, color, categoría y estado de fijada.
- RF-14: MIENTRAS el guardado automático esté desactivado, EL SISTEMA mostrará en la barra superior del editor el botón "Guardar", con texto, a la izquierda del botón de fijar.
- RF-15: MIENTRAS la nota no tenga cambios sin guardar, EL SISTEMA mostrará deshabilitado el botón "Guardar".
- RF-16: MIENTRAS la nota esté vacía, EL SISTEMA mostrará deshabilitado el botón "Guardar".
- RF-17: MIENTRAS la nota tenga cambios sin guardar, EL SISTEMA mostrará "Cambios sin guardar" en el lugar de "Todos los cambios guardados".
- RF-18: CUANDO el usuario toque el botón "Guardar", EL SISTEMA guardará todos los cambios sin guardar de la nota.
- RF-19: CUANDO el usuario guarde una nota con cambios, EL SISTEMA actualizará su fecha de última edición al momento del guardado, salvo en el caso de la spec 008, RF-52.
- RF-20: CUANDO termine de guardarse la nota, EL SISTEMA mostrará "Todos los cambios guardados".
- RF-21: CUANDO el usuario guarde una nota con el botón "Guardar", EL SISTEMA permanecerá en el editor.
- RF-22: CUANDO el usuario guarde una nota con el botón "Guardar", EL SISTEMA conservará los pasos que se pueden deshacer y rehacer.

**Guardado automático desactivado: salir del editor**
- RF-23: CUANDO el usuario toque el botón de volver con cambios sin guardar, EL SISTEMA mostrará el diálogo "¿Guardar los cambios?" con el mensaje "Si sales sin guardar, perderás los cambios.".
- RF-24: EL SISTEMA ofrecerá en el diálogo las opciones "Guardar", "Descartar" y "Cancelar".
- RF-25: SI la nota está vacía, ENTONCES EL SISTEMA ofrecerá en el diálogo solo "Descartar" y "Cancelar".
- RF-26: CUANDO el usuario elija "Guardar" en el diálogo, EL SISTEMA guardará los cambios sin guardar.
- RF-27: CUANDO termine bien el guardado pedido en el diálogo, EL SISTEMA regresará a "Mis notas".
- RF-28: CUANDO el usuario elija "Descartar", EL SISTEMA regresará a "Mis notas" sin guardar los cambios.
- RF-29: CUANDO el usuario descarte los cambios de una nota ya guardada, EL SISTEMA la dejará igual que en su última versión guardada, incluidas sus imágenes y su fecha de última edición.
- RF-30: CUANDO el usuario descarte una nota nueva que nunca se guardó, EL SISTEMA no la añadirá a "Mis notas" ni a la papelera.
- RF-31: CUANDO el usuario elija "Cancelar", EL SISTEMA seguirá en el editor con los cambios sin guardar.
- RF-32: SI el usuario toca el botón de volver sin cambios sin guardar, ENTONCES EL SISTEMA regresará a "Mis notas" sin mostrar el diálogo.
- RF-33: SI el usuario toca el botón de volver en una nota nueva vacía que nunca se guardó, ENTONCES EL SISTEMA la descartará sin mostrar el diálogo.

**Guardado automático desactivado: eliminar**
- RF-34: CUANDO el usuario elimine una nota con cambios sin guardar, EL SISTEMA no mostrará el diálogo "¿Guardar los cambios?".
- RF-35: CUANDO el usuario elimine una nota ya guardada, EL SISTEMA moverá a la papelera su última versión guardada.
- RF-36: CUANDO el usuario elimine una nota nueva con título, contenido o imágenes que nunca se guardó, EL SISTEMA moverá a la papelera la nota tal como se ve en el editor.
- RF-37: CUANDO el usuario toque "Deshacer" en el aviso de eliminación, EL SISTEMA recuperará la misma versión que se movió a la papelera.

**Guardado automático desactivado: errores**
- RF-38: SI un guardado falla, ENTONCES EL SISTEMA mostrará en el editor el mensaje "No se pudieron guardar los cambios. Lo que escribiste sigue aquí.".
- RF-39: SI un guardado falla, ENTONCES EL SISTEMA mantendrá los cambios como cambios sin guardar.
- RF-40: SI falla el guardado pedido en el diálogo, ENTONCES EL SISTEMA seguirá en el editor.

**Guardado automático desactivado: segundo plano**
- RF-41: CUANDO el usuario vuelva a la app tras pasarla a segundo plano con cambios sin guardar, EL SISTEMA mostrará la nota con esos cambios.
- RF-42: SI la app se cierra en segundo plano mientras una nota tiene cambios sin guardar, ENTONCES EL SISTEMA mostrará esa nota en el editor, con esos cambios, la próxima vez que se abra la app.
- RF-43: CUANDO el sistema recupere cambios por RF-42, EL SISTEMA los mantendrá como cambios sin guardar.
- RF-44: CUANDO el usuario abra la app después de cerrarla él mismo desde la multitarea con cambios sin guardar, EL SISTEMA los recuperará igual que en RF-42. **Cambio (2026-12-29):** antes pedía descartarlos; en el simulador (iOS 27.1) no se encontró ninguna señal fiable de quién cerró la app (ver el plan).
- RF-45: CUANDO el usuario guarde o descarte los cambios de una nota, o la elimine, EL SISTEMA borrará del dispositivo la copia conservada para RF-42.

**Accesibilidad**
- RF-46: CUANDO VoiceOver enfoque la fila "Guardado automático", EL SISTEMA leerá su título, su descripción y si está activado o desactivado.
- RF-47: CUANDO VoiceOver enfoque el botón "Guardar", EL SISTEMA leerá "Guardar" y, si está deshabilitado, lo indicará.
- RF-48: CUANDO termine un guardado pedido con el botón "Guardar", EL SISTEMA anunciará a VoiceOver el resultado: "Todos los cambios guardados" o el mensaje de RF-38.
- RF-49: CUANDO el usuario cambie el tamaño de texto del sistema, EL SISTEMA ajustará el tamaño del texto del botón "Guardar" sin ocultar ni solapar los demás botones de la barra superior.

## Requisitos no funcionales
- **Plataformas:** iPhone y iPad con iOS 27 o posterior.
- **Apariencia:** la fila sigue los marcos `4:1794` y `40:1211`. El botón "Guardar" usa el color de los demás botones de la barra superior y se ve atenuado cuando está deshabilitado. El diálogo usa el estilo de los diálogos actuales del editor.
- **Tema y color:** el botón y el estado se leen sobre los ocho fondos de nota, con un contraste mínimo de 4,5:1 cuando están habilitados, en ambos temas.
- **Accesibilidad:** la zona táctil de la fila y del botón "Guardar" mide al menos 44 × 44 pt.
- **Datos y privacidad:** el ajuste y los cambios conservados para RF-42 se guardan solo en el dispositivo y no se envían a ningún servicio.
- **Datos existentes:** activar esta funcionalidad no altera ninguna nota.
- **Idioma:** todos los textos visibles nuevos en español.

## Casos límite
- CL-1: Primera apertura tras actualizar la app: el guardado automático sigue activado (RF-5).
- CL-2: Deshacer hasta la última versión guardada: deja de haber cambios sin guardar, y "Guardar" se deshabilita (RF-15).
- CL-3: Cambiar algo y dejarlo como estaba, por ejemplo fijar y desfijar: no quedan cambios sin guardar (RF-15, RF-32).
- CL-4: Nota nueva vacía a la que solo se cambió el color, la categoría o el estado de fijada: se descarta al volver, sin diálogo (RF-33).
- CL-5: Nota nueva solo con imágenes: tiene cambios sin guardar, así que aparece el diálogo (RF-23).
- CL-6: Nota ya guardada a la que se le borra todo: "Guardar" deshabilitado; al volver, el diálogo solo ofrece "Descartar" y "Cancelar", y al descartar conserva su última versión (RF-16, RF-25, RF-29).
- CL-7: Nota creada y guardada en la misma sesión que después se vacía: igual que CL-6; no se elimina como en la spec 002, RF-33.
- CL-8: Nota con contenido y sin título: se guarda como "Sin título" (spec 002, RF-34).
- CL-9: Añadir imágenes y descartar: la nota queda sin ellas (RF-29).
- CL-10: Quitar una imagen y descartar: la nota la conserva (RF-29).
- CL-11: Quitar una imagen, guardar y deshacer: la imagen vuelve y hay cambios sin guardar (RF-22).
- CL-12: Seguir escribiendo mientras se guarda: lo escrito después queda como cambios sin guardar (RF-17).
- CL-13: Tocar "Guardar" dos veces seguidas: se guarda una sola vez (RF-15).
- CL-14: Eliminar una nota ya guardada y vaciada en el editor: va a la papelera su última versión guardada (RF-35).
- CL-15: Eliminar una nota nueva vacía: se descarta sin pasar por la papelera (spec 014, RF-4).
- CL-16: La eliminación falla: la nota sigue en el editor con sus cambios sin guardar (spec 003, RF-29).
- CL-17: Girar el dispositivo, plegar o desplegar el iPhone Duo, o pasar la app a segundo plano con el diálogo abierto: el diálogo sigue abierto y los cambios siguen sin guardar.
- CL-18: La app se cierra en segundo plano con el diálogo abierto: al volver se ve la nota con sus cambios, sin el diálogo (RF-42).
- CL-19: Cambios recuperados: no se conservan los pasos de deshacer anteriores al cierre.
- CL-20: Cambios recuperados con imágenes nuevas: las imágenes también se recuperan (RF-42).
- CL-21: Los cambios conservados no se pueden leer: la app se abre en "Mis notas" y la nota queda como en su última versión guardada.
- CL-22: Con cambios sin guardar, la nota se ve en "Mis notas", se busca y se exporta según su última versión guardada; una nota nueva sin guardar no aparece (RF-12).
- CL-23: iPad con dos ventanas: una nota ya abierta conserva el modo con el que se abrió aunque el ajuste cambie en la otra ventana (RF-9).

## Fuera de alcance
- Botón "Guardar" o diálogo de salida con el guardado automático activado.
- Cambiar la espera de 1 segundo del guardado automático o hacerla configurable.
- Guardar versiones anteriores de una nota o un historial de guardados.
- Recuperar cambios sin guardar tras un cierre inesperado con la app en pantalla o tras desinstalar la app.
- Recuperar el resto del estado de la app tras un cierre, como la posición de la lista.
- Conciliar cambios de la misma nota hechos a la vez en dos ventanas de iPad.
- Atajo de teclado para guardar.
- Avisar en "Mis notas" de qué notas tienen cambios sin guardar.
- Volver del editor con el gesto del sistema.
- Eliminar una nota existente al vaciarla.
- Hacer funcionar la fila "Ayuda y comentarios", que sigue atenuada.
- Sincronizar el ajuste entre dispositivos.

## Criterios de finalización
- Todos los RF con prueba en verde (unitarias y de UI), y RF-42 y RF-44 comprobados además en la demo, cerrando la app de verdad.
- Los casos límite tienen prueba, salvo los de iPad y los de plegar o girar, que se comprueban a mano si hay dispositivo.
- La app compila sin errores.
- El agente `architecture-reviewer` responde "Sin violaciones de arquitectura".
- Las specs que esta sustituye quedan anotadas.
- Demo manual en el simulador `iPhone Duo`, en ambos temas:
  - Con el ajuste activado, comprobar que el editor guarda igual que antes.
  - Desactivarlo, editar texto, formato, tareas, imágenes y color, y guardar con el botón.
  - Salir con cambios y probar "Guardar", "Descartar" y "Cancelar".
  - Vaciar una nota existente y volver.
  - Eliminar una nota con cambios sin guardar y tocar "Deshacer".
  - Pasar la app a segundo plano con cambios, forzar que iOS la cierre y volver.
  - Cerrar la app desde la multitarea con cambios y comprobar que se recuperan.
  - Cerrar y abrir la app: el ajuste se conserva.
  - Recorrer la fila, el botón y el diálogo con VoiceOver y con texto grande.

## Dudas abiertas
Ninguna. Decidido con el usuario el 2026-12-29: los cambios se recuperan siempre que la app se cierre en segundo plano, también si la cierra el usuario (RF-42, RF-44; al principio se iban a descartar en ese caso); a la papelera va la última versión guardada, salvo en una nota nunca guardada (RF-35, RF-36); no se puede guardar una nota vacía (RF-16, RF-25); el botón es el texto "Guardar" (RF-14).
