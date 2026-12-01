import Common
import Domain
import Foundation
import Testing
@testable import Data

struct NoteMappersTests {
    @Test("given note with text and task blocks when mapped to entity and back then is unchanged")
    func roundTripWithTextAndTasks() throws {
        let note = Note.fixture(
            title: "Compras",
            blocks: [
                .text("Para el fin de semana"),
                .task(NoteTask(text: "Leche", isDone: true)),
                .task(NoteTask(text: "Pan", isDone: false)),
                .text(""),
            ],
            color: .lavender,
            isPinned: true,
            sequence: 7
        )

        let mapped = try note.toEntity().toDomain()

        #expect(mapped == note)
    }

    @Test("given note without blocks when mapped to entity and back then is unchanged")
    func roundTripWithoutBlocks() throws {
        let note = Note.fixture(blocks: [])

        let mapped = try note.toEntity().toDomain()

        #expect(mapped == note)
    }

    @Test("given entity when updated from another note with same id then maps to that note")
    func updateFromNote() throws {
        let original = Note.fixture(title: "Antes", blocks: [.text("Viejo")], color: .aqua)
        let entity = try original.toEntity()
        let changed = Note.fixture(
            id: original.id,
            title: "Después",
            blocks: [.task(NoteTask(text: "Hecha", isDone: true))],
            color: .peach,
            isPinned: true,
            updatedAt: Date.fixture.addingTimeInterval(3_600),
            sequence: 3
        )

        try entity.update(from: changed)

        #expect(try entity.toDomain() == changed)
    }

    @Test(
        "given note with or without category when mapped to entity and back then keeps the category",
        arguments: [NoteCategory.work, .personal, nil]
    )
    func roundTripKeepsCategory(category: NoteCategory?) throws {
        let note = Note.fixture(category: category)

        let mapped = try note.toEntity().toDomain()

        #expect(mapped == note)
    }

    @Test("given note without category when mapped to entity then stores nil category raw value")
    func noCategoryStoresNil() throws {
        let entity = try Note.fixture(category: nil).toEntity()

        #expect(entity.categoryRawValue == nil)
    }

    @Test("given entity with unknown category raw value when mapped to domain then throws corrupted data")
    func unknownCategoryThrows() throws {
        let entity = try Note.fixture(category: .work).toEntity()
        entity.categoryRawValue = "hobbies"

        #expect(throws: AppError.corruptedData) {
            try entity.toDomain()
        }
    }

    @Test("given entity without category when updated from note with category then maps to that category")
    func updateSetsCategory() throws {
        let original = Note.fixture(category: nil)
        let entity = try original.toEntity()
        var changed = original
        changed.category = .personal

        try entity.update(from: changed)

        #expect(try entity.toDomain() == changed)
    }

    @Test("given entity with category when updated from note without category then clears it")
    func updateClearsCategory() throws {
        let original = Note.fixture(category: .work)
        let entity = try original.toEntity()
        var changed = original
        changed.category = nil

        try entity.update(from: changed)

        #expect(entity.categoryRawValue == nil)
        #expect(try entity.toDomain() == changed)
    }

    @Test("given entity with unknown color raw value when mapped to domain then throws corrupted data")
    func unknownColorThrows() throws {
        let entity = try Note.fixture().toEntity()
        entity.colorRawValue = "magenta"

        #expect(throws: AppError.corruptedData) {
            try entity.toDomain()
        }
    }

    @Test(
        "given note with a spec 005 color when mapped to entity and back then keeps the color",
        arguments: [NoteColor.plain, .sand]
    )
    func roundTripKeepsNewColors(color: NoteColor) throws {
        let note = Note.fixture(color: color)

        let entity = try note.toEntity()

        #expect(entity.colorRawValue == color.rawValue)
        #expect(try entity.toDomain() == note)
    }

    @Test(
        "given entity stored before spec 005 with aqua or yellow when mapped to domain then keeps reading that color",
        arguments: [("aqua", NoteColor.aqua), ("yellow", NoteColor.yellow)]
    )
    func legacyColorRawValuesStillRead(rawValue: String, expected: NoteColor) throws {
        let entity = try Note.fixture(color: .plain).toEntity()
        entity.colorRawValue = rawValue

        #expect(try entity.toDomain().color == expected)
    }

    @Test("given note with formatted text and tasks when mapped to entity and back then keeps the format")
    func roundTripKeepsFormat() throws {
        let note = Note.fixture(
            blocks: [
                .text(.formattedFixture),
                .task(NoteTask(text: "Llevar portátil", isDone: true)),
                .text(NoteText(runs: [NoteTextRun("Todo", styles: [.bold, .underline, .strikethrough])])),
            ]
        )

        let mapped = try note.toEntity().toDomain()

        #expect(mapped == note)
    }

    @Test("given entity with plain text when updated from the same note with formatted text then maps to the format")
    func updateAppliesFormat() throws {
        let original = Note.fixture(blocks: [.text(NoteText(NoteText.formattedFixture.plainText))])
        let entity = try original.toEntity()
        var changed = original
        changed.blocks = [.text(.formattedFixture)]

        try entity.update(from: changed)

        #expect(try entity.toDomain() == changed)
    }

    @Test("given entity with formatted text when updated from the same note without format then maps to plain text")
    func updateRemovesFormat() throws {
        let original = Note.fixture(blocks: [.text(.formattedFixture)])
        let entity = try original.toEntity()
        var changed = original
        changed.blocks = [.text(NoteText(NoteText.formattedFixture.plainText))]

        try entity.update(from: changed)

        #expect(try entity.toDomain() == changed)
    }

    @Test("given entity with an unknown style name in its blocks when mapped to domain then throws corrupted data")
    func unknownStyleInEntityThrows() throws {
        let entity = try Note.fixture().toEntity()
        entity.blocksData = Data(
            #"[{"kind":"text","text":"Hola","styles":[{"start":0,"length":2,"styles":["italic"]}]}]"#.utf8
        )

        #expect(throws: AppError.corruptedData) {
            try entity.toDomain()
        }
    }

    @Test("given entity with unreadable blocks data when mapped to domain then throws corrupted data")
    func unreadableBlocksThrows() throws {
        let entity = try Note.fixture().toEntity()
        entity.blocksData = Data("esto no es JSON".utf8)

        #expect(throws: AppError.corruptedData) {
            try entity.toDomain()
        }
    }
}

struct NoteBlocksCoderTests {
    @Test("given text and task blocks when encoded and decoded then are unchanged")
    func roundTrip() throws {
        let blocks: [NoteBlock] = [
            .text("Idea"),
            .task(NoteTask(text: "Completada", isDone: true)),
            .task(NoteTask(text: "Pendiente", isDone: false)),
        ]

        let decoded = try NoteBlocksCoder.decode(NoteBlocksCoder.encode(blocks))

        #expect(decoded == blocks)
    }

    @Test("given unreadable data when decoding then throws corrupted data")
    func unreadableDataThrows() {
        let data = Data(#"[{"kind":"image","text":"x"}]"#.utf8)

        #expect(throws: AppError.corruptedData) {
            try NoteBlocksCoder.decode(data)
        }
    }
}
