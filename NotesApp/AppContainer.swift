import Common
import Data
import Domain
import Foundation
import Presentation

/// Composition root: el único lugar donde se crean repositorios y casos de uso.
struct AppContainer {
    let observeNotes: ObserveNotesUseCase
    let seedSampleNotes: SeedSampleNotesUseCase
    let saveNote: SaveNoteUseCase
    let deleteNote: DeleteNoteUseCase
    let restoreNote: RestoreNoteUseCase
    let getDefaultNoteColor: GetDefaultNoteColorUseCase
    let setDefaultNoteColor: SetDefaultNoteColorUseCase
    /// Guarda las imágenes que se añaden a las notas (spec 010).
    let importNoteImage: ImportNoteImageUseCase
    /// Borra los archivos de una nota eliminada para siempre y los que no son de ninguna nota (spec 010, D-24).
    let deleteNoteImages: DeleteNoteImagesUseCase
    /// Una sola para toda la app: la limpieza se hace una vez por proceso, no por ventana.
    let imagePurge: NoteImagePurge
    /// Carga las imágenes para el editor y las tarjetas (spec 010, plan D-13).
    let noteImageLoader: NoteImageLoader
    /// Versión que muestra el pie de Ajustes (spec 005, RF-8).
    let appVersion: String

    /// Argumentos de lanzamiento que usan las pruebas de UI.
    enum LaunchArgument {
        /// Almacén en memoria y ajustes vacíos: siempre se siembran las notas de ejemplo.
        static let uiTesting = "-UITesting"
        /// Fuerza el error de carga (spec 001, RF-35 a RF-39).
        static let uiTestingLoadFailure = "-UITestingLoadFailure"
    }

    private static let uiTestingDefaultsSuite = "eduardoAlberto.NotesApp.UITesting"

    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppContainer {
        let isUITesting = arguments.contains(LaunchArgument.uiTesting)

        let noteRepository: any NoteRepository
        if arguments.contains(LaunchArgument.uiTestingLoadFailure) {
            noteRepository = DataAssembly.makeUnavailableNoteRepository()
        } else {
            do {
                let container = try DataAssembly.makeModelContainer(inMemory: isUITesting)
                noteRepository = DataAssembly.makeNoteRepository(container: container)
            } catch {
                // Sin almacenamiento la pantalla muestra el error de carga y "Reintentar" (RF-35).
                noteRepository = DataAssembly.makeUnavailableNoteRepository()
            }
        }

        let settingsRepository = DataAssembly.makeSettingsRepository(defaults: defaults(isUITesting: isUITesting))
        let dateProvider = SystemDateProvider()
        let imageRepository = DataAssembly.makeNoteImageRepository(directory: imageDirectory(isUITesting: isUITesting))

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
            importNoteImage: ImportNoteImageUseCase(repository: imageRepository),
            deleteNoteImages: DeleteNoteImagesUseCase(repository: imageRepository),
            imagePurge: NoteImagePurge(
                purgeUnusedNoteImages: PurgeUnusedNoteImagesUseCase(notes: noteRepository, images: imageRepository)),
            noteImageLoader: NoteImageLoader(loadData: LoadNoteImageDataUseCase(repository: imageRepository)),
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        )
    }

    /// En las pruebas de UI, una carpeta nueva en el directorio temporal: como el almacén en
    /// memoria, no comparte nada con la app real ni con otra ejecución. `nil` es la carpeta real.
    private static func imageDirectory(isUITesting: Bool) -> URL? {
        guard isUITesting else { return nil }
        return FileManager.default.temporaryDirectory
            .appending(path: "NoteImages-UITesting-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private static func defaults(isUITesting: Bool) -> UserDefaults {
        guard isUITesting, let defaults = UserDefaults(suiteName: uiTestingDefaultsSuite) else {
            return .standard
        }
        defaults.removePersistentDomain(forName: uiTestingDefaultsSuite)
        return defaults
    }
}
