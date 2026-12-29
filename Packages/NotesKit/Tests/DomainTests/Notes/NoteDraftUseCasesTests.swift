import Common
import Foundation
import Testing

@testable import Domain

/// Conservar y borrar los cambios sin guardar de una nota (spec 016, RF-42, RF-45).
struct NoteDraftUseCasesTests {
    private let draft = NoteDraft(isNew: true, title: "Compras", blocks: [.text("Leche")], color: .mint)

    @Test("given a draft when kept and discarded then it is stored and then deleted")
    func keepAndDiscard() async throws {
        let drafts = FakeNoteDraftRepository()

        try await KeepNoteDraftUseCase(drafts: drafts)(draft)
        #expect(drafts.stored == [draft])
        try await DiscardNoteDraftUseCase(drafts: drafts)(id: draft.id)

        #expect(drafts.stored.isEmpty)
        #expect(drafts.calls == [.save(draft), .delete(draft.id)])
    }

    @Test("given the repository fails when keeping or discarding then throws its error")
    func propagatesErrors() async {
        let drafts = FakeNoteDraftRepository(
            [draft], saveFailure: .storageUnavailable, deleteFailure: .corruptedData)

        await #expect(throws: AppError.storageUnavailable) {
            try await KeepNoteDraftUseCase(drafts: drafts)(draft)
        }
        await #expect(throws: AppError.corruptedData) {
            try await DiscardNoteDraftUseCase(drafts: drafts)(id: draft.id)
        }
    }
}
