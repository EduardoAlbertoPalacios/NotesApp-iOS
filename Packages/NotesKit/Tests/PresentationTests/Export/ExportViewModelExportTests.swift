import Common
import Domain
import Foundation
import Testing

@testable import Presentation

/// Preparar, guardar, cancelar y fallar (spec 015, RF-17 a RF-22, RF-26 a RF-38, CL-18, CL-21).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ExportViewModelExportTests {
    private let first = Note.fixture(title: "Primera", sequence: 0)
    private let second = Note.fixture(title: "Segunda", sequence: 1)

    /// Las dos formas de salir de la pantalla: la flecha y el gesto del sistema (CL-18).
    private nonisolated static let exits: [ExportIntent] = [.backTapped, .disappeared]

    // MARK: - Lo que se exporta

    @Test("given notes when exporting then each document has its name, title, category, date and content (RF-17)")
    func documents() async throws {
        let work = Note.fixture(
            title: " Plan: 2026 ", blocks: [.text("Uno"), .task(NoteTask(text: NoteText("Dos"), isDone: true))],
            category: .work, sequence: 0)
        let personal = Note.fixture(title: "plan_ 2026", category: .personal, sequence: 1)
        let untitled = Note.fixture(title: " ", blocks: [], updatedAt: .fixture.addingTimeInterval(-86_400))
        let sut = ExportHarness(notes: [untitled, personal, work])
        let task = await sut.start()

        _ = try await sut.exportUntilSaving()

        let request = try #require(sut.exporter.requests.first)
        #expect(
            request.documents == [
                NoteExportDocument(
                    fileName: "Plan_ 2026.pdf", title: "Plan: 2026", details: "Trabajo · 9 nov 2026, 10:00",
                    blocks: work.blocks),
                NoteExportDocument(
                    fileName: "plan_ 2026 (2).pdf", title: "plan_ 2026", details: "Personal · 9 nov 2026, 10:00",
                    blocks: personal.blocks),
                NoteExportDocument(
                    fileName: "Sin título.pdf", title: nil, details: "8 nov 2026, 10:00", blocks: []),
            ])
        #expect(request.archiveName == "Notas 2026-11-09 10.00.zip")
        task.cancel()
    }

    @Test("given some notes selected when exporting then only those go, in the order of the list")
    func onlySelectedInListOrder() async {
        let third = Note.fixture(title: "Tercera", sequence: 2)
        let sut = ExportHarness(notes: [first, second, third])
        let task = await sut.start()
        sut.viewModel.send(.noteTapped(third.id))
        sut.viewModel.send(.noteTapped(first.id))

        sut.viewModel.send(.exportTapped)
        await waitUntil { sut.state.phase != .preparing }

        #expect(sut.exporter.requests.map { $0.documents.map(\.fileName) } == [["Primera.pdf", "Tercera.pdf"]])
        task.cancel()
    }

    @Test("given a time zone and a 12-hour clock when exporting then the dates follow them (RF-29, RF-47)")
    func datesFollowDevice() async throws {
        var madrid = Calendar.fixtureUTC
        madrid.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        let date = try #require(Calendar.fixtureUTC.fixtureDate(2026, 12, 31, 23, 30))
        let sut = ExportHarness(
            notes: [.fixture(updatedAt: date)], now: date, calendar: madrid, hourCycle: .oneToTwelve)
        let task = await sut.start()

        _ = try await sut.exportUntilSaving()

        let request = try #require(sut.exporter.requests.first)
        #expect(request.documents.map(\.details) == ["1 ene 2027, 12:30\u{202F}a.\u{202F}m."])
        // El nombre va siempre en 24 horas, aunque el reloj sea de 12.
        #expect(request.archiveName == "Notas 2027-01-01 00.30.zip")
        task.cancel()
    }

    @Test("given an export in progress when a note is edited or deleted elsewhere then exports it as it was (CL-21)")
    func laterChangesAreNotExported() async throws {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()
        sut.exporter.hold()
        sut.viewModel.send(.toggleAllTapped)
        sut.viewModel.send(.exportTapped)
        var edited = first
        edited.title = "Cambiada"
        edited.blocks = [.text("Otro")]

        try await sut.repository.save([edited])
        try await sut.repository.moveToTrash(second, at: .fixture)
        await waitUntil { sut.state.items.map(\.title) == ["Cambiada"] }
        sut.exporter.release()
        await waitUntil { sut.state.phase != .preparing }

        let documents = try #require(sut.exporter.requests.first).documents
        #expect(documents.map(\.title) == ["Primera", "Segunda"])
        #expect(documents.map(\.blocks) == [first.blocks, second.blocks])
        #expect(sut.state.phase == .saving(try #require(sut.exporter.prepared.first)))
        task.cancel()
    }

    @Test("given a finished export when looking at the notes then none was written (RF-38)")
    func notesAreNotModified() async throws {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()

        _ = try await sut.exportUntilSaving()
        sut.viewModel.send(.exportSaved)

        #expect(sut.repository.notes == [first, second])
        #expect(sut.repository.operations.isEmpty)
        task.cancel()
    }

    // MARK: - Durante la exportación

    @Test("given an export being prepared when tapping then nothing changes (RF-18 to RF-20)")
    func lockedWhilePreparing() async {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()
        let effects = sut.viewModel.effects()
        await sut.beginHeldExport()
        let preparing = sut.state
        #expect(preparing.phase == .preparing)
        #expect(preparing.isExporting)
        #expect(!preparing.canExport)

        // Los resultados del selector tampoco cuentan: aún no se ha abierto.
        for intent in [
            ExportIntent.noteTapped(first.id), .toggleAllTapped, .exportTapped, .exportSaved, .exportCancelled,
            .exportFailed,
        ] {
            sut.viewModel.send(intent)
        }
        await yieldMany()

        #expect(sut.state == preparing)
        #expect(sut.exporter.requests.count == 1)
        #expect(await sut.received(from: effects) == [.announce(.started)])
        sut.exporter.release()
        task.cancel()
    }

    @Test("given the file picker open when tapping then neither the selection nor the export change (RF-19, RF-20)")
    func lockedWhileSaving() async throws {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()
        let export = try await sut.exportUntilSaving()
        let saving = sut.state

        for intent in [ExportIntent.noteTapped(first.id), .toggleAllTapped, .exportTapped] {
            sut.viewModel.send(intent)
        }
        await yieldMany()

        #expect(sut.state == saving)
        #expect(saving.phase == .saving(export))
        #expect(saving.isExporting)
        #expect(sut.exporter.requests.count == 1)
        #expect(sut.exporter.discarded.isEmpty)
        task.cancel()
    }

    // MARK: - Guardado

    @Test(
        "given a prepared file when saved then finishes with its summary and deletes it (RF-31, RF-32, RF-37, RF-62)",
        arguments: [false, true])
    func saved(hasMissingImages: Bool) async throws {
        let sut = ExportHarness(notes: [first, second], outcome: .export(hasMissingImages: hasMissingImages))
        let task = await sut.start()
        let effects = sut.viewModel.effects()
        let export = try await sut.exportUntilSaving()

        sut.viewModel.send(.exportSaved)
        await waitUntil { !sut.exporter.discarded.isEmpty }

        let received = await sut.received(from: effects)
        #expect(received.count == 2)
        #expect(received.first == .announce(.started))
        guard case .finished(let summary) = received.last else {
            Issue.record("No llegó el resumen")
            return
        }
        #expect(summary.noteCount == 2)
        #expect(summary.hasMissingImages == hasMissingImages)
        #expect(sut.state.phase == .selecting)
        #expect(!sut.state.isFailureBannerVisible)
        #expect(sut.exporter.discarded == [export])
        task.cancel()
    }

    @Test("given a saved file when the screen disappears or it is saved again then nothing else happens")
    func disappearedAfterSaved() async throws {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()
        let export = try await sut.exportUntilSaving()
        sut.viewModel.send(.exportSaved)
        await waitUntil { !sut.exporter.discarded.isEmpty }
        let saved = sut.state
        let effects = sut.viewModel.effects()

        sut.viewModel.send(.disappeared)
        sut.viewModel.send(.exportSaved)
        await yieldMany()

        #expect(sut.state == saved)
        #expect(sut.exporter.discarded == [export])
        #expect(await sut.received(from: effects).isEmpty)
        task.cancel()
    }

    @Test("given two identical exports when both are saved then their summaries have different ids")
    func summariesHaveOwnID() async throws {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()
        let effects = sut.viewModel.effects()
        _ = try await sut.exportUntilSaving()
        sut.viewModel.send(.exportSaved)
        sut.viewModel.send(.exportTapped)
        await waitUntil { sut.state.phase != .preparing }
        sut.viewModel.send(.exportSaved)

        let ids = await sut.received(from: effects).compactMap { effect -> UUID? in
            if case .finished(let summary) = effect { summary.id } else { nil }
        }

        #expect(ids.count == 2)
        #expect(Set(ids).count == 2)
        task.cancel()
    }

    @Test("given the file picker when closed without saving then keeps the selection, silently (RF-30, RF-37)")
    func pickerCancelled() async throws {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()
        let effects = sut.viewModel.effects()
        let export = try await sut.exportUntilSaving()

        sut.viewModel.send(.exportCancelled)
        await waitUntil { !sut.exporter.discarded.isEmpty }

        #expect(sut.state.phase == .selecting)
        #expect(sut.state.selectedIDs == [first.id, second.id])
        #expect(sut.state.canExport)
        #expect(!sut.state.isFailureBannerVisible)
        #expect(sut.exporter.discarded == [export])
        #expect(await sut.received(from: effects) == [.announce(.started)])
        task.cancel()
    }

    // MARK: - Fallos

    @Test(
        "given a failure when preparing then shows the banner and keeps the selection (RF-33, RF-34, CL-17)",
        arguments: [NoteExportError.failed, .notEnoughSpace])
    func preparationFails(error: NoteExportError) async {
        let sut = ExportHarness(notes: [first, second], outcome: .failure(error))
        let task = await sut.start()
        let effects = sut.viewModel.effects()

        await sut.exportUntilFailure()

        #expect(sut.state.phase == .selecting)
        #expect(sut.state.selectedIDs == [first.id, second.id])
        #expect(sut.state.canExport)
        #expect(sut.exporter.discarded.isEmpty)
        #expect(await sut.received(from: effects) == [.announce(.started), .announce(.failed)])
        task.cancel()
    }

    @Test("given a failure when saving then shows the banner, keeps the selection and deletes the file (RF-33)")
    func savingFails() async throws {
        let sut = ExportHarness(notes: [first, second])
        let task = await sut.start()
        let effects = sut.viewModel.effects()
        let export = try await sut.exportUntilSaving()

        sut.viewModel.send(.exportFailed)
        await waitUntil { !sut.exporter.discarded.isEmpty }

        #expect(sut.state.phase == .selecting)
        #expect(sut.state.selectedIDs == [first.id, second.id])
        #expect(sut.state.isFailureBannerVisible)
        #expect(sut.exporter.discarded == [export])
        #expect(await sut.received(from: effects) == [.announce(.started), .announce(.failed)])
        task.cancel()
    }

    @Test("given the failure banner when five seconds pass then it hides, not before (D-24)")
    func bannerDuration() async {
        let sut = ExportHarness(notes: [first], outcome: .failure(.failed))
        let task = await sut.start()
        await sut.exportUntilFailure()

        sut.clock.advance(by: .milliseconds(4_999))
        await yieldMany()
        #expect(sut.state.isFailureBannerVisible)

        sut.clock.advance(by: .milliseconds(1))
        await waitUntil { !sut.state.isFailureBannerVisible }
        task.cancel()
    }

    @Test("given the failure banner when exporting again then it hides, and a new failure lasts its own five seconds")
    func newExportHidesBanner() async {
        let sut = ExportHarness(notes: [first], outcome: .failure(.failed))
        let task = await sut.start()
        await sut.exportUntilFailure()
        sut.clock.advance(by: .seconds(3))

        sut.exporter.hold()
        sut.viewModel.send(.exportTapped)
        #expect(!sut.state.isFailureBannerVisible)
        #expect(sut.clock.sleeperCount == 0)
        await waitUntil { sut.exporter.heldCount == 1 }
        sut.exporter.release()
        await waitUntil { sut.clock.sleeperCount == 1 }
        sut.clock.advance(by: .seconds(4))
        await yieldMany()

        #expect(sut.state.isFailureBannerVisible)

        sut.clock.advance(by: .seconds(1))
        await waitUntil { !sut.state.isFailureBannerVisible }
        task.cancel()
    }

    // MARK: - Cancelar

    @Test("given no export when back is tapped then only closes (RF-3)")
    func backWithoutExport() async {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()
        let effects = sut.viewModel.effects()

        sut.viewModel.send(.backTapped)
        await yieldMany()

        #expect(sut.state.phase == .selecting)
        #expect(sut.exporter.discarded.isEmpty)
        #expect(await sut.received(from: effects) == [.close])
        task.cancel()
    }

    /// `result`: lo que devuelve el exportador después de cancelar. `nil` es lo normal; un archivo o un
    /// error son la carrera en la que termina justo a la vez.
    @Test(
        "given an export being prepared when leaving then is cancelled without banner, whatever arrives later (RF-21)",
        arguments: exits, [LateResult.nothing, .file, .error])
    func leavingWhilePreparing(exit: ExportIntent, result: LateResult) async {
        let sut = ExportHarness(notes: [first, second], outcome: result.outcome)
        let task = await sut.start()
        let effects = sut.viewModel.effects()
        await sut.beginHeldExport()

        sut.viewModel.send(exit)
        #expect(sut.state.phase == .selecting)
        sut.exporter.release()
        await waitUntil { sut.exporter.cancellations.count == 1 }
        await waitUntil { sut.exporter.discarded.count == sut.exporter.prepared.count }
        await yieldMany()

        #expect(sut.exporter.cancellations == [true])
        #expect(sut.exporter.prepared.count == (result == .file ? 1 : 0))
        #expect(sut.exporter.discarded == sut.exporter.prepared)
        #expect(sut.state.phase == .selecting)
        #expect(!sut.state.isFailureBannerVisible)
        let closing: [ExportEffect] = exit == .backTapped ? [.close] : []
        #expect(await sut.received(from: effects) == [.announce(.started)] + closing)
        task.cancel()
    }

    @Test("given the file picker open when leaving then deletes the file, silently (RF-22, RF-37)", arguments: exits)
    func leavingWhileSaving(exit: ExportIntent) async throws {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()
        let export = try await sut.exportUntilSaving()
        let effects = sut.viewModel.effects()

        sut.viewModel.send(exit)
        await waitUntil { !sut.exporter.discarded.isEmpty }
        // Lo que avise el selector al cerrarse ya no cuenta.
        sut.viewModel.send(.exportCancelled)
        sut.viewModel.send(.exportFailed)
        await yieldMany()

        #expect(sut.state.phase == .selecting)
        #expect(!sut.state.isFailureBannerVisible)
        #expect(sut.exporter.discarded == [export])
        #expect(await sut.received(from: effects) == (exit == .backTapped ? [.close] : []))
        task.cancel()
    }

    @Test("given a cancelled export when its file arrives during another one then only the new one is saved")
    func lateFileDoesNotReplaceNewExport() async throws {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()
        await sut.beginHeldExport()
        sut.viewModel.send(.disappeared)

        sut.viewModel.send(.exportTapped)
        await waitUntil { sut.exporter.heldCount == 2 }
        sut.exporter.release()
        await waitUntil { sut.state.phase != .preparing && !sut.exporter.discarded.isEmpty }

        guard case .saving(let export) = sut.state.phase else {
            Issue.record("La segunda exportación no llegó al selector")
            return
        }
        #expect(sut.exporter.prepared.count == 2)
        #expect(sut.exporter.discarded == sut.exporter.prepared.filter { $0 != export })
        task.cancel()
    }

    // MARK: - Efectos

    @Test("given effects subscribed again when exporting then the new stream receives them and the old one ends")
    func resubscribe() async throws {
        let sut = ExportHarness(notes: [first])
        let task = await sut.start()
        let old = sut.viewModel.effects()
        let new = sut.viewModel.effects()

        _ = try await sut.exportUntilSaving()
        sut.viewModel.send(.exportCancelled)
        sut.viewModel.send(.backTapped)

        var oldEffects = old.makeAsyncIterator()
        #expect(await oldEffects.next() == nil)
        #expect(await sut.received(from: new) == [.announce(.started), .close])
        task.cancel()
    }

    enum LateResult: Sendable {
        case nothing
        case file
        case error

        var outcome: FakeNoteExporter.Outcome {
            switch self {
            case .nothing: .cancelled
            case .file: .export(hasMissingImages: false)
            case .error: .failure(.failed)
            }
        }
    }
}
