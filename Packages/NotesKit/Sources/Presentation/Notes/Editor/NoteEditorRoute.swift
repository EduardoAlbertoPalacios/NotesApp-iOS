import Common
import Domain
import SwiftUI

/// Editor de notas (spec 002). Es lo único público de la feature.
public struct NoteEditorRoute: View {
    @State private var viewModel: NoteEditorViewModel
    /// Puente con los gestos y atajos de deshacer del sistema (spec 008, plan D-9). Vive lo mismo
    /// que el ViewModel: con el editor abierto.
    @State private var undoManager = NoteEditorUndoManager()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    private let onDeleted: @MainActor (Note) -> Void

    /// - Parameter getDefaultNoteColor: color con el que empieza una nota nueva (spec 005).
    /// - Parameter getAutosave: si la nota se guarda sola o cuando lo pide el usuario (spec 016).
    /// - Parameter keepDraft: conserva los cambios sin guardar por si la app se cierra (spec 016).
    /// - Parameter discardDraft: borra los cambios conservados.
    /// - Parameter importImage: guarda las imágenes que se añaden al contenido (spec 010).
    /// - Parameter loadImageData: lee las imágenes que se comparten (spec 013).
    /// - Parameter onDeleted: recibe la copia de la nota eliminada, para ofrecer "Deshacer" en "Mis notas" (spec 003).
    public init(
        destination: NoteEditorTarget,
        saveNote: SaveNoteUseCase,
        deleteNote: DeleteNoteUseCase,
        getDefaultNoteColor: GetDefaultNoteColorUseCase,
        getAutosave: GetAutosaveUseCase,
        keepDraft: KeepNoteDraftUseCase,
        discardDraft: DiscardNoteDraftUseCase,
        importImage: ImportNoteImageUseCase,
        loadImageData: LoadNoteImageDataUseCase,
        onDeleted: @escaping @MainActor (Note) -> Void,
        clock: any Clock<Duration> = ContinuousClock(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        _viewModel = State(
            initialValue: NoteEditorViewModel(
                destination: destination,
                saveNote: saveNote,
                deleteNote: deleteNote,
                getDefaultNoteColor: getDefaultNoteColor,
                getAutosave: getAutosave,
                keepDraft: keepDraft,
                discardDraft: discardDraft,
                importImage: importImage,
                loadImageData: loadImageData,
                clock: clock,
                dateProvider: dateProvider
            )
        )
        self.onDeleted = onDeleted
    }

    public var body: some View {
        // Se reevalúa cada minuto para que "Hoy"/"Ayer" de la cabecera cambien al pasar la medianoche.
        TimelineView(.everyMinute) { context in
            NoteEditorScreen(
                state: viewModel.state,
                now: context.date,
                onIntent: { viewModel.send($0) },
                undoManager: undoManager
            )
        }
        // Sin barra ni botón de volver del sistema: toda salida pasa por `.backTapped`, que guarda
        // y puede preguntar si descartar (RF-25, RF-42). Esto también desactiva el gesto de volver.
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onChange(of: scenePhase) { _, phase in
            viewModel.send(phase == .active ? .appActivated : .appDeactivated)
        }
        .task {
            for await effect in viewModel.effects() {
                switch effect {
                case .close:
                    dismiss()
                case .deleted(let note):
                    onDeleted(note)
                    dismiss()
                case .announce(let announcement):
                    AccessibilityNotification.Announcement(announcement.text).post()
                }
            }
        }
    }
}

extension NoteEditorAnnouncement {
    /// Los mismos textos que se ven al final del contenido (spec 016, RF-48).
    var text: String {
        switch self {
        case .saved:
            String(localized: "Todos los cambios guardados", bundle: .module)
        case .saveFailed:
            String(localized: "No se pudieron guardar los cambios. Lo que escribiste sigue aquí.", bundle: .module)
        case .addingImage:
            String(localized: "Añadiendo imagen…", bundle: .module)
        }
    }
}
