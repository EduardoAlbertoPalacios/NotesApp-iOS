import Common
import Domain
import Foundation
import SwiftData

/// Punto único de ensamblado de `Data`, usado por `AppContainer`.
public enum DataAssembly {
    /// - Parameter trashedNotes: notas con las que empieza la papelera, solo en un almacén en memoria:
    ///   las pruebas de UI no pueden cambiar la fecha del dispositivo (spec 014, plan D-27).
    public static func makeModelContainer(
        inMemory: Bool = false, trashedNotes: [TrashedNote] = []
    ) throws(AppError) -> ModelContainer {
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: NotesSchemaV3.self),
                migrationPlan: NotesMigrationPlan.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
            )
            if inMemory, !trashedNotes.isEmpty {
                let context = ModelContext(container)
                for trashed in trashedNotes {
                    let entity = try trashed.note.toEntity()
                    entity.deletedAt = trashed.deletedAt
                    context.insert(entity)
                }
                try context.save()
            }
            return container
        } catch {
            // Límite con SwiftData: el init lanza `any Error`; se traduce a AppError.
            throw .storageUnavailable
        }
    }

    public static func makeNoteRepository(container: ModelContainer) -> any NoteRepository {
        NoteRepositoryImpl(dataSource: NoteLocalDataSource(modelContainer: container))
    }

    /// Para cuando `makeModelContainer` falla, o para forzar el error de carga en pruebas de UI.
    public static func makeUnavailableNoteRepository() -> any NoteRepository {
        UnavailableNoteRepository()
    }

    public static func makeSettingsRepository(defaults: UserDefaults) -> any SettingsRepository {
        SettingsRepositoryImpl(defaults: defaults)
    }

    /// Las preguntas frecuentes de "Ayuda y comentarios" (spec 017, plan D-2).
    public static func makeHelpRepository() -> any HelpRepository {
        HelpRepositoryImpl()
    }

    /// Las imágenes de las notas, un archivo por imagen (spec 010, plan D-8, D-11). Con `nil` se
    /// guardan en `Application Support/NoteImages`; pruebas y `-UITesting` pasan un directorio temporal.
    public static func makeNoteImageRepository(directory: URL? = nil) -> any NoteImageRepository {
        NoteImageFileStore(directory: directory ?? applicationSupportDirectory("NoteImages"))
    }

    /// Los cambios sin guardar que se recuperan si la app se cierra (spec 016, plan D-9). Con `nil` se
    /// guardan en `Application Support/NoteDrafts`; pruebas y `-UITesting` pasan un directorio temporal.
    /// - Parameter initialDrafts: borradores con los que empieza, solo para pruebas de UI.
    public static func makeNoteDraftRepository(
        directory: URL? = nil, initialDrafts: [NoteDraft] = [],
        dateProvider: any DateProvider = SystemDateProvider()
    ) -> any NoteDraftRepository {
        NoteDraftFileStore(
            directory: directory ?? applicationSupportDirectory("NoteDrafts"), initialDrafts: initialDrafts,
            dateProvider: dateProvider)
    }

    /// Genera los PDF y el .zip de "Exportar notas" (spec 015). Una sola para toda la app. Con `nil` usa
    /// el directorio temporal; las pruebas pasan uno propio.
    public static func makeNoteExporter(
        images: any NoteImageRepository, directory: URL? = nil
    ) -> any NoteExporter {
        NoteExportFileStore(
            directory: directory
                ?? FileManager.default.temporaryDirectory.appending(path: "NoteExports", directoryHint: .isDirectory),
            images: images
        )
    }

    private static func applicationSupportDirectory(_ name: String) -> URL {
        let fileManager = FileManager.default
        // En iOS, Application Support siempre existe en el contenedor de la app. Si aun así no se
        // pudiera resolver, se usa el directorio temporal: los archivos se podrían perder, pero la
        // app sigue funcionando en vez de fallar al arrancar.
        let base =
            fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return base.appending(path: name, directoryHint: .isDirectory)
    }
}
