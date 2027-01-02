//
//  NotesAppApp.swift
//  NotesApp
//
//  Created by Eduardo Palacios on 09/11/26.
//

import Presentation
import SwiftUI

@main
struct NotesAppApp: App {
    private let container = AppContainer.make()
    @Environment(\.scenePhase) private var scenePhase
    @State private var path: [NotesDestination] = []
    /// Última nota eliminada en el editor: la lista ofrece "Deshacer" (spec 003, RF-10).
    @State private var lastDeletion: NoteDeletion?
    /// Última exportación terminada: "Ajustes" muestra su aviso (spec 015, RF-32).
    @State private var lastExport: NoteExportSummary?

    var body: some Scene {
        WindowGroup {
            // Tema elegido en Ajustes para toda la ventana, no el del dispositivo (spec 011).
            AppThemeRoot(initialTheme: container.initialThemeMode, observeThemeMode: container.observeThemeMode) {
                NavigationStack(path: $path) {
                    NoteListRoute(
                        observeNotes: container.observeNotes,
                        seedSampleNotes: container.seedSampleNotes,
                        restoreNote: container.restoreNote,
                        imagePurge: container.imagePurge,
                        getNotesViewMode: container.getNotesViewMode,
                        setNotesViewMode: container.setNotesViewMode,
                        observeNotesViewMode: container.observeNotesViewMode,
                        deletion: lastDeletion,
                        onOpen: { open($0) }
                    )
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: NotesDestination.self) { destination in
                        switch destination {
                        case .newNote(let category):
                            editor(.newNote(category: category))
                        case .note(let note):
                            editor(.note(note))
                        case .recoveredNote(let recovered):
                            editor(.recovered(recovered))
                        case .settings:
                            SettingsRoute(
                                getDefaultNoteColor: container.getDefaultNoteColor,
                                setDefaultNoteColor: container.setDefaultNoteColor,
                                getThemeMode: container.getThemeMode,
                                setThemeMode: container.setThemeMode,
                                observeThemeMode: container.observeThemeMode,
                                getNotesViewMode: container.getNotesViewMode,
                                setNotesViewMode: container.setNotesViewMode,
                                observeNotesViewMode: container.observeNotesViewMode,
                                getAutosave: container.getAutosave,
                                setAutosave: container.setAutosave,
                                observeAutosave: container.observeAutosave,
                                observeTrash: container.observeTrash,
                                getTrashRetention: container.getTrashRetention,
                                appVersion: container.appVersion,
                                finishedExport: lastExport,
                                onOpenTrash: { path.append(.trash) },
                                onOpenExport: { path.append(.export) },
                                onOpenHelp: { path.append(.help) },
                                onClose: { if !path.isEmpty { path.removeLast() } }
                            )
                        case .trash:
                            TrashRoute(
                                observeTrash: container.observeTrash,
                                restoreNote: container.restoreNote,
                                deleteTrashedNotes: container.deleteTrashedNotes,
                                getRetention: container.getTrashRetention,
                                setRetention: container.setTrashRetention,
                                onClose: { if !path.isEmpty { path.removeLast() } }
                            )
                        case .export:
                            ExportRoute(
                                observeNotes: container.observeNotes,
                                prepareExport: container.prepareNoteExport,
                                discardExport: container.discardNoteExport,
                                onClose: { if !path.isEmpty { path.removeLast() } },
                                onFinished: { summary in
                                    lastExport = summary
                                    if !path.isEmpty { path.removeLast() }
                                }
                            )
                        case .help:
                            HelpRoute(
                                getQuestions: container.getHelpQuestions,
                                onClose: { if !path.isEmpty { path.removeLast() } }
                            )
                        }
                    }
                }
                .environment(\.noteImageLoader, container.noteImageLoader)
                .task { await openRecoveredNote() }
            }
        }
        // Al abrir la app y al volver a primer plano, nunca antes de estar activa (spec 014, RF-64).
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                Task { await container.trashPurge.run() }
            }
        }
    }

    /// Abre lo que se toca en "Mis notas". Al arrancar, espera a saber si hay cambios sin guardar: si no,
    /// se podría abrir la versión guardada de una nota que los tiene, y guardarla los borraría (spec 016).
    private func open(_ destination: NotesDestination) {
        guard !container.draftRecovery.isFinished else {
            path.append(destination)
            return
        }
        Task {
            await openRecoveredNote()
            if path.isEmpty { path.append(destination) }
        }
    }

    /// Abre el editor con los cambios sin guardar con los que se cerró la app (spec 016, RF-42).
    private func openRecoveredNote() async {
        guard let recovered = await container.draftRecovery.recoverOnce(), path.isEmpty else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { path = [.recoveredNote(recovered)] }
    }

    private func editor(_ target: NoteEditorTarget) -> NoteEditorRoute {
        NoteEditorRoute(
            destination: target,
            saveNote: container.saveNote,
            deleteNote: container.deleteNote,
            getDefaultNoteColor: container.getDefaultNoteColor,
            getAutosave: container.getAutosave,
            keepDraft: container.keepNoteDraft,
            discardDraft: container.discardNoteDraft,
            importImage: container.importNoteImage,
            loadImageData: container.loadNoteImageData,
            onDeleted: { lastDeletion = NoteDeletion(note: $0) }
        )
    }
}
