import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Restaurar, eliminar y vaciar en la papelera, con sus avisos (spec 014, RF-32 a RF-47, RF-67).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TrashViewModelActionsTests {
    // MARK: - Restaurar (RF-32 a RF-35)

    @Test("given a note when restored then leaves the trash and the banner is announced and lasts 5 seconds")
    func restoreShowsBanner() async {
        let note = TrashedNote.fixture("Una", daysAgo: 1, isPinned: true)
        let sut = TrashHarness(trash: [note])
        let observing = await sut.start()
        defer { observing.cancel() }
        let effects = sut.viewModel.effects()

        sut.viewModel.send(.noteTapped(note))
        sut.viewModel.send(.restoreTapped)
        #expect(sut.state.sheet == nil)
        await waitUntil { sut.state.banner == .restored && sut.state.items.isEmpty }
        await waitUntil { sut.clock.sleeperCount == 1 }

        #expect(sut.repository.notes == [note.note])
        #expect(sut.repository.trash.isEmpty)
        #expect(sut.state.confirmation == nil)

        sut.clock.advance(by: .milliseconds(4_999))
        await yieldMany()
        #expect(sut.state.banner == .restored)
        sut.clock.advance(by: .milliseconds(1))
        await waitUntil { sut.state.banner == nil }

        #expect(await sut.drain(effects) == [.announce(.restored)])
    }

    @Test(
        "given restoring fails when restoring then keeps the note and announces the failure",
        arguments: [AppError.storageUnavailable, .notFound])
    func restoreFailure(error: AppError) async {
        let note = TrashedNote.fixture("Una", daysAgo: 1)
        let sut = TrashHarness(repository: FakeNoteRepository(trash: [note], restoreFailure: error))
        let observing = await sut.start()
        defer { observing.cancel() }
        let effects = sut.viewModel.effects()

        sut.restore(note)
        await waitUntil { sut.state.banner != nil }

        #expect(sut.state.banner == .failure(.restore))
        #expect(sut.titles == ["Una"])
        #expect(sut.repository.trash == [note])
        #expect(await sut.drain(effects) == [.announce(.failure(.restore))])
    }

    @Test("given a banner visible when another one appears then the 5 seconds start again")
    func secondBannerRestartsTimeout() async {
        let first = TrashedNote.fixture("Una", daysAgo: 1)
        let second = TrashedNote.fixture("Dos", daysAgo: 2)
        let sut = TrashHarness(trash: [first, second])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.restore(first)
        await waitUntil { sut.state.banner == .restored && sut.clock.sleeperCount == 1 }
        sut.clock.advance(by: .seconds(3))
        sut.repository.failRestores(with: .storageUnavailable)

        sut.restore(second)
        await waitUntil { sut.state.banner == .failure(.restore) && sut.clock.sleeperCount == 1 }
        sut.clock.advance(by: .seconds(4))
        await yieldMany()

        #expect(sut.state.banner == .failure(.restore))
        sut.clock.advance(by: .seconds(1))
        await waitUntil { sut.state.banner == nil }
    }

    @Test("given two notes when both are restored then each banner is announced")
    func equalBannersAreAnnouncedTwice() async {
        let first = TrashedNote.fixture("Una", daysAgo: 1)
        let second = TrashedNote.fixture("Dos", daysAgo: 2)
        let sut = TrashHarness(trash: [first, second])
        let observing = await sut.start()
        defer { observing.cancel() }
        var effects = sut.viewModel.effects().makeAsyncIterator()

        sut.restore(first)
        #expect(await effects.next() == .announce(.restored))
        sut.restore(second)
        #expect(await effects.next() == .announce(.restored))

        #expect(sut.repository.trash.isEmpty)
    }

    // MARK: - Eliminar definitivamente (RF-36 a RF-40)

    @Test("given the actions sheet when delete tapped then the confirmation waits until the sheet is closed (D-22)")
    func deleteConfirmationWaitsForSheet() async {
        let note = TrashedNote.fixture("Una", daysAgo: 1)
        let sut = TrashHarness(trash: [note])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.noteTapped(note))

        sut.viewModel.send(.deleteTapped)
        #expect(sut.state.sheet == nil)
        #expect(sut.state.confirmation == nil)

        sut.viewModel.send(.sheetClosed)
        #expect(sut.state.confirmation == .delete(note))
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
    }

    @Test(
        "given a delete confirmed when the alert closes before or after then deletes only that note and its images",
        arguments: [true, false])
    func confirmDelete(dismissedFirst: Bool) async {
        let image = NoteImage.fixture()
        let otherImage = NoteImage.fixture()
        let note = TrashedNote.fixture("Una", daysAgo: 1, image: image)
        let other = TrashedNote.fixture("Otra", daysAgo: 2, image: otherImage)
        let sut = TrashHarness(trash: [note, other])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.askToDelete(note)

        // SwiftUI cierra la alerta y ejecuta el botón sin un orden garantizado.
        if dismissedFirst { sut.viewModel.send(.confirmationDismissed) }
        sut.viewModel.send(.confirmed(.delete(note)))
        if !dismissedFirst { sut.viewModel.send(.confirmationDismissed) }
        await waitUntil { sut.titles == ["Otra"] && sut.images.deletedBatches.count == 1 }

        #expect(sut.state.confirmation == nil)
        #expect(sut.state.banner == nil)
        #expect(sut.repository.trash == [other])
        #expect(sut.images.currentIDs == [otherImage.id])
    }

    @Test("given the delete confirmation when cancelled then keeps the note and its images")
    func cancelDelete() async {
        let image = NoteImage.fixture()
        let note = TrashedNote.fixture("Una", daysAgo: 1, image: image)
        let sut = TrashHarness(trash: [note])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.askToDelete(note)

        sut.viewModel.send(.confirmationDismissed)
        await yieldMany()

        #expect(sut.state.confirmation == nil)
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
        #expect(sut.titles == ["Una"])
        #expect(sut.images.currentIDs == [image.id])
    }

    @Test("given deleting fails when confirmed then keeps the note and its images and announces the failure")
    func deleteFailure() async {
        let image = NoteImage.fixture()
        let note = TrashedNote.fixture("Una", daysAgo: 1, image: image)
        let sut = TrashHarness(trash: [note])
        sut.repository.failDeletesFromTrash(with: .storageUnavailable)
        let observing = await sut.start()
        defer { observing.cancel() }
        let effects = sut.viewModel.effects()
        sut.askToDelete(note)

        sut.viewModel.send(.confirmed(.delete(note)))
        await waitUntil { sut.state.banner != nil }

        #expect(sut.state.banner == .failure(.delete))
        #expect(sut.titles == ["Una"])
        #expect(sut.images.currentIDs == [image.id])
        #expect(await sut.drain(effects) == [.announce(.failure(.delete))])
    }

    // MARK: - Vaciar (RF-41 a RF-47)

    @Test("given notes when empty tapped then asks at once for the visible notes")
    func emptyAsksAtOnce() async {
        let first = TrashedNote.fixture("Una", daysAgo: 1)
        let second = TrashedNote.fixture("Dos", daysAgo: 2)
        let sut = TrashHarness(trash: [.fixture("Vencida", daysAgo: 31), second, first])
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.viewModel.send(.emptyTapped)

        #expect(sut.state.confirmation == .empty([first, second]))
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
    }

    @Test("given an empty trash when empty tapped then does not ask")
    func emptyTappedWithoutNotes() async {
        let sut = TrashHarness()
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.viewModel.send(.emptyTapped)

        #expect(sut.state.confirmation == nil)
    }

    @Test("given a note that arrives while asking when emptying is confirmed then deletes only the notes shown")
    func confirmEmptyDeletesOnlyShown() async throws {
        let image = NoteImage.fixture()
        let first = TrashedNote.fixture("Una", daysAgo: 1, image: image)
        let second = TrashedNote.fixture("Dos", daysAgo: 2)
        let sut = TrashHarness(trash: [first, second])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.emptyTapped)
        let confirmation = try #require(sut.state.confirmation)
        try await sut.repository.moveToTrash(.fixture(title: "Nueva"), at: .trashNow)
        await waitUntil { sut.state.items.count == 3 }

        sut.viewModel.send(.confirmed(confirmation))
        await waitUntil { sut.titles == ["Nueva"] && sut.images.deletedBatches.count == 1 }

        #expect(sut.repository.deleteFromTrashCalls == [[first.id, second.id]])
        #expect(sut.images.currentIDs.isEmpty)
        #expect(sut.state.confirmation == nil)
        #expect(sut.state.banner == nil)
    }

    @Test("given the empty confirmation when cancelled then keeps every note")
    func cancelEmpty() async {
        let sut = TrashHarness(trash: [.fixture("Una", daysAgo: 1), .fixture("Dos", daysAgo: 2)])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.emptyTapped)

        sut.viewModel.send(.confirmationDismissed)
        await yieldMany()

        #expect(sut.state.confirmation == nil)
        #expect(sut.titles == ["Una", "Dos"])
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
    }

    @Test("given emptying fails when confirmed then keeps the notes and announces the failure")
    func emptyFailure() async throws {
        let image = NoteImage.fixture()
        let sut = TrashHarness(trash: [.fixture("Una", daysAgo: 1, image: image), .fixture("Dos", daysAgo: 2)])
        sut.repository.failDeletesFromTrash(with: .storageUnavailable)
        let observing = await sut.start()
        defer { observing.cancel() }
        let effects = sut.viewModel.effects()
        sut.viewModel.send(.emptyTapped)

        sut.viewModel.send(.confirmed(try #require(sut.state.confirmation)))
        await waitUntil { sut.state.banner != nil }

        #expect(sut.state.banner == .failure(.empty))
        #expect(sut.titles == ["Una", "Dos"])
        #expect(sut.images.currentIDs == [image.id])
        #expect(await sut.drain(effects) == [.announce(.failure(.empty))])
    }
}
