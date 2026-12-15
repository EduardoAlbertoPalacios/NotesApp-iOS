# Plan 011 — Elegir el tema claro u oscuro

**Estado:** aprobado (2026-12-14), incluida la D-1.

Implementa la [spec 011](spec.md) (aprobada el 2026-12-14). Sigue `CLAUDE.md` y `.claude/rules/`. Toca cuatro módulos (todos salvo `Common`): `Domain` (`ThemeMode` y sus casos de uso), `Data` (ajuste en `UserDefaults` y su observación), `Presentation` (raíz con tema, fila y hoja "Tema" en Ajustes, teclado del editor) y `NotesApp` (tema inicial y composición). **No hay cambio de esquema de SwiftData**: el tema no se guarda en el almacén de notas.

## Decisiones técnicas

| # | Tema | Decisión | Por qué |
|---|---|---|---|
| D-1 | Dónde vive el tema | Por `SettingsRepository` y casos de uso, como el color predeterminado (plan 005, D-5 y D-6), y **no** con `@AppStorage` en la raíz | `CLAUDE.md` pone `ThemeMode` con `@AppStorage` como ejemplo de ajuste visual, pero la spec le da reglas que `@AppStorage` no permite cumplir ni probar: avisar si no se puede guardar (RF-30), tratar un valor ilegible como ausente (RF-28) y fijar el modo del dispositivo como elección la primera vez (RF-25, RF-26). **Se aparta del ejemplo de `CLAUDE.md`; aprobado por el usuario el 2026-12-14.** Si se aprueba, se propone actualizar ese ejemplo en `CLAUDE.md` al cerrar la spec |
| D-2 | Modelo | `public enum ThemeMode: String, CaseIterable, Sendable { case light, dark }` en `Domain/Settings/`. El orden de `allCases` es el de RF-4 | Los `rawValue` (`"light"`, `"dark"`) son lo que se guarda; los nombres visibles viven en `Presentation` |
| D-3 | Repositorio | `SettingsRepository` gana `var themeMode: ThemeMode? { get }` (`nil` si no hay valor o no se puede leer), `func setThemeMode(_:) throws(AppError)` y `func themeModeUpdates() -> AsyncStream<ThemeMode>` (uno nuevo por llamada; emite cada tema fijado después de suscribirse) | Mismo patrón que `defaultNoteColor`. La observación hace falta porque el tema se elige en Ajustes y lo aplica la raíz, y porque con dos ventanas en iPad las dos deben cambiar (caso límite de la spec) |
| D-4 | Casos de uso | `ResolveThemeModeUseCase(systemMode:)`: devuelve el guardado o, si no hay, guarda `systemMode` y lo devuelve (RF-25 a RF-28). `GetThemeModeUseCase()`: el vigente, síncrono (`ThemeMode.light` solo si nunca se resolvió, lo que no pasa tras el arranque). `SetThemeModeUseCase(_:) throws(AppError)`. `ObserveThemeModeUseCase()`: `AsyncStream` que emite el vigente y después cada cambio | La regla del tema inicial es de negocio y queda en `Domain`, probada con un fake. En `Resolve`, un fallo al guardar el tema inicial se descarta con `try?` justificado en comentario: no lo eligió el usuario (RF-30 habla del tema elegido) y sigue vigente en memoria (D-5) |
| D-5 | `Data` | `SettingsKey.themeMode`. `SettingsRepositoryImpl` guarda el `rawValue` en `UserDefaults`; uno desconocido se lee como `nil`. Al escribir: primero en memoria (`Mutex<ThemeMode?>`), después avisa a los suscriptores y por último persiste y relee la clave; si no coincide, lanza `AppError.storageUnavailable`. Los suscriptores se guardan en un `Mutex<[UUID: AsyncStream<ThemeMode>.Continuation]>` y se quitan en `onTermination` | RF-29: el tema queda aplicado aunque falle el guardado, porque se publica antes de persistir. Igual que D-6 del plan 005, sin `@unchecked Sendable` |
| D-6 | Modo del dispositivo al arrancar | `AppContainer.make` lee `UITraitCollection.current.userInterfaceStyle` (`.dark` ⇒ `.dark`; cualquier otro ⇒ `.light`) antes de crear ninguna ventana y llama a `ResolveThemeModeUseCase`. El resultado (`initialThemeMode`) se pasa a la raíz. Con `-UITesting`, el argumento `-UITestingSystemTheme light\|dark` sustituye esa lectura | RF-24 (tema correcto desde la primera pantalla, sin parpadeo) y RF-25. `UIKit` solo se usa en el target de la app. XCUITest no puede cambiar el modo del simulador, así que el argumento permite probar RF-25 en los dos sentidos |
| D-7 | Aplicar el tema | Vista pública `AppThemeRoot<Content: View>` en `Presentation/Theme/`, con un `AppThemeViewModel` (`@MainActor @Observable`, `private(set) var theme: ThemeMode`, `func observe() async`). La raíz envuelve el `NavigationStack` y aplica `.preferredColorScheme(theme.colorScheme)`; el `.task` consume `ObserveThemeModeUseCase` | `.preferredColorScheme` en la raíz fija el estilo de la ventana entera: pantallas, hojas, alertas, menús y controladores de UIKit presentados desde ella (RF-14 a RF-20). Cada ventana tiene su propia raíz y su propio stream, así que en iPad las dos cambian. Ningún tipo de `Presentation` lee `UserDefaults` |
| D-8 | Estado de Ajustes | `SettingsState` gana `theme: ThemeMode` e `isThemeSheetPresented: Bool`. `isSaveErrorPresented: Bool` pasa a `saveError: SettingsSaveError?` (`.defaultColor`, `.theme`), y la alerta muestra el texto de cada caso | RF-30 pide un aviso con otro texto. Es el único cambio en código de la spec 005, y es necesario para no tener dos alertas |
| D-9 | Intents y lógica | `SettingsIntent` gana `.themeRowTapped`, `.themeOptionTapped(ThemeMode)` y `.themeSheetDismissed`. Tocar una opción **siempre** cierra la hoja (RF-10); con el mismo tema no hace nada más (RF-11); con otro, fija `state.theme` y llama a `SetThemeModeUseCase`; si lanza, `state.saveError = .theme` (RF-29, RF-30). El ViewModel recibe `GetThemeModeUseCase`, `SetThemeModeUseCase` y `ObserveThemeModeUseCase`; `SettingsRoute` observa desde su `.task` para que la fila siga al tema aunque cambie en otra ventana | La hoja abierta o cerrada es estado de pantalla y se prueba en el ViewModel (RF-3, RF-5, RF-10 a RF-13) |
| D-10 | Hoja "Tema" | Vista sin estado `ThemeSheet` en `Presentation/Settings/`, presentada con `.sheet(isPresented:)` ligado a `isThemeSheetPresented`. Asa visible, altura ajustada al contenido, título "Tema" y una fila `Button` por opción: nombre a la izquierda y `checkmark` a la derecha en la elegida; la elegida en `Palette.swatchSelectedLabel` (el color de la etiqueta elegida de la hoja de color y del valor de la fila; `Palette.accent` es un pastel que no se lee como texto sobre el fondo de la hoja, cambio del 2026-12-14), la otra en `Palette.textPrimary`. Mismo fondo y tipografía que `NoteColorSheet` | Estructura de la captura de Android y colores de la hoja de color del Figma (40:1115, 4:1710), según los RNF de apariencia. Cerrar deslizando o tocando fuera envía `.themeSheetDismissed` (RF-12) |
| D-11 | Fila "Tema" | Deja de ser `disabledRow`: `Button` que envía `.themeRowTapped`, con el valor `state.theme.localizedName` en el color de acento (como hoy). Un solo elemento para VoiceOver con título, descripción y valor. `SettingsScreen` deja de leer `@Environment(\.colorScheme)` | RF-1, RF-2, RF-31. El valor sale del estado, no del entorno |
| D-12 | Nombres | `ThemeMode+Text.swift` en `Presentation` con `localizedName` ("Claro", "Oscuro") y `colorScheme` (`ColorScheme`). Las claves "Claro", "Oscuro" y "Tema" ya existen en `Localizable.xcstrings`; solo se añade "No se pudo guardar el tema" | Insertar solo las claves nuevas (ver `MEMORY.md`) |
| D-13 | Accesibilidad de la hoja | Cada opción lleva su nombre como etiqueta y el rasgo `.isSelected` si está elegida. La fila tiene al menos 44 pt de alto. Los textos usan estilos de Dynamic Type | RF-32 a RF-34 y el RNF de zona táctil |
| D-14 | Teclado en el editor | `FormattedTextView` y `TitleTextView` reciben `keyboardAppearance` (`.dark` o `.light`) a partir del `colorScheme` que lee `NoteEditorScreen` **fuera** del esquema claro forzado de las notas con color | Una nota con color dibuja su contenido con el esquema claro (plan 005, D-19). Sin esto, en tema oscuro el teclado de esas notas saldría claro y no cumpliría RF-18 |
| D-15 | Selector de fotos y cámara | `NotePhotoPicker` y `NoteCameraPicker` fijan `overrideUserInterfaceStyle` del controlador según el tema, que reciben de `NoteEditorImagePresentation` | Se presentan desde la ventana y deberían heredar el estilo (D-7), pero `PHPickerViewController` muestra su contenido en otro proceso. Fijarlo explícitamente evita depender de esa herencia (RF-19) |

### Propuestas para lo que la spec deja abierto

| Tema | Propuesta |
|---|---|
| Aviso de fallo (RF-30) | La misma alerta del sistema con "Aceptar" que el color predeterminado (plan 005), con el texto "No se pudo guardar el tema". Aparece en "Ajustes" en cuanto se cierra la hoja |
| Animación del cambio | La que aplica el sistema al cambiar `preferredColorScheme`, sin animación propia |
| Identificadores de UI | `settings.themeValue`, `settings.themeSheet`, `settings.themeOption.light` y `settings.themeOption.dark` |

## Pasos

Cada paso termina con el agente `test-writer` (pruebas), el agente `test-runner` (todo en verde) y un commit.

### Paso 0 — Rama
- Hecho: `feat/011-theme-selection` creada desde `origin/main` (con el PR #10 fusionado).
- La spec y el plan se commitean al aprobar las tareas (`docs: add spec 011 and plan`).

### Paso 1 — Domain (`feat(domain)`)
- `ThemeMode` (D-2).
- `SettingsRepository`: `themeMode`, `setThemeMode(_:)` y `themeModeUpdates()` (D-3).
- `ResolveThemeModeUseCase`, `GetThemeModeUseCase`, `SetThemeModeUseCase` y `ObserveThemeModeUseCase` (D-4).
- Actualizar `FakeSettingsRepository` en `DomainTests/Support` y `PresentationTests/Support`: tema guardado, opción para que falle la escritura y stream de cambios.
- Pruebas:
  - `ThemeMode.allCases` en el orden de RF-4.
  - `Resolve`: con tema guardado devuelve ese y no escribe; sin tema, devuelve y guarda el del sistema (claro y oscuro); con fallo al guardar, devuelve el del sistema sin lanzar.
  - `Set`: guarda y propaga `AppError`.
  - `Observe`: emite el vigente y después cada cambio.

### Paso 2 — Data (`feat(data)`)
- `SettingsKey.themeMode` y la lectura, escritura y observación en `SettingsRepositoryImpl` (D-5).
- Pruebas con un `UserDefaults(suiteName:)` propio por prueba:
  - Sin valor ⇒ `nil`. Escribir y leer. Un `rawValue` desconocido ⇒ `nil`.
  - El valor persiste en otra instancia con el mismo suite.
  - `themeModeUpdates()` emite cada tema fijado; dos suscriptores reciben el mismo; cancelar uno no corta al otro.

### Paso 3 — Presentation: tema de la app (`feat(presentation)`)
- `ThemeMode+Text` (D-12).
- `AppThemeViewModel` y `AppThemeRoot` en `Presentation/Theme/` (D-7).
- Pruebas del ViewModel: empieza con el tema inicial; cambia con cada emisión; re-observar tras cancelar vuelve a recibir cambios.

### Paso 4 — Presentation: Ajustes y hoja "Tema" (`feat(presentation)`)
- `SettingsState`, `SettingsIntent`, `SettingsSaveError` y `SettingsViewModel` (D-8, D-9). `SettingsRoute` recibe los tres casos de uso nuevos y observa el tema.
- Fila "Tema" (D-11) y `ThemeSheet` (D-10, D-13). Alerta con el texto según `saveError`.
- Texto nuevo en `Localizable.xcstrings`: "No se pudo guardar el tema".
- `#Preview` de `SettingsScreen` en claro y oscuro: fila con cada tema, hoja abierta con cada opción elegida, alerta de fallo del tema y texto grande. `#Preview` de `ThemeSheet` en ambos temas.
- Pruebas del ViewModel:
  - Carga el tema vigente.
  - Tocar la fila abre la hoja.
  - Elegir otro tema lo guarda, cierra la hoja y cambia `state.theme`.
  - Elegir el mismo tema cierra la hoja sin guardar.
  - Cerrar la hoja sin elegir no cambia nada.
  - Si guardar falla: el tema cambia igual, la hoja se cierra y `saveError == .theme`; cerrar la alerta la quita.
  - El fallo del color predeterminado sigue dando `saveError == .defaultColor` (las pruebas existentes de la spec 005 se adaptan al cambio de D-8).
  - Un cambio que llega por el stream actualiza la fila.

### Paso 5 — Presentation: editor (`feat(presentation)`)
- `keyboardAppearance` en las dos vistas de texto (D-14).
- `overrideUserInterfaceStyle` en los selectores de imagen (D-15).
- Sin pruebas unitarias nuevas (no hay lógica en el ViewModel): se cubre con la demo manual.

### Paso 6 — NotesApp (`feat(app)`)
- `AppContainer`: los cuatro casos de uso, la lectura del modo del dispositivo, `-UITestingSystemTheme` e `initialThemeMode` (D-6).
- `NotesAppApp`: `AppThemeRoot` envuelve el `NavigationStack`. `SettingsRoute` recibe los casos de uso del tema.

### Paso 7 — Pruebas de UI (`test(app)`)
`ThemeUITests` en `NotesAppUITests`:
- Con `-UITestingSystemTheme dark`, la fila "Tema" muestra "Oscuro"; con `light`, "Claro" (RF-25).
- Tocar la fila abre la hoja con la opción vigente seleccionada (RF-3 a RF-5).
- Elegir "Oscuro": la hoja se cierra y la fila muestra "Oscuro" (RF-9, RF-10, RF-13).
- Elegir la opción ya elegida: la hoja se cierra y la fila no cambia (RF-11).
- Cerrar la hoja deslizándola: la fila no cambia (RF-12).
- Las pruebas existentes de Ajustes (spec 005) se ejecutan para comprobar que la fila "Tema" ya no está atenuada y que el resto no cambió.

### Paso 8 — Cierre
- `test-runner` con todo en verde y `architecture-reviewer` sin violaciones.
- Demo manual en iPhone según los criterios de finalización: dispositivo en claro y en oscuro, cambio desde el Centro de control, teclado en una nota con y sin color, selector de fotos, cámara, menú de copiar y pegar, VoiceOver y texto grande, reinicio de la app y comparación con la captura de Android y con la hoja de color del Figma.
- Actualizar `MEMORY.md` y abrir el PR con `/create-pr`.

## Trazabilidad RF → prueba

| RF | Dónde se prueba |
|---|---|
| RF-1, RF-2 | Preview + UI (fila habilitada y valor) |
| RF-3 a RF-5 | Unitaria del ViewModel de Ajustes + UI |
| RF-6 a RF-8 | Preview de `ThemeSheet` + UI (rasgo seleccionado) + demo manual |
| RF-9 a RF-13 | Unitarias del ViewModel de Ajustes + UI |
| RF-14 a RF-17 | Unitaria de `AppThemeViewModel` + demo manual (Centro de control) |
| RF-18 a RF-20 | Demo manual (teclado, fotos, cámara, menú de edición) |
| RF-21, RF-22 | Previews de tarjeta y editor en ambos temas + demo manual |
| RF-23 a RF-28 | Unitarias de los casos de uso y de `SettingsRepositoryImpl` + UI (`-UITestingSystemTheme`) + demo manual (reinicio) |
| RF-29, RF-30 | Unitaria del ViewModel de Ajustes con un fake que falla + preview de la alerta |
| RF-31 a RF-34 | Previews (texto grande) + UI (rasgo seleccionado) + demo manual con VoiceOver |

## Riesgos y pendientes
- **Menú de compartir (RF-19):** el botón "Compartir" del editor todavía no tiene función (spec 002), así que no hay menú de compartir que comprobar. Hereda el tema por D-7 cuando exista.
- **Cámara (RF-19):** la interfaz de la cámara del sistema es siempre oscura, con cualquier modo del dispositivo. Si en la demo sigue oscura con el tema "Claro", hay que aceptarlo como límite del sistema y anotarlo en la spec.
- **Menú de copiar y pegar en notas con color (RF-20):** el contenido de esas notas se dibuja con el esquema claro (plan 005, D-19). Si en tema oscuro el menú sale claro, en el paso 5 se pasa a fijar el estilo del tema en las vistas de texto (`overrideUserInterfaceStyle`), con sus colores de texto y cursor puestos de forma explícita, como ya hace `NoteEditorColors`. **Resultado (2026-12-15):** sale claro; la alternativa se probó y se descartó. El menú es translúcido y en oscuro, sobre el pastel, su texto blanco queda con un contraste de 1,9 a 2,0 (claro: en torno a 12). Se deja claro en las notas con color: excepción en RF-20.
- **Modo del dispositivo al arrancar (D-6):** `UITraitCollection.current` antes de crear la ventana debería dar el modo del sistema; se comprueba en la demo con la app recién instalada en claro y en oscuro.
- **Fallo de `UserDefaults` difícil de provocar:** como en el plan 005, el camino de error solo se prueba con fakes.
- **iPad:** sigue sin simulador; las dos ventanas y el giro quedan sin prueba.
