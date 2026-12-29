import Common
import Foundation
import Testing

@testable import Domain

/// Recuperar los cambios sin guardar al abrir la app (spec 016, RF-42 a RF-45, plan D-11, D-12).
@Suite(.timeLimit(.minutes(1)))
struct RecoverNoteDraftUseCaseTests {
    private let saved = Note.fixture(title: "Compras", blocks: [.text("Leche")], category: .work, sequence: 3)

    private func changed(_ note: Note, title: String = "Otro", isNew: Bool = false) -> NoteDraft {
        NoteDraft(
            id: note.id, isNew: isNew, title: title, blocks: note.blocks, color: .pink, category: note.category,
            isPinned: true)
    }

    // MARK: - Sin nada que recuperar

    @Test("given no drafts when recovering then returns nil without reading the notes")
    func withoutDrafts() async throws {
        // Si leyera las notas, lanzaría este error.
        let notes = FakeNoteRepository(readFailure: .corruptedData)
        let drafts = FakeNoteDraftRepository()

        let recovered = try await RecoverNoteDraftUseCase(drafts: drafts, notes: notes)()

        #expect(recovered == nil)
        #expect(drafts.calls == [.read])
    }

    @Test("given a draft equal to its saved note when recovering then deletes it and returns nil (D-11)")
    func draftWithoutChanges() async throws {
        let drafts = FakeNoteDraftRepository([NoteDraft(editing: saved)])

        let recovered = try await RecoverNoteDraftUseCase(
            drafts: drafts, notes: FakeNoteRepository(notes: [saved]))()

        #expect(recovered == nil)
        #expect(drafts.calls == [.read, .delete(saved.id)])
        #expect(drafts.stored.isEmpty)
    }

    @Test("given an empty draft of a note never saved when recovering then deletes it and returns nil")
    func emptyNeverSavedDraft() async throws {
        let draft = NoteDraft(isNew: true, title: " ", blocks: [.text("")], color: .pink, isPinned: true)
        let drafts = FakeNoteDraftRepository([draft])

        let recovered = try await RecoverNoteDraftUseCase(drafts: drafts, notes: FakeNoteRepository())()

        #expect(recovered == nil)
        #expect(drafts.calls == [.read, .delete(draft.id)])
    }

    // MARK: - Nota guardada

    @Test(
        "given a draft with changes when recovering then returns it as an existing note with its saved version",
        arguments: [true, false])
    func draftWithChanges(isNew: Bool) async throws {
        let draft = changed(saved, isNew: isNew)
        let drafts = FakeNoteDraftRepository([draft])

        let recovered = try await RecoverNoteDraftUseCase(
            drafts: drafts, notes: FakeNoteRepository(notes: [.fixture(), saved]))()

        #expect(recovered == RecoveredNoteDraft(draft: changed(saved, isNew: false), saved: saved))
        #expect(drafts.calls == [.read])
        #expect(drafts.stored == [draft])
    }

    @Test("given a saved note emptied when recovering then returns the empty draft with its saved version")
    func emptiedSavedNote() async throws {
        let draft = NoteDraft(id: saved.id, isNew: false, blocks: [.text("")], color: saved.color, category: .work)

        let recovered = try await RecoverNoteDraftUseCase(
            drafts: FakeNoteDraftRepository([draft]), notes: FakeNoteRepository(notes: [saved]))()

        #expect(recovered == RecoveredNoteDraft(draft: draft, saved: saved))
    }

    // MARK: - Nota que no está en "Mis notas" (D-12)

    @Test(
        "given a draft whose note is not in the list when recovering then it is renewed, stored first and then replaced",
        arguments: [true, false])
    func draftOfMissingNote(isInTrash: Bool) async throws {
        let draft = changed(saved, isNew: !isInTrash)
        let drafts = FakeNoteDraftRepository([draft])
        let notes = FakeNoteRepository(notes: [.fixture()], trash: isInTrash ? [.fixture(saved)] : [])

        let recovered = try #require(try await RecoverNoteDraftUseCase(drafts: drafts, notes: notes)())

        let renewed = recovered.draft
        #expect(renewed.id != draft.id)
        #expect(
            renewed
                == NoteDraft(
                    id: renewed.id, isNew: true, title: "Otro", blocks: [.text("Leche")], color: .pink,
                    category: .work, isPinned: true))
        #expect(recovered.saved == nil)
        #expect(drafts.calls == [.read, .save(renewed), .delete(draft.id)])
        #expect(drafts.stored == [renewed])
    }

    @Test("given an existing note whose renewed draft cannot be stored when recovering then throws and keeps it")
    func renewedDraftNotStored() async {
        let draft = changed(saved)
        let drafts = FakeNoteDraftRepository([draft], saveFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await RecoverNoteDraftUseCase(drafts: drafts, notes: FakeNoteRepository())()
        }

        #expect(drafts.calls.contains(.delete(draft.id)) == false)
        #expect(drafts.stored == [draft])
    }

    @Test("given a new note whose renewed draft cannot be stored when recovering then returns the original")
    func renewedNewDraftNotStored() async throws {
        let draft = changed(saved, isNew: true)
        let drafts = FakeNoteDraftRepository([draft], saveFailure: .storageUnavailable)

        let recovered = try await RecoverNoteDraftUseCase(drafts: drafts, notes: FakeNoteRepository())()

        #expect(recovered == RecoveredNoteDraft(draft: draft, saved: nil))
        #expect(drafts.calls.count == 2)
        #expect(drafts.calls.contains(.delete(draft.id)) == false)
        #expect(drafts.stored == [draft])
    }

    // MARK: - Varios

    @Test("given several drafts when recovering then returns the most recent with changes and keeps the others")
    func severalDrafts() async throws {
        let second = Note.fixture(title: "Segunda")
        let third = Note.fixture(title: "Tercera")
        let fourth = Note.fixture(title: "Cuarta")
        let recent = changed(second)
        let old = changed(third)
        let oldUnchanged = NoteDraft(editing: fourth)
        let drafts = FakeNoteDraftRepository([NoteDraft(editing: saved), recent, old, oldUnchanged])

        let recovered = try await RecoverNoteDraftUseCase(
            drafts: drafts, notes: FakeNoteRepository(notes: [saved, second, third, fourth]))()

        #expect(recovered == RecoveredNoteDraft(draft: recent, saved: second))
        #expect(drafts.stored == [recent, old, oldUnchanged])
    }

    // MARK: - Fallos al borrar

    @Test("given the most recent has no changes and cannot be deleted when recovering then returns the next one")
    func unchangedDraftNotDeleted() async throws {
        let second = Note.fixture(title: "Segunda")
        let unchanged = NoteDraft(editing: saved)
        let next = changed(second)
        let drafts = FakeNoteDraftRepository([unchanged, next], deleteFailure: .storageUnavailable)

        let recovered = try await RecoverNoteDraftUseCase(
            drafts: drafts, notes: FakeNoteRepository(notes: [saved, second]))()

        #expect(recovered == RecoveredNoteDraft(draft: next, saved: second))
        #expect(drafts.calls == [.read, .delete(saved.id)])
        #expect(drafts.stored == [unchanged, next])
    }

    @Test("given a missing note whose previous draft cannot be deleted when recovering then returns the renewed one")
    func previousDraftNotDeleted() async throws {
        let draft = changed(saved)
        let drafts = FakeNoteDraftRepository([draft], deleteFailure: .storageUnavailable)

        let recovered = try #require(
            try await RecoverNoteDraftUseCase(drafts: drafts, notes: FakeNoteRepository())())

        let renewed = recovered.draft
        #expect(renewed.id != draft.id)
        #expect(renewed.isNew)
        #expect(renewed.title == draft.title)
        #expect(renewed.blocks == draft.blocks)
        #expect(recovered.saved == nil)
        #expect(drafts.calls == [.read, .save(renewed), .delete(draft.id)])
        #expect(drafts.stored == [renewed, draft])
    }

    // MARK: - Fallos de lectura

    @Test("given the notes cannot be read when recovering then throws and deletes nothing")
    func notesFailure() async {
        let draft = NoteDraft(editing: saved)
        let drafts = FakeNoteDraftRepository([draft])

        await #expect(throws: AppError.corruptedData) {
            try await RecoverNoteDraftUseCase(
                drafts: drafts, notes: FakeNoteRepository(readFailure: .corruptedData))()
        }

        #expect(drafts.calls == [.read])
        #expect(drafts.stored == [draft])
    }

    @Test("given the drafts cannot be read when recovering then throws and deletes nothing")
    func draftsFailure() async {
        let draft = NoteDraft(editing: saved)
        let drafts = FakeNoteDraftRepository([draft], readFailure: .storageUnavailable)

        await #expect(throws: AppError.storageUnavailable) {
            try await RecoverNoteDraftUseCase(drafts: drafts, notes: FakeNoteRepository(notes: [saved]))()
        }

        #expect(drafts.calls == [.read])
        #expect(drafts.stored == [draft])
    }
}
