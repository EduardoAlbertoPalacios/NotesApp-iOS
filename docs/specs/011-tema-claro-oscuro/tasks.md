# Tareas 011 — Elegir el tema claro u oscuro

**Estado:** aprobadas (2026-12-14).

Desglose del [plan 011](plan.md) (aprobado el 2026-12-14). Cada tarea es una unidad pequeña y verificable. Se hacen en orden, salvo las marcadas **[P]**, que pueden ir en paralelo con la anterior.

- **Responsable:** *yo* (agente principal), *test-writer* (pruebas, según `.claude/rules/forma-de-trabajar.md`), *test-runner*, *architecture-reviewer* o *tú*.
- **Hecho cuando:** el criterio que se comprueba antes de marcar la tarea. Si no se indica, basta con que el paquete compile.

## Decisiones tomadas

| Id | Pregunta | Decisión (2026-12-14) | Afecta |
|---|---|---|---|
| D-1 | Dónde vive el tema | Por `SettingsRepository` y casos de uso, no con `@AppStorage` (aprobado por el usuario) | T-02 a T-07 |
| D-4 | Tema inicial | `ResolveThemeModeUseCase(systemMode:)`: el guardado o, si no hay, el del dispositivo, que se guarda; un fallo al guardarlo se descarta (no lo eligió el usuario) | T-03, T-05, T-20 |
| D-5 | Persistencia | Primero en memoria (`Mutex`), después se avisa a los suscriptores y por último se persiste y se relee la clave | T-07 |
| D-7 | Aplicar el tema | `AppThemeRoot` con `.preferredColorScheme` en la raíz de cada ventana | T-10, T-21 |
| D-8 | Aviso de fallo | `saveError: SettingsSaveError?` sustituye a `isSaveErrorPresented` | T-12, T-14 |
| D-14, D-15 | Teclado y selectores | `keyboardAppearance` explícito en el editor y `overrideUserInterfaceStyle` en los selectores de imagen | T-17, T-18 |

---

## Paso 0 — Preparación

- [x] **T-00 · Rama** — *yo*
  `feat/011-theme-selection` creada desde `origin/main` (incluye el PR #10).
- [x] **T-01 · Documentos** — *yo* · depende de tu aprobación de estas tareas
  Commit `docs: add spec 011, plan and tasks` con `spec.md`, `plan.md` y `tasks.md`. Los cambios previos sin commit en `NotesApp/InfoPlist.xcstrings` y `Localizable.xcstrings` (formato de Xcode, ajenos a la spec) **no** entran en el commit.
  **Hecho cuando:** el commit solo contiene los tres documentos.

## Paso 1 — Domain (`feat(domain)`)

- [x] **T-02 · Modelo** — *yo* · RF-4 · D-2
  `public enum ThemeMode: String, CaseIterable, Sendable { case light, dark }` en `Domain/Settings/`.
- [x] **T-03 · Contrato** — *yo* · depende de T-02 · RF-23 a RF-29 · D-3
  `SettingsRepository`: `var themeMode: ThemeMode? { get }`, `func setThemeMode(_:) throws(AppError)` y `func themeModeUpdates() -> AsyncStream<ThemeMode>`. Documentar que el tema queda vigente en la sesión aunque falle la escritura, y que cada llamada a `themeModeUpdates()` crea un stream nuevo.
- [x] **T-04 · Casos de uso** — *yo* · depende de T-03 · D-4
  `ResolveThemeModeUseCase`, `GetThemeModeUseCase`, `SetThemeModeUseCase` y `ObserveThemeModeUseCase`, todos `public` con `init` público. El `try?` de `Resolve` lleva comentario con su justificación.
- [x] **T-05 · Fakes** [P] — *test-writer* · depende de T-03
  `FakeSettingsRepository` en `DomainTests/Support` y `PresentationTests/Support`: tema en memoria, opción para que la escritura falle sin perder el valor y stream de cambios.
- [x] **T-06 · Pruebas de Domain y cierre** — *test-writer* + *test-runner* · depende de T-04, T-05
  - Orden de `allCases`.
  - `Resolve`: con tema guardado lo devuelve sin escribir; sin tema, devuelve y guarda el del sistema (claro y oscuro); con fallo al guardar, devuelve el del sistema sin lanzar.
  - `Get`: el guardado; `.light` si no hay.
  - `Set`: guarda; propaga `AppError`.
  - `Observe`: emite el vigente y después cada cambio.

  **Hecho cuando:** `DomainTests` en verde y commit `feat(domain): add theme mode use cases`. Si `Data` o los fakes de `Presentation` no compilan, se adelantan los cambios mínimos de T-07.

## Paso 2 — Data (`feat(data)`)

- [x] **T-07 · Repositorio** — *yo* · depende de T-03 · RF-23, RF-28, RF-29 · D-5
  `SettingsKey.themeMode`. En `SettingsRepositoryImpl`: lectura (sesión primero, `rawValue` desconocido ⇒ `nil`), escritura con relectura y `AppError.storageUnavailable`, y suscriptores en `Mutex<[UUID: Continuation]>` que se quitan en `onTermination`.
- [x] **T-08 · Pruebas de Data y cierre** — *test-writer* + *test-runner* · depende de T-07
  Con un `UserDefaults(suiteName:)` propio por prueba:
  - Sin valor ⇒ `nil`. Escribir y leer. `rawValue` desconocido ⇒ `nil`.
  - El valor persiste en otra instancia con el mismo suite.
  - `themeModeUpdates()` emite cada tema fijado; dos suscriptores reciben el mismo; cancelar uno no corta al otro.

  **Hecho cuando:** `DataTests` en verde y commit `feat(data): store and observe theme mode`.

## Paso 3 — Presentation: tema de la app (`feat(presentation)`)

- [x] **T-09 · Nombres y esquema** — *yo* · RF-2, RF-4 · D-12
  `ThemeMode+Text.swift`: `localizedName` ("Claro", "Oscuro", claves ya existentes) y `colorScheme`.
- [x] **T-10 · Raíz con tema** — *yo* · depende de T-09 · RF-14 a RF-17 · D-7
  `Presentation/Theme/AppThemeViewModel.swift` (`@MainActor @Observable`, `private(set) var theme`, `func observe() async`) y `AppThemeRoot<Content: View>` (público), que aplica `.preferredColorScheme` y observa desde `.task`.
- [x] **T-11 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-10
  `AppThemeViewModel`: empieza con el tema inicial; cambia con cada emisión; volver a observar tras cancelar recibe cambios.
  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): apply app theme at the root`.

## Paso 4 — Presentation: Ajustes y hoja "Tema" (`feat(presentation)`)

- [x] **T-12 · Estado e intents** — *yo* · RF-3, RF-5, RF-9 a RF-13, RF-29, RF-30 · D-8, D-9
  `SettingsState`: `theme`, `isThemeSheetPresented` y `saveError: SettingsSaveError?` (sustituye a `isSaveErrorPresented`). `SettingsIntent`: `.themeRowTapped`, `.themeOptionTapped(ThemeMode)`, `.themeSheetDismissed`; `.saveErrorDismissed` limpia `saveError`.
- [x] **T-13 · ViewModel y Route** — *yo* · depende de T-12
  `SettingsViewModel` recibe `GetThemeModeUseCase`, `SetThemeModeUseCase` y `ObserveThemeModeUseCase`, más un método para observar los cambios del tema. Tocar una opción siempre cierra la hoja; con otro tema lo fija y lo guarda; si falla, `saveError = .theme`. El fallo del color pasa a `saveError = .defaultColor`. `SettingsRoute` recibe los casos de uso nuevos y observa desde su `.task`.
- [x] **T-14 · Fila, hoja y alerta** — *yo* · depende de T-13 · RF-1 a RF-8, RF-31 a RF-34 · D-10, D-11, D-13
  - Fila "Tema" habilitada, con el valor del estado; se quita `@Environment(\.colorScheme)`.
  - `ThemeSheet` sin estado, con asa, altura ajustada al contenido, rasgo `.isSelected` y zona táctil ≥ 44 pt.
  - Alerta con el texto según `saveError`. Clave nueva en `Localizable.xcstrings` (insertando solo esa): "No se pudo guardar el tema".
  - Identificadores: `settings.themeValue`, `settings.themeSheet`, `settings.themeOption.light`, `settings.themeOption.dark`.
- [x] **T-15 · Previews** [P] — *yo* · depende de T-14
  `SettingsScreen` en claro y oscuro: fila con cada tema, hoja abierta con cada opción elegida, alerta de fallo del tema y texto grande. `ThemeSheet` en ambos temas.
- [x] **T-16 · Pruebas y cierre** — *test-writer* + *test-runner* · depende de T-14
  - Carga el tema vigente; tocar la fila abre la hoja.
  - Otro tema: guarda, cierra la hoja y cambia `state.theme`.
  - Mismo tema: cierra la hoja sin guardar.
  - Cerrar sin elegir no cambia nada.
  - Fallo al guardar: el tema cambia igual, la hoja se cierra y `saveError == .theme`; cerrar la alerta lo limpia.
  - Fallo del color: `saveError == .defaultColor` (adaptar las pruebas existentes de la spec 005).
  - Un cambio que llega por el stream actualiza la fila.
  - Re-suscribirse a `effects()` sigue funcionando.

  **Hecho cuando:** `PresentationTests` en verde y commit `feat(presentation): add theme sheet to settings`.

## Paso 5 — Presentation: editor (`feat(presentation)`)

- [x] **T-17 · Teclado** — *yo* · RF-18 · D-14
  `FormattedTextView` y `TitleTextView` reciben `keyboardAppearance`, calculado en `NoteEditorScreen` con el `colorScheme` leído fuera del esquema claro forzado.
- [x] **T-18 · Selectores de imagen** [P] — *yo* · RF-19 · D-15
  `NotePhotoPicker` y `NoteCameraPicker` fijan `overrideUserInterfaceStyle` según el tema que reciben de `NoteEditorImagePresentation`.
- [x] **T-19 · Comprobación y cierre** — *test-runner* + *yo* · depende de T-17, T-18
  Las pruebas existentes del editor siguen en verde. En el simulador, con el tema "Oscuro" y una nota con color: si el menú de copiar y pegar sale claro, se aplica la alternativa de "Riesgos" del plan (estilo del tema en las vistas de texto con colores explícitos). Resultado: sale claro; la alternativa se descartó por contraste (ver "Riesgos" y la excepción de RF-20).
  **Hecho cuando:** commit `feat(presentation): follow app theme in editor keyboard and pickers`.

## Paso 6 — NotesApp (`feat(app)`)

- [x] **T-20 · Composición y tema inicial** — *yo* · RF-24 a RF-26 · D-6
  `AppContainer`: los cuatro casos de uso, la lectura de `UITraitCollection.current.userInterfaceStyle`, el argumento `-UITestingSystemTheme light|dark` e `initialThemeMode` resuelto antes de crear la ventana.
- [x] **T-21 · Raíz** — *yo* · depende de T-10, T-20
  `NotesAppApp`: `AppThemeRoot` envuelve el `NavigationStack`; `SettingsRoute` recibe los casos de uso del tema.
  **Hecho cuando:** la app compila, arranca con el tema correcto en el simulador y hay commit `feat(app): apply chosen theme`.

## Paso 7 — Pruebas de UI (`test(app)`)

- [x] **T-22 · `ThemeUITests`** — *test-writer* · depende de T-21
  - `-UITestingSystemTheme dark` ⇒ la fila muestra "Oscuro"; `light` ⇒ "Claro".
  - Tocar la fila abre la hoja con la opción vigente seleccionada.
  - Elegir "Oscuro": la hoja se cierra y la fila muestra "Oscuro".
  - Elegir la opción ya elegida: la hoja se cierra y la fila no cambia.
  - Cerrar la hoja deslizándola: la fila no cambia.
- [x] **T-23 · Regresión de Ajustes** — *test-writer* + *test-runner* · depende de T-22
  Adaptar las pruebas de UI de la spec 005 que esperaban la fila "Tema" atenuada. Ejecutar `NotesAppUITests` completo.
  **Hecho cuando:** todo en verde y commit `test(app): cover theme selection flows`.

## Paso 8 — Cierre

- [x] **T-24 · Revisión** — *test-runner* + *architecture-reviewer*
  **Hecho cuando:** todas las pruebas en verde y el revisor responde "Sin violaciones de arquitectura".
- [x] **T-25 · Demo manual** — *tú* (con *yo*)
  En el simulador de iPhone, según los criterios de finalización de la spec: instalación nueva con el dispositivo en claro y en oscuro, cambio desde el Centro de control, teclado en notas con y sin color, selector de fotos, cámara, menú de copiar y pegar, VoiceOver, texto grande, reinicio de la app, y comparación con la captura de Android y con la hoja de color del Figma. Anotar en la spec el resultado de la cámara (ver "Riesgos" del plan). iPad pendiente mientras no haya simulador. Resultado: hecha por el usuario el 2026-12-15, todo correcto.
- [x] **T-26 · `CLAUDE.md`, memoria y PR** — *yo*
  Proponer el cambio del ejemplo de `ThemeMode` con `@AppStorage` en `CLAUDE.md` (D-1). Actualizar `MEMORY.md` y abrir el PR hacia `main` con `/create-pr`.

## Cobertura de RF

| RF | Implementación | Prueba |
|---|---|---|
| RF-1, RF-2 | T-09, T-14 | T-15, T-22, T-23 |
| RF-3 a RF-5 | T-12, T-13, T-14 | T-16, T-22 |
| RF-6 a RF-8 | T-14 | T-15, T-22, T-25 |
| RF-9 a RF-13 | T-12, T-13, T-14 | T-16, T-22 |
| RF-14 a RF-17 | T-10, T-21 | T-11, T-25 |
| RF-18 a RF-20 | T-10, T-17, T-18, T-19 | T-25 |
| RF-21, RF-22 | Sin cambios (siguen el tema por T-10) | T-15, T-25 |
| RF-23 a RF-28 | T-04, T-07, T-20 | T-06, T-08, T-22, T-25 |
| RF-29, RF-30 | T-07, T-13, T-14 | T-06, T-16, T-15 |
| RF-31 a RF-34 | T-14 | T-15, T-22, T-25 |
