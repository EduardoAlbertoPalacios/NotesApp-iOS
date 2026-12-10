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
    @State private var path: [NotesDestination] = []
    /// Última nota eliminada en el editor: la lista ofrece "Deshacer" (spec 003, RF-10).
    @State private var lastDeletion: NoteDeletion?

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $path) {
                NoteListRoute(
                    observeNotes: container.observeNotes,
                    seedSampleNotes: container.seedSampleNotes,
                    restoreNote: container.restoreNote,
                    deleteNoteImages: container.deleteNoteImages,
                    purgeUnusedNoteImages: container.purgeUnusedNoteImages,
                    deletion: lastDeletion,
                    onOpen: { path.append($0) }
                )
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: NotesDestination.self) { destination in
                    switch destination {
                    case .newNote(let category):
                        editor(.newNote(category: category))
                    case .note(let note):
                        editor(.note(note))
                    case .settings:
                        SettingsRoute(
                            getDefaultNoteColor: container.getDefaultNoteColor,
                            setDefaultNoteColor: container.setDefaultNoteColor,
                            appVersion: container.appVersion,
                            onClose: { if !path.isEmpty { path.removeLast() } }
                        )
                    }
                }
            }
            .environment(\.noteImageLoader, container.noteImageLoader)
        }
    }

    private func editor(_ target: NoteEditorTarget) -> NoteEditorRoute {
        NoteEditorRoute(
            destination: target,
            saveNote: container.saveNote,
            deleteNote: container.deleteNote,
            getDefaultNoteColor: container.getDefaultNoteColor,
            importImage: container.importNoteImage,
            onDeleted: { lastDeletion = NoteDeletion(note: $0) }
        )
    }
}
