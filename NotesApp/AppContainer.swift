import Common
import Data
import Domain
import Foundation
import Presentation
import UIKit

/// Composition root: el único lugar donde se crean repositorios y casos de uso.
struct AppContainer {
    let observeNotes: ObserveNotesUseCase
    let seedSampleNotes: SeedSampleNotesUseCase
    let saveNote: SaveNoteUseCase
    let deleteNote: DeleteNoteUseCase
    let restoreNote: RestoreNoteUseCase
    let getDefaultNoteColor: GetDefaultNoteColorUseCase
    let setDefaultNoteColor: SetDefaultNoteColorUseCase
    /// Decide si cada nota que se abre se guarda sola (spec 016).
    let getAutosave: GetAutosaveUseCase
    let setAutosave: SetAutosaveUseCase
    let observeAutosave: ObserveAutosaveUseCase
    let keepNoteDraft: KeepNoteDraftUseCase
    let discardNoteDraft: DiscardNoteDraftUseCase
    /// Recupera los cambios sin guardar al abrir la app. Una sola, como `imagePurge` (spec 016, plan D-13).
    let draftRecovery: NoteDraftRecovery
    /// Guarda las imágenes que se añaden a las notas (spec 010).
    let importNoteImage: ImportNoteImageUseCase
    /// Borra los archivos que no son de ninguna nota (spec 010, D-24). Una sola para toda la app: la limpieza se hace una vez por proceso, no por ventana.
    let imagePurge: NoteImagePurge
    /// Carga las imágenes para el editor y las tarjetas (spec 010, plan D-13).
    let noteImageLoader: NoteImageLoader
    /// Lee los bytes originales de las imágenes que se comparten (spec 013, plan D-12).
    let loadNoteImageData: LoadNoteImageDataUseCase
    /// Preguntas frecuentes de "Ayuda y comentarios" (spec 017).
    let getHelpQuestions: GetHelpQuestionsUseCase
    /// Versión que muestra el pie de Ajustes (spec 005, RF-8).
    let appVersion: String
    /// Tema con el que arranca la app, resuelto antes de crear ninguna ventana (spec 011, RF-24, plan D-6).
    let initialThemeMode: ThemeMode
    let getThemeMode: GetThemeModeUseCase
    let setThemeMode: SetThemeModeUseCase
    let observeThemeMode: ObserveThemeModeUseCase
    /// Vista de "Mis notas", compartida por la pantalla y por Ajustes (spec 012).
    let getNotesViewMode: GetNotesViewModeUseCase
    let setNotesViewMode: SetNotesViewModeUseCase
    let observeNotesViewMode: ObserveNotesViewModeUseCase
    /// Papelera, compartida por su pantalla y por Ajustes (spec 014).
    let observeTrash: ObserveTrashUseCase
    let deleteTrashedNotes: DeleteTrashedNotesUseCase
    let getTrashRetention: GetTrashRetentionUseCase
    let setTrashRetention: SetTrashRetentionUseCase
    /// Borra las notas vencidas. Una sola para toda la app, como `imagePurge` (spec 014, plan D-26).
    let trashPurge: NoteTrashPurge

    /// Preparan y borran los archivos de "Exportar notas" (spec 015).
    let prepareNoteExport: PrepareNoteExportUseCase
    let discardNoteExport: DiscardNoteExportUseCase

    /// Argumentos de lanzamiento que usan las pruebas de UI.
    enum LaunchArgument {
        /// Almacén en memoria y ajustes vacíos: siempre se siembran las notas de ejemplo.
        static let uiTesting = "-UITesting"
        /// Fuerza el error de carga (spec 001, RF-35 a RF-39).
        static let uiTestingLoadFailure = "-UITestingLoadFailure"
        /// Seguido de `light` o `dark`: simula el modo del dispositivo al arrancar (spec 011, RF-25),
        /// porque XCUITest no puede cambiar el del simulador.
        static let uiTestingSystemTheme = "-UITestingSystemTheme"
        /// Con `-UITesting`: la papelera empieza con una nota vencida, una que vence mañana y una
        /// reciente (spec 014, plan D-27).
        static let uiTestingTrash = "-UITestingTrash"
        /// Con `-UITesting`: arranca con el guardado automático desactivado (spec 016).
        static let uiTestingManualSave = "-UITestingManualSave"
        /// Con `-UITesting`: arranca con los cambios sin guardar de una nota nueva (spec 016).
        static let uiTestingRecoveredDraft = "-UITestingRecoveredDraft"
    }

    private static let uiTestingDefaultsSuite = "eduardoAlberto.NotesApp.UITesting"

    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppContainer {
        let isUITesting = arguments.contains(LaunchArgument.uiTesting)

        let noteRepository: any NoteRepository
        if arguments.contains(LaunchArgument.uiTestingLoadFailure) {
            noteRepository = DataAssembly.makeUnavailableNoteRepository()
        } else {
            do {
                let container = try DataAssembly.makeModelContainer(
                    inMemory: isUITesting,
                    trashedNotes: arguments.contains(LaunchArgument.uiTestingTrash) ? uiTestingTrashedNotes() : []
                )
                noteRepository = DataAssembly.makeNoteRepository(container: container)
            } catch {
                // Sin almacenamiento la pantalla muestra el error de carga y "Reintentar" (RF-35).
                noteRepository = DataAssembly.makeUnavailableNoteRepository()
            }
        }

        let settingsRepository = DataAssembly.makeSettingsRepository(defaults: defaults(isUITesting: isUITesting))
        if isUITesting, arguments.contains(LaunchArgument.uiTestingManualSave) {
            // `try?` justificado: solo en pruebas de UI, y aunque no se guarde queda vigente en la sesión.
            try? settingsRepository.setAutosaveEnabled(false)
        }
        let dateProvider = SystemDateProvider()
        let imageRepository = DataAssembly.makeNoteImageRepository(directory: imageDirectory(isUITesting: isUITesting))
        let draftRepository = draftRepository(
            isUITesting: isUITesting, hasDraft: arguments.contains(LaunchArgument.uiTestingRecoveredDraft))
        let noteExporter = DataAssembly.makeNoteExporter(images: imageRepository)
        let initialThemeMode = ResolveThemeModeUseCase(settings: settingsRepository)(
            systemMode: systemThemeMode(arguments: arguments, isUITesting: isUITesting))

        return AppContainer(
            observeNotes: ObserveNotesUseCase(repository: noteRepository),
            seedSampleNotes: SeedSampleNotesUseCase(
                notes: noteRepository,
                settings: settingsRepository,
                dateProvider: dateProvider
            ),
            // Mismo repositorio que la lista: con `-UITestingLoadFailure` también fallan los guardados (spec 002, RF-38).
            saveNote: SaveNoteUseCase(repository: noteRepository, dateProvider: dateProvider),
            deleteNote: DeleteNoteUseCase(repository: noteRepository, dateProvider: dateProvider),
            restoreNote: RestoreNoteUseCase(repository: noteRepository),
            // Mismo repositorio de ajustes: el color fijado en Ajustes es el que usa el editor (spec 005, RF-50).
            getDefaultNoteColor: GetDefaultNoteColorUseCase(settings: settingsRepository),
            setDefaultNoteColor: SetDefaultNoteColorUseCase(settings: settingsRepository),
            getAutosave: GetAutosaveUseCase(settings: settingsRepository),
            setAutosave: SetAutosaveUseCase(settings: settingsRepository),
            observeAutosave: ObserveAutosaveUseCase(settings: settingsRepository),
            keepNoteDraft: KeepNoteDraftUseCase(drafts: draftRepository),
            discardNoteDraft: DiscardNoteDraftUseCase(drafts: draftRepository),
            draftRecovery: NoteDraftRecovery(
                recoverNoteDraft: RecoverNoteDraftUseCase(drafts: draftRepository, notes: noteRepository)),
            importNoteImage: ImportNoteImageUseCase(repository: imageRepository),
            imagePurge: NoteImagePurge(
                purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase(
                    notes: noteRepository, images: imageRepository, drafts: draftRepository)),
            noteImageLoader: NoteImageLoader(loadData: LoadNoteImageDataUseCase(repository: imageRepository)),
            loadNoteImageData: LoadNoteImageDataUseCase(repository: imageRepository),
            getHelpQuestions: GetHelpQuestionsUseCase(repository: DataAssembly.makeHelpRepository()),
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            // Mismo repositorio de ajustes: el tema elegido en Ajustes es el que aplica cada ventana (spec 011).
            initialThemeMode: initialThemeMode,
            getThemeMode: GetThemeModeUseCase(settings: settingsRepository),
            setThemeMode: SetThemeModeUseCase(settings: settingsRepository),
            observeThemeMode: ObserveThemeModeUseCase(settings: settingsRepository),
            // Mismo repositorio de ajustes: "Mis notas" y Ajustes muestran siempre la misma vista (spec 012, RF-14).
            getNotesViewMode: GetNotesViewModeUseCase(settings: settingsRepository),
            setNotesViewMode: SetNotesViewModeUseCase(settings: settingsRepository),
            observeNotesViewMode: ObserveNotesViewModeUseCase(settings: settingsRepository),
            observeTrash: ObserveTrashUseCase(repository: noteRepository),
            deleteTrashedNotes: DeleteTrashedNotesUseCase(notes: noteRepository, images: imageRepository),
            getTrashRetention: GetTrashRetentionUseCase(settings: settingsRepository),
            setTrashRetention: SetTrashRetentionUseCase(settings: settingsRepository),
            trashPurge: NoteTrashPurge(
                purgeExpiredNotes: PurgeExpiredNotesUseCase(
                    notes: noteRepository,
                    images: imageRepository,
                    settings: settingsRepository,
                    dateProvider: dateProvider
                )),
            // Uno solo para los dos: el que prepara los archivos es el que sabe borrarlos (spec 015, plan D-17).
            prepareNoteExport: PrepareNoteExportUseCase(exporter: noteExporter),
            discardNoteExport: DiscardNoteExportUseCase(exporter: noteExporter)
        )
    }

    /// Modo claro u oscuro del dispositivo al arrancar (spec 011, RF-25). Se lee antes de crear la
    /// ventana, cuando aún no hay tema aplicado. En pruebas de UI lo fija `-UITestingSystemTheme`.
    private static func systemThemeMode(arguments: [String], isUITesting: Bool) -> ThemeMode {
        if isUITesting,
            let index = arguments.firstIndex(of: LaunchArgument.uiTestingSystemTheme),
            arguments.indices.contains(index + 1),
            let mode = ThemeMode(rawValue: arguments[index + 1])
        {
            return mode
        }
        return UITraitCollection.current.userInterfaceStyle == .dark ? .dark : .light
    }

    /// Con el plazo por defecto de 30 días. `sequence` alto: no choca con el de las notas de ejemplo.
    private static func uiTestingTrashedNotes(now: Date = Date()) -> [TrashedNote] {
        [(title: "Vencida", days: 40), (title: "Vence mañana", days: 29), (title: "Reciente", days: 0)]
            .enumerated()
            .map { index, entry in
                let date = Calendar.current.date(byAdding: .day, value: -entry.days, to: now) ?? now
                return TrashedNote(
                    note: Note(
                        title: entry.title, blocks: [.text("Texto de la nota")], color: .aqua,
                        updatedAt: date, sequence: 100 + index),
                    deletedAt: date
                )
            }
    }

    /// En las pruebas de UI, una carpeta nueva en el directorio temporal: como el almacén en
    /// memoria, no comparte nada con la app real ni con otra ejecución. `nil` es la carpeta real.
    private static func imageDirectory(isUITesting: Bool) -> URL? {
        guard isUITesting else { return nil }
        return FileManager.default.temporaryDirectory
            .appending(path: "NoteImages-UITesting-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private static func draftRepository(isUITesting: Bool, hasDraft: Bool) -> any NoteDraftRepository {
        guard isUITesting else { return DataAssembly.makeNoteDraftRepository() }
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "NoteDrafts-UITesting-\(UUID().uuidString)", directoryHint: .isDirectory)
        let draft = NoteDraft(
            isNew: true, title: "Borrador recuperado", blocks: [.text("Texto sin guardar")], color: .aqua)
        return DataAssembly.makeNoteDraftRepository(directory: directory, initialDrafts: hasDraft ? [draft] : [])
    }

    private static func defaults(isUITesting: Bool) -> UserDefaults {
        guard isUITesting, let defaults = UserDefaults(suiteName: uiTestingDefaultsSuite) else {
            return .standard
        }
        defaults.removePersistentDomain(forName: uiTestingDefaultsSuite)
        return defaults
    }
}
