import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Lista y selección de "Exportar notas" (spec 015, RF-4 a RF-16, CL-1, CL-19, CL-20).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ExportViewModelSelectionTests {
    private let first = Note.fixture(title: "Primera", sequence: 0)
    private let second = Note.fixture(title: "Segunda", sequence: 1)
    private let third = Note.fixture(title: "Tercera", sequence: 2)

    // MARK: - Lista

    @Test("given the screen just opened when notes are not read yet then it is loading and shows no list")
    func initialState() {
        let sut = ExportHarness(notes: [first])

        #expect(sut.state == ExportState())
        #expect(sut.state.isLoading)
        #expect(!sut.state.showsList)
        #expect(!sut.state.canExport)
    }

    @Test("given notes when loaded then lists them all in the order of Mis notas, none selected (RF-6, RF-9)")
    func listsNotesInOrder() async {
        let old = Note.fixture(title: "Antigua", updatedAt: .fixture.addingTimeInterval(-60))
        let recent = Note.fixture(title: "Reciente", updatedAt: .fixture.addingTimeInterval(60))
        let pinned = Note.fixture(title: "Fijada", isPinned: true, updatedAt: .fixture.addingTimeInterval(-120))
        let sut = ExportHarness(notes: [old, second, pinned, first, recent])

        let task = await sut.start()

        #expect(sut.state.items.map(\.title) == ["Fijada", "Reciente", "Primera", "Segunda", "Antigua"])
        #expect(sut.state.items.map(\.id) == [pinned, recent, first, second, old].map(\.id))
        #expect(sut.state.selectedIDs.isEmpty)
        #expect(sut.state.showsList)
        task.cancel()
    }

    @Test(
        "given a title when loaded then its row has it trimmed, or nil to show Sin título (RF-8)",
        arguments: [("Compra", "Compra"), (" Compra \n", "Compra"), ("", nil), (" \n ", nil)] as [(String, String?)])
    func rowTitle(title: String, expected: String?) async {
        let sut = ExportHarness(notes: [.fixture(title: title)])

        let task = await sut.start()

        #expect(sut.state.items.map(\.title) == [expected])
        task.cancel()
    }

    @Test("given no notes when loaded then there is no list, no error and nothing to select or export (RF-4, RF-16)")
    func emptyList() async {
        let sut = ExportHarness()
        let task = await sut.start()

        sut.viewModel.send(.toggleAllTapped)
        sut.viewModel.send(.exportTapped)

        #expect(sut.state == ExportState(isLoading: false))
        #expect(!sut.state.showsList)
        #expect(!sut.state.isAllSelected)
        task.cancel()
    }

    @Test("given a read failure when loaded then shows the error instead of the list (RF-5, RF-16)")
    func loadFailure() async {
        let sut = ExportHarness(repository: FakeNoteRepository(readFailure: .storageUnavailable))

        let task = await sut.start()

        #expect(sut.state == ExportState(isLoading: false, hasLoadError: true))
        #expect(!sut.state.showsList)
        task.cancel()
    }

    @Test("given a read failure when a later read works then the error goes and the list appears")
    func recoversFromFailure() async {
        let sut = ExportHarness(
            repository: FakeNoteRepository(
                scriptedReads: [.failure(.storageUnavailable), .success([first])], finishesStreams: true))

        await sut.viewModel.start()

        #expect(!sut.state.hasLoadError)
        #expect(sut.state.items == [ExportItem(id: first.id, title: "Primera")])
        #expect(sut.state.showsList)
    }

    @Test("given a selection when a later read fails and the next one works then only the notes left stay selected")
    func laterFailure() async throws {
        let sut = ExportHarness(notes: [first, second, third])
        let task = await sut.start()
        sut.viewModel.send(.noteTapped(first.id))
        sut.viewModel.send(.noteTapped(second.id))

        sut.repository.failReads(with: .storageUnavailable)
        try await sut.repository.moveToTrash(first, at: .fixture)
        await waitUntil { sut.state.hasLoadError }

        #expect(sut.state.items.isEmpty)
        #expect(!sut.state.showsList)
        #expect(sut.state.selectedIDs == [first.id, second.id])

        sut.repository.failReads(with: nil)
        try await sut.repository.save([third])
        await waitUntil { !sut.state.hasLoadError }

        #expect(sut.state.items.map(\.id) == [second.id, third.id])
        #expect(sut.state.selectedIDs == [second.id])
        task.cancel()
    }

    @Test("given a selection when a later read fails then there is nothing to export (RF-5, RF-16)")
    func exportAfterLaterFailure() async throws {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()
        sut.viewModel.send(.noteTapped(first.id))
        sut.repository.failReads(with: .storageUnavailable)
        try await sut.repository.save([second])
        await waitUntil { sut.state.hasLoadError }

        #expect(!sut.state.canExport)
        sut.viewModel.send(.exportTapped)
        await yieldMany()

        #expect(sut.exporter.requests.isEmpty)
        #expect(!sut.state.isFailureBannerVisible)
        task.cancel()
    }

    // MARK: - Selección

    @Test("given a row when tapped twice then the note is selected and then not (RF-10)")
    func noteTapped() async {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()

        sut.viewModel.send(.noteTapped(second.id))

        #expect(sut.state.selectedIDs == [second.id])
        #expect(sut.state.canExport)
        #expect(!sut.state.isAllSelected)

        sut.viewModel.send(.noteTapped(second.id))

        #expect(sut.state.selectedIDs.isEmpty)
        #expect(!sut.state.canExport)
        task.cancel()
    }

    @Test("given an unknown note when tapped then nothing changes")
    func unknownNoteTapped() async {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()

        sut.viewModel.send(.noteTapped(UUID()))

        #expect(sut.state.selectedIDs.isEmpty)
        task.cancel()
    }

    @Test("given none or some selected when toggling all then all are, and toggling again leaves none (RF-11 to RF-13)")
    func toggleAll() async {
        let sut = ExportHarness(notes: [first, second, third])
        let task = await sut.start()
        let all = Set([first.id, second.id, third.id])

        sut.viewModel.send(.toggleAllTapped)
        #expect(sut.state.selectedIDs == all)
        #expect(sut.state.isAllSelected)

        sut.viewModel.send(.toggleAllTapped)
        #expect(sut.state.selectedIDs.isEmpty)
        #expect(!sut.state.isAllSelected)

        sut.viewModel.send(.noteTapped(first.id))
        sut.viewModel.send(.toggleAllTapped)
        #expect(sut.state.selectedIDs == all)
        task.cancel()
    }

    @Test("given every note tapped one by one when one is tapped again then stops being all selected (RF-12)")
    func allSelectedByTapping() async {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()

        sut.viewModel.send(.noteTapped(first.id))
        #expect(!sut.state.isAllSelected)
        sut.viewModel.send(.noteTapped(second.id))
        #expect(sut.state.isAllSelected)
        sut.viewModel.send(.noteTapped(first.id))
        #expect(!sut.state.isAllSelected)
        task.cancel()
    }

    @Test("given a single note when tapped then all are selected (CL-1)")
    func singleNote() async {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()

        sut.viewModel.send(.noteTapped(first.id))

        #expect(sut.state.isAllSelected)
        task.cancel()
    }

    @Test("given nothing selected when export is tapped then nothing starts (RF-15)")
    func exportWithoutSelection() async {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()
        let effects = sut.viewModel.effects()

        sut.viewModel.send(.exportTapped)
        await yieldMany()

        #expect(sut.state.phase == .selecting)
        #expect(sut.exporter.requests.isEmpty)
        #expect(await sut.received(from: effects).isEmpty)
        task.cancel()
    }

    // MARK: - Cambios desde otra ventana

    @Test("given a selected note when it is deleted elsewhere then leaves the list and the selection (CL-20)")
    func selectedNoteDisappears() async throws {
        let sut = ExportHarness(notes: [first, second, third])
        let task = await sut.start()
        sut.viewModel.send(.noteTapped(first.id))
        sut.viewModel.send(.noteTapped(second.id))

        try await sut.repository.moveToTrash(first, at: .fixture)
        await waitUntil { sut.state.items.count == 2 }

        #expect(sut.state.items.map(\.id) == [second.id, third.id])
        #expect(sut.state.selectedIDs == [second.id])
        task.cancel()
    }

    @Test("given an unselected note when it is deleted elsewhere then the rest stay selected, now all of them")
    func unselectedNoteDisappears() async throws {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()
        sut.viewModel.send(.noteTapped(first.id))

        try await sut.repository.moveToTrash(second, at: .fixture)
        await waitUntil { sut.state.items.count == 1 }

        #expect(sut.state.selectedIDs == [first.id])
        #expect(sut.state.isAllSelected)
        task.cancel()
    }

    @Test("given all selected when a note is added elsewhere then it is listed but not selected")
    func addedNote() async throws {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()
        sut.viewModel.send(.toggleAllTapped)

        try await sut.repository.save([third])
        await waitUntil { sut.state.items.count == 3 }

        #expect(sut.state.selectedIDs == [first.id, second.id])
        #expect(!sut.state.isAllSelected)
        task.cancel()
    }
}
