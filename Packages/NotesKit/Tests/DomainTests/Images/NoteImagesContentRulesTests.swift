import Testing

@testable import Domain

/// Nota vacía y búsqueda con imágenes (spec 010, RF-46, RF-51; plan D-5).
struct NoteImagesContentRulesTests {
    private let image = NoteImage.fixture()

    // MARK: - Nota vacía (RF-46, CL-1, CL-2)

    @Test("given a draft with only an image and no title when cleaned then it is not empty (CL-1)")
    func draftWithOnlyImageIsNotEmpty() {
        let draft = NoteDraft(isNew: true, blocks: [.image(image), .text("")], color: .aqua)

        #expect(draft.isEmptyWhenCleaned == false)
        #expect(draft.cleanedBlocks == [.image(image)])
    }

    @Test(
        "given a draft with blank text around an image when cleaned then keeps the image and drops trailing blank text"
    )
    func cleanedBlocksKeepImageAmongBlankText() {
        let draft = NoteDraft(isNew: false, blocks: [.text(" "), .image(image), .text("  ")], color: .aqua)

        #expect(draft.cleanedBlocks == [.text(" "), .image(image)])
    }

    @Test("given a note with only an image when the image is removed then the draft is empty (CL-2)")
    func draftEmptyAfterRemovingOnlyImage() {
        let content = NoteContent(blocks: [.image(image), .text("")])
        let removed = NoteImages.remove(image.id, from: content)

        let draft = NoteDraft(isNew: true, blocks: removed.blocks, color: .aqua)

        #expect(draft.isEmptyWhenCleaned)
    }

    @Test("given a new draft with only an image when saving then it is saved with the image (CL-1)")
    func saveDraftWithOnlyImage() async throws {
        let repository = FakeNoteRepository()
        let saveNote = SaveNoteUseCase(repository: repository, dateProvider: FixedDateProvider())
        let draft = NoteDraft(isNew: true, blocks: [.image(image), .text("")], color: .aqua)

        let result = try await saveNote(draft, lastSaved: nil)

        guard case .saved(let note) = result else {
            Issue.record("Se esperaba .saved y llegó \(result)")
            return
        }
        #expect(note.blocks == [.image(image)])
        #expect(repository.savedBatches == [[note]])
    }

    // MARK: - Búsqueda (RF-51, CL-14)

    @Test("given a note with only an image when searching its image id then it does not match (CL-14)")
    func searchIgnoresImageID() {
        let note = Note.fixture(title: "", blocks: [.image(image)])

        #expect(NoteSearch.matches(note, query: image.id.rawValue.uuidString) == false)
        #expect(NoteSearch.matches(note, query: "\u{FFFC}") == false)
    }

    @Test("given a note with text around an image when searching across the image then words still match by text")
    func searchMatchesTextAroundImage() {
        let note = Note.fixture(title: "Viaje", blocks: [.text("Playa"), .image(image), .text("Montaña")])

        #expect(NoteSearch.matches(note, query: "playa montaña"))
    }

    @Test("given text split by an image when searching the joined text then it does not match")
    func searchDoesNotJoinTextAcrossImage() {
        let note = Note.fixture(title: "", blocks: [.text("Lla"), .image(image), .text("mar")])

        #expect(NoteSearch.matches(note, query: "llamar") == false)
    }
}
