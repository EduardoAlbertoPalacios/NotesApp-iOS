import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Carga, paso del tiempo, hojas y efectos de la papelera (spec 014, RF-21 a RF-31, RF-48 a RF-52, RF-65).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TrashViewModelTests {
    // MARK: - Carga (RF-23, RF-25 a RF-28, RF-65)

    @Test("given the screen just created when reading state then is loading with the stored retention")
    func initialState() {
        let sut = TrashHarness(settings: FakeSettingsRepository(trashRetention: .days90))

        #expect(sut.state == TrashState(retention: .days90))
        #expect(sut.state.isLoading)
        #expect(sut.state.isEmpty == false)
    }

    @Test("given no stored retention when opening the trash then uses 30 days (RF-60)")
    func defaultRetention() {
        #expect(TrashHarness().state.retention == .days30)
    }

    @Test("given an unreadable retention when opening the trash then uses never and hides no note (RF-61)")
    func unreadableRetention() async {
        let sut = TrashHarness(
            trash: [.fixture("Antigua", daysAgo: 400)],
            settings: FakeSettingsRepository(trashRetentionReadFailure: .corruptedData))
        let observing = await sut.start()
        defer { observing.cancel() }

        #expect(sut.state.retention == .never)
        #expect(sut.titles == ["Antigua"])
        #expect(sut.state.items.map(\.daysLeft) == [nil])
    }

    @Test("given notes in the trash when loading then shows them from last to first deleted with their days left")
    func loadsSortedWithDaysLeft() async {
        let sut = TrashHarness(trash: [
            .fixture("Hace 29", daysAgo: 29),
            .fixture("Hoy", daysAgo: 0),
            .fixture("Hace 30", daysAgo: 30),
            .fixture("Hace 10", daysAgo: 10),
        ])
        let observing = await sut.start()
        defer { observing.cancel() }

        #expect(sut.titles == ["Hoy", "Hace 10", "Hace 29", "Hace 30"])
        #expect(sut.state.items.map(\.daysLeft) == [30, 20, 1, 0])
        #expect(sut.state.isEmpty == false)
        #expect(sut.state.hasLoadError == false)
    }

    @Test("given an expired note not deleted yet when loading then it is hidden")
    func hidesExpired() async {
        let sut = TrashHarness(trash: [.fixture("Vencida", daysAgo: 31), .fixture("Reciente", daysAgo: 1)])
        let observing = await sut.start()
        defer { observing.cancel() }

        #expect(sut.titles == ["Reciente"])
        #expect(sut.repository.trash.count == 2)
    }

    @Test("given no notes or only expired ones when loading then is empty", arguments: [true, false])
    func emptyTrash(hasExpired: Bool) async {
        let sut = TrashHarness(trash: hasExpired ? [.fixture("Vencida", daysAgo: 31)] : [])
        let observing = await sut.start()
        defer { observing.cancel() }

        #expect(sut.state.isEmpty)
        #expect(sut.state.items.isEmpty)
    }

    @Test("given a read failure when loading then shows the error and recovers with the next read")
    func loadErrorAndRecovery() async throws {
        let sut = TrashHarness(repository: FakeNoteRepository(trashReadFailure: .storageUnavailable))
        let observing = await sut.start()
        defer { observing.cancel() }

        #expect(sut.state.hasLoadError)
        #expect(sut.state.isEmpty == false)

        sut.repository.failTrashReads(with: nil)
        try await sut.repository.moveToTrash(.fixture(title: "Nueva"), at: .trashNow)
        await waitUntil { sut.state.hasLoadError == false }

        #expect(sut.titles == ["Nueva"])
    }

    @Test("given notes shown when a later read fails then the error replaces the list")
    func laterReadFailure() async {
        let sut = TrashHarness(trash: [.fixture("Una", daysAgo: 1)])
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.repository.emitTrashReadFailure(.corruptedData)
        await waitUntil { sut.state.hasLoadError }

        #expect(sut.state.items.isEmpty)
        #expect(sut.state.isEmpty == false)
    }

    // MARK: - Paso del tiempo (plan D-19, CL-14)

    @Test("given the screen open when the day changes then recalculates the days left after a minute")
    func minuteRecalculatesDays() async {
        let sut = TrashHarness(trash: [.fixture("Una", daysAgo: 10)])
        let observing = await sut.start()
        let ticking = Task { await sut.viewModel.refreshPeriodically() }
        await waitUntil { sut.clock.sleeperCount == 1 }
        sut.date.set(Date.trashNow.addingDays(1))

        sut.clock.advance(by: .seconds(59))
        await yieldMany()
        #expect(sut.state.items.map(\.daysLeft) == [20])

        sut.clock.advance(by: .seconds(1))
        await waitUntil { sut.state.items.map(\.daysLeft) == [19] }

        ticking.cancel()
        observing.cancel()
        await ticking.value
    }

    @Test("given the screen open when a note expires then a later minute hides it")
    func minuteHidesExpired() async {
        let sut = TrashHarness(trash: [.fixture("Vence", daysAgo: 30), .fixture("Reciente", daysAgo: 1)])
        let observing = await sut.start()
        let ticking = Task { await sut.viewModel.refreshPeriodically() }
        await waitUntil { sut.clock.sleeperCount == 1 }

        // El primer minuto no cambia nada: el segundo prueba que sigue recalculando.
        sut.clock.advance(by: .seconds(60))
        await waitUntil { sut.clock.sleeperCount == 1 }
        #expect(sut.titles == ["Reciente", "Vence"])
        sut.date.set(Date.trashNow.addingTimeInterval(1))
        sut.clock.advance(by: .seconds(60))
        await waitUntil { sut.titles == ["Reciente"] }

        ticking.cancel()
        observing.cancel()
        await ticking.value
    }

    @Test("given days passed in background when becoming active then recalculates days and expired notes")
    func becameActiveRecalculates() async {
        let sut = TrashHarness(trash: [.fixture("Vence", daysAgo: 28), .fixture("Reciente", daysAgo: 1)])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.date.set(Date.trashNow.addingDays(3))

        sut.viewModel.send(.becameActive)

        #expect(sut.titles == ["Reciente"])
        #expect(sut.state.items.map(\.daysLeft) == [26])
    }

    @Test("given the actions sheet open when its note expires then the sheet closes")
    func sheetClosesWhenNoteExpires() async {
        let note = TrashedNote.fixture("Vence", daysAgo: 30)
        let sut = TrashHarness(trash: [note])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.noteTapped(note))
        sut.date.set(Date.trashNow.addingDays(1))

        sut.viewModel.send(.becameActive)

        #expect(sut.state.sheet == nil)
        #expect(sut.state.isEmpty)
    }

    @Test("given the actions sheet open when only other notes leave the trash then it closes just for its own note")
    func sheetClosesWhenNoteLeaves() async throws {
        let note = TrashedNote.fixture("Abierta", daysAgo: 1)
        let other = TrashedNote.fixture("Otra", daysAgo: 2)
        let sut = TrashHarness(trash: [note, other])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.noteTapped(note))

        try await sut.repository.restore(id: other.id)
        await waitUntil { sut.titles == ["Abierta"] }
        #expect(sut.state.sheet == .actions(note))

        try await sut.repository.restore(id: note.id)
        await waitUntil { sut.state.items.isEmpty }
        #expect(sut.state.sheet == nil)
    }

    @Test("given the retention sheet open when a note leaves the trash then it stays open")
    func retentionSheetStaysOpen() async throws {
        let note = TrashedNote.fixture("Una", daysAgo: 1)
        let sut = TrashHarness(trash: [note])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.retentionButtonTapped)

        try await sut.repository.restore(id: note.id)
        await waitUntil { sut.state.isEmpty }

        #expect(sut.state.sheet == .retention)
    }

    // MARK: - Hojas (RF-30, RF-31, RF-48 a RF-52)

    @Test("given a note when tapped then opens its actions sheet, and dismissing keeps the note")
    func noteTappedAndDismissed() async {
        let note = TrashedNote.fixture("Una", daysAgo: 1)
        let sut = TrashHarness(trash: [note])
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.viewModel.send(.noteTapped(note))
        #expect(sut.state.sheet == .actions(note))

        sut.viewModel.send(.sheetDismissed)
        sut.viewModel.send(.sheetClosed)

        #expect(sut.state.sheet == nil)
        #expect(sut.state.confirmation == nil)
        #expect(sut.repository.trash == [note])
        #expect(sut.repository.operations.isEmpty)
    }

    @Test("given an empty trash when tapping the retention button then opens its sheet, and dismissing keeps it")
    func retentionSheetDismissed() async {
        let sut = TrashHarness(settings: FakeSettingsRepository(trashRetention: .days7))
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.viewModel.send(.retentionButtonTapped)
        #expect(sut.state.sheet == .retention)

        sut.viewModel.send(.sheetDismissed)

        #expect(sut.state.sheet == nil)
        #expect(sut.state.retention == .days7)
        #expect(sut.settings.setTrashRetentionCalls.isEmpty)
    }

    @Test("given a sheet still closing when opening another then waits until it is closed")
    func noSheetWhileClosing() async {
        let note = TrashedNote.fixture("Una", daysAgo: 1)
        let sut = TrashHarness(trash: [note])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.noteTapped(note))
        sut.viewModel.send(.sheetDismissed)

        sut.viewModel.send(.noteTapped(note))
        #expect(sut.state.sheet == nil)
        sut.viewModel.send(.retentionButtonTapped)
        #expect(sut.state.sheet == nil)

        sut.viewModel.send(.sheetClosed)
        sut.viewModel.send(.noteTapped(note))
        #expect(sut.state.sheet == .actions(note))
    }

    @Test("given a sheet open when tapping a note or the retention button then keeps the first sheet")
    func openSheetIsNotReplaced() async {
        let first = TrashedNote.fixture("Una", daysAgo: 1)
        let second = TrashedNote.fixture("Dos", daysAgo: 2)
        let sut = TrashHarness(trash: [first, second])
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.noteTapped(first))

        sut.viewModel.send(.noteTapped(second))
        sut.viewModel.send(.retentionButtonTapped)

        #expect(sut.state.sheet == .actions(first))
    }

    @Test(
        "given no sheet open when a sheet action arrives then nothing changes",
        arguments: [
            TrashIntent.restoreTapped, .deleteTapped, .retentionOptionTapped(.days7), .sheetDismissed, .sheetClosed,
        ])
    func sheetActionsWithoutSheet(intent: TrashIntent) async {
        let sut = TrashHarness(trash: [.fixture("Una", daysAgo: 10)])
        let observing = await sut.start()
        defer { observing.cancel() }
        let initial = sut.state

        sut.viewModel.send(intent)
        await yieldMany()

        #expect(sut.state == initial)
        #expect(sut.repository.restoreCalls.isEmpty)
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
        #expect(sut.settings.setTrashRetentionCalls.isEmpty)
    }

    // MARK: - Efectos (RF-21)

    @Test("given the trash when back tapped then emits close")
    func backEmitsClose() async {
        let sut = TrashHarness()
        var effects = sut.viewModel.effects().makeAsyncIterator()

        sut.viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }

    @Test("given effects resubscribed when back tapped then only the new stream receives close")
    func effectsSurviveResubscription() async {
        let sut = TrashHarness()
        let first = sut.viewModel.effects()
        let consumer = Task { for await _ in first {} }
        consumer.cancel()
        await consumer.value
        var effects = sut.viewModel.effects().makeAsyncIterator()

        sut.viewModel.send(.backTapped)

        #expect(await effects.next() == .close)
    }
}
