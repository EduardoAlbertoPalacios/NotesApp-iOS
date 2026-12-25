import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Cambio de plazo en la papelera (spec 014, RF-50 a RF-63, plan D-24).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TrashViewModelRetentionTests {
    private let recentImage = NoteImage.fixture()
    private let oldImage = NoteImage.fixture()

    /// Con 30 días no vence ninguna; con 7 vencen "Hace 10" y "Hace 20".
    private func makeSut(settings: FakeSettingsRepository = FakeSettingsRepository(trashRetention: .days30))
        -> TrashHarness
    {
        TrashHarness(
            trash: [
                .fixture("Hace 2", daysAgo: 2, image: recentImage),
                .fixture("Hace 10", daysAgo: 10, image: oldImage),
                .fixture("Hace 20", daysAgo: 20),
            ],
            settings: settings)
    }

    // MARK: - Sin preguntar (RF-51, RF-53)

    @Test("given the current retention when chosen again then closes the sheet without storing")
    func sameRetention() async {
        let sut = makeSut()
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.choose(.days30)

        #expect(sut.state.sheet == nil)
        #expect(sut.state.confirmation == nil)
        #expect(sut.settings.setTrashRetentionCalls.isEmpty)
    }

    @Test(
        "given a longer retention when chosen then applies it without asking and recounts the days (RF-58)",
        arguments: [(TrashRetention.days90, [88, 80, 70]), (.never, [nil, nil, nil])])
    func longerRetention(retention: TrashRetention, daysLeft: [Int?]) async {
        let sut = makeSut()
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.choose(retention)
        await yieldMany()

        #expect(sut.state.retention == retention)
        #expect(sut.state.confirmation == nil)
        #expect(sut.state.banner == nil)
        #expect(sut.state.items.map(\.daysLeft) == daysLeft)
        #expect(sut.settings.setTrashRetentionCalls == [retention])
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
    }

    @Test("given a shorter retention that affects no note when chosen then applies it without asking")
    func shorterWithoutAffected() async {
        let sut = TrashHarness(trash: [.fixture("Hace 7", daysAgo: 7)])
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.choose(.days7)
        await yieldMany()

        #expect(sut.state.confirmation == nil)
        #expect(sut.state.retention == .days7)
        #expect(sut.state.items.map(\.daysLeft) == [0])
        #expect(sut.settings.setTrashRetentionCalls == [.days7])
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
    }

    @Test("given a hidden expired note when choosing a shorter retention then it is not counted and gets deleted")
    func hiddenExpiredIsNotCounted() async {
        let expired = TrashedNote.fixture("Vencida", daysAgo: 40)
        let sut = TrashHarness(trash: [expired, .fixture("Hace 2", daysAgo: 2)])
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.choose(.days7)
        await waitUntil { sut.repository.trash.count == 1 }

        #expect(sut.state.confirmation == nil)
        #expect(sut.repository.deleteFromTrashCalls == [[expired.id]])
        #expect(sut.titles == ["Hace 2"])
    }

    // MARK: - Con notas afectadas (RF-54 a RF-57)

    @Test("given a shorter retention that affects notes when chosen then asks with their number after the sheet closes")
    func shorterWithAffectedAsks() async {
        let sut = makeSut()
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.viewModel.send(.retentionButtonTapped)

        sut.viewModel.send(.retentionOptionTapped(.days7))
        #expect(sut.state.sheet == nil)
        #expect(sut.state.confirmation == nil)

        sut.viewModel.send(.sheetClosed)
        #expect(sut.state.confirmation == .retention(.days7, expiring: 2))
        #expect(sut.state.retention == .days30)
        #expect(sut.settings.setTrashRetentionCalls.isEmpty)
    }

    @Test("given never when choosing 7 days with months old notes then asks (CL-10)")
    func neverToShorterAsks() async {
        let sut = TrashHarness(
            trash: [.fixture("Antigua", daysAgo: 200)], settings: FakeSettingsRepository(trashRetention: .never))
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.choose(.days7)

        #expect(sut.state.confirmation == .retention(.days7, expiring: 1))
    }

    @Test(
        "given the retention confirmation when confirmed then stores it and deletes only the expired notes",
        arguments: [true, false])
    func confirmShorter(dismissedFirst: Bool) async {
        let sut = makeSut()
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.choose(.days7)

        if dismissedFirst { sut.viewModel.send(.confirmationDismissed) }
        sut.viewModel.send(.confirmed(.retention(.days7, expiring: 2)))
        await waitUntil { sut.repository.trash.count == 1 && sut.images.deletedBatches.count == 1 }

        #expect(sut.state.confirmation == nil)
        #expect(sut.state.retention == .days7)
        #expect(sut.state.banner == nil)
        #expect(sut.settings.setTrashRetentionCalls == [.days7])
        #expect(sut.repository.trash.map(\.note.title) == ["Hace 2"])
        #expect(sut.images.currentIDs == [recentImage.id])
        #expect(sut.titles == ["Hace 2"])
    }

    @Test("given the retention confirmation when cancelled then nothing changes")
    func cancelShorter() async {
        let sut = makeSut()
        let observing = await sut.start()
        defer { observing.cancel() }
        let initial = sut.state
        sut.choose(.days7)

        sut.viewModel.send(.confirmationDismissed)
        await yieldMany()

        #expect(sut.state == initial)
        #expect(sut.settings.setTrashRetentionCalls.isEmpty)
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
    }

    @Test("given deleting the expired notes fails when confirmed then keeps them hidden without a banner (RF-66)")
    func deleteFailureAfterStoring() async {
        let sut = makeSut()
        sut.repository.failDeletesFromTrash(with: .storageUnavailable)
        let observing = await sut.start()
        defer { observing.cancel() }
        sut.choose(.days7)

        sut.viewModel.send(.confirmed(.retention(.days7, expiring: 2)))
        await waitUntil { sut.repository.deleteFromTrashCalls.count == 1 }
        await yieldMany()

        #expect(sut.state.retention == .days7)
        #expect(sut.titles == ["Hace 2"])
        #expect(sut.state.banner == nil)
        #expect(sut.repository.trash.count == 3)
    }

    // MARK: - Fallo al guardar (RF-62, RF-63)

    @Test("given storing fails when confirming a shorter retention then deletes nothing and keeps the previous one")
    func saveFailureWithAffected() async {
        let sut = makeSut(settings: FakeSettingsRepository(trashRetention: .days30, failsTrashRetentionWrites: true))
        let observing = await sut.start()
        defer { observing.cancel() }
        let effects = sut.viewModel.effects()
        sut.choose(.days7)

        sut.viewModel.send(.confirmed(.retention(.days7, expiring: 2)))
        await yieldMany()

        #expect(sut.state.banner == .failure(.saveRetention))
        #expect(sut.state.retention == .days30)
        #expect(sut.titles == ["Hace 2", "Hace 10", "Hace 20"])
        #expect(sut.repository.deleteFromTrashCalls.isEmpty)
        #expect(await sut.drain(effects) == [.announce(.failure(.saveRetention))])
    }

    @Test("given storing fails when choosing a longer retention then keeps the previous one and warns")
    func saveFailureWithoutAffected() async {
        let sut = makeSut(settings: FakeSettingsRepository(trashRetention: .days30, failsTrashRetentionWrites: true))
        let observing = await sut.start()
        defer { observing.cancel() }

        sut.choose(.never)

        #expect(sut.state.banner == .failure(.saveRetention))
        #expect(sut.state.retention == .days30)
        #expect(sut.state.items.map(\.daysLeft) == [28, 20, 10])
    }

    // MARK: - Sin poder leer la papelera

    @Test(
        "given the trash loading or unreadable when choosing a shorter retention then does not apply it and warns",
        arguments: [true, false])
    func shorterWithoutReading(isLoading: Bool) async {
        let sut = TrashHarness(repository: FakeNoteRepository(trashReadFailure: .storageUnavailable))
        let observing = isLoading ? nil : await sut.start()
        defer { observing?.cancel() }

        sut.choose(.days7)
        await yieldMany()

        #expect(sut.state.retention == .days30)
        #expect(sut.state.confirmation == nil)
        #expect(sut.state.banner == .failure(.saveRetention))
        #expect(sut.settings.setTrashRetentionCalls.isEmpty)
    }

    @Test(
        "given the trash loading or unreadable when choosing a longer retention then applies it",
        arguments: [true, false], [TrashRetention.days90, .never])
    func longerWithoutReading(isLoading: Bool, retention: TrashRetention) async {
        let sut = TrashHarness(repository: FakeNoteRepository(trashReadFailure: .storageUnavailable))
        let observing = isLoading ? nil : await sut.start()
        defer { observing?.cancel() }

        sut.choose(retention)

        #expect(sut.state.retention == retention)
        #expect(sut.state.banner == nil)
        #expect(sut.settings.setTrashRetentionCalls == [retention])
    }
}
