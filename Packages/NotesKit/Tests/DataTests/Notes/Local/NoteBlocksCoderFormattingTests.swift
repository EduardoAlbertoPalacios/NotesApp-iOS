import Common
import Domain
import Foundation
import Testing
@testable import Data

/// Formato del texto dentro de `blocksData` (spec 006, plan D-4).
struct NoteBlocksCoderFormattingTests {
    private func roundTrip(_ blocks: [NoteBlock]) throws -> [NoteBlock] {
        try NoteBlocksCoder.decode(NoteBlocksCoder.encode(blocks))
    }

    private func decode(_ json: String) throws(AppError) -> [NoteBlock] {
        try NoteBlocksCoder.decode(Data(json.utf8))
    }

    /// Los objetos JSON de cada bloque, para comprobar qué claves se escriben.
    private func jsonObjects(_ blocks: [NoteBlock]) throws -> [[String: Any]] {
        let data = try NoteBlocksCoder.encode(blocks)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
    }

    // MARK: - Ida y vuelta

    @Test("given text with one bold run when encoded and decoded then keeps the format")
    func roundTripOneRun() throws {
        let blocks: [NoteBlock] = [
            .text(NoteText(runs: [NoteTextRun("Comprar "), NoteTextRun("leche", styles: .bold), NoteTextRun(" hoy")]))
        ]

        #expect(try roundTrip(blocks) == blocks)
    }

    @Test("given text with several runs with different styles when encoded and decoded then keeps every run")
    func roundTripSeveralRuns() throws {
        let blocks: [NoteBlock] = [
            .text(
                NoteText(runs: [
                    NoteTextRun("Uno", styles: .bold),
                    NoteTextRun(" y "),
                    NoteTextRun("dos", styles: .underline),
                    NoteTextRun("tres", styles: .strikethrough),
                    NoteTextRun(" fin"),
                ])
            )
        ]

        #expect(try roundTrip(blocks) == blocks)
    }

    @Test("given text with the three styles combined when encoded and decoded then keeps all of them")
    func roundTripCombinedStyles() throws {
        let blocks: [NoteBlock] = [
            .text(NoteText(runs: [NoteTextRun("Todo", styles: [.bold, .underline, .strikethrough])]))
        ]

        #expect(try roundTrip(blocks) == blocks)
    }

    @Test("given emoji before the styled run when encoded and decoded then the run stays on the same characters")
    func roundTripEmojiBeforeRun() throws {
        let blocks: [NoteBlock] = [
            .text(NoteText(runs: [NoteTextRun("👍🏽 Listo "), NoteTextRun("ya", styles: .bold), NoteTextRun(" 🎉")]))
        ]

        #expect(try roundTrip(blocks) == blocks)
    }

    @Test("given formatted text mixed with tasks when encoded and decoded then keeps format and tasks")
    func roundTripFormattedTextWithTasks() throws {
        let blocks: [NoteBlock] = [
            .text(NoteText(runs: [NoteTextRun("Lista "), NoteTextRun("urgente", styles: [.bold, .underline])])),
            .task(NoteTask(text: "Leche", isDone: true)),
            .task(NoteTask(text: "Pan")),
            .text(NoteText(runs: [NoteTextRun("Hecho", styles: .strikethrough)])),
            .text(""),
        ]

        #expect(try roundTrip(blocks) == blocks)
    }

    // MARK: - JSON escrito

    @Test("given emoji before the styled run when encoded then offsets are UTF-16 units of the plain text")
    func encodesUTF16Offsets() throws {
        let blocks: [NoteBlock] = [
            .text(NoteText(runs: [NoteTextRun("👍 "), NoteTextRun("ok", styles: [.bold, .strikethrough])]))
        ]

        let objects = try jsonObjects(blocks)

        let block = try #require(objects.first)
        #expect(block["text"] as? String == "👍 ok")
        let styles = try #require(block["styles"] as? [[String: Any]])
        #expect(styles.count == 1)
        #expect(styles.first?["start"] as? Int == 3)
        #expect(styles.first?["length"] as? Int == 2)
        #expect(styles.first?["styles"] as? [String] == ["bold", "strikethrough"])
    }

    @Test("given text without format and tasks when encoded then no block writes the styles key")
    func plainTextDoesNotWriteStyles() throws {
        let blocks: [NoteBlock] = [
            .text("Sin formato"),
            .task(NoteTask(text: "Tarea", isDone: true)),
            .text(""),
        ]

        let objects = try jsonObjects(blocks)

        #expect(objects.count == 3)
        #expect(objects.allSatisfy { $0["styles"] == nil })
    }

    // MARK: - Bits de formato desconocidos

    @Test(
        "given text with a run of only unknown style bits when encoded and decoded then keeps the plain text without format"
    )
    func unknownOnlyRunRoundTripsAsPlainText() throws {
        let blocks: [NoteBlock] = [
            .text(NoteText(runs: [NoteTextRun("Hola "), NoteTextRun("mundo", styles: .unknownBit)]))
        ]

        let decoded = try roundTrip(blocks)

        #expect(decoded == [.text(NoteText("Hola mundo"))])
        guard case .text(let text) = decoded.first else {
            Issue.record("Se esperaba un bloque de texto")
            return
        }
        #expect(text.isPlain)
    }

    @Test("given text with a run of only unknown style bits when encoded then the block does not write the styles key")
    func unknownOnlyRunDoesNotWriteStyles() throws {
        let blocks: [NoteBlock] = [
            .text(NoteText(runs: [NoteTextRun("Hola "), NoteTextRun("mundo", styles: .unknownBit)]))
        ]

        let objects = try jsonObjects(blocks)

        let block = try #require(objects.first)
        #expect(block["text"] as? String == "Hola mundo")
        #expect(block["styles"] == nil)
    }

    @Test(
        "given a bold run and a run of only unknown style bits when encoded and decoded then keeps bold and leaves the second run plain"
    )
    func boldAndUnknownOnlyRunsRoundTrip() throws {
        let blocks: [NoteBlock] = [
            .text(
                NoteText(runs: [
                    NoteTextRun("Uno", styles: .bold),
                    NoteTextRun(" y "),
                    NoteTextRun("dos", styles: NoteTextStyles(rawValue: 1 << 5)),
                ])
            )
        ]

        let decoded = try roundTrip(blocks)

        #expect(decoded == [.text(NoteText(runs: [NoteTextRun("Uno", styles: .bold), NoteTextRun(" y dos")]))])
    }

    @Test("given a run with bold plus an unknown style bit when encoded and decoded then reads it as bold only")
    func boldPlusUnknownBitReadsAsBold() throws {
        let blocks: [NoteBlock] = [
            .text(
                NoteText(runs: [
                    NoteTextRun("Comprar "),
                    NoteTextRun("leche", styles: [.bold, NoteTextStyles(rawValue: 1 << 5)]),
                ])
            )
        ]

        let decoded = try roundTrip(blocks)

        #expect(decoded == [.text(NoteText(runs: [NoteTextRun("Comprar "), NoteTextRun("leche", styles: .bold)]))])
    }

    // MARK: - JSON antiguo (RF-29)

    @Test(
        "given JSON saved before formatting without styles key when decoding then reads plain text and tasks as before"
    )
    func legacyJSONReadsAsPlainText() throws {
        let json = #"""
            [{"kind":"text","text":"Idea antigua"},{"kind":"task","text":"Leche","isDone":true},{"kind":"task","text":"Pan","isDone":false}]
            """#

        let blocks = try decode(json)

        #expect(
            blocks == [
                .text(NoteText("Idea antigua")),
                .task(NoteTask(text: "Leche", isDone: true)),
                .task(NoteTask(text: "Pan", isDone: false)),
            ]
        )
        guard case .text(let text) = blocks.first else {
            Issue.record("Se esperaba un bloque de texto")
            return
        }
        #expect(text.isPlain)
    }

    @Test("given JSON with styles at UTF-16 offsets after an emoji when decoding then formats those characters")
    func decodesHandWrittenStyles() throws {
        let json = #"""
            [{"kind":"text","text":"👍 ok","styles":[{"start":3,"length":2,"styles":["underline"]}]}]
            """#

        let blocks = try decode(json)

        #expect(blocks == [.text(NoteText(runs: [NoteTextRun("👍 "), NoteTextRun("ok", styles: .underline)]))])
    }

    // MARK: - Datos corruptos

    @Test(
        "given JSON with an invalid styled range when decoding then throws corrupted data",
        arguments: [
            // Fuera de rango: "Hola" tiene 4 unidades UTF-16.
            #"[{"kind":"text","text":"Hola","styles":[{"start":2,"length":5,"styles":["bold"]}]}]"#,
            #"[{"kind":"text","text":"Hola","styles":[{"start":10,"length":1,"styles":["bold"]}]}]"#,
            // Solapados.
            #"[{"kind":"text","text":"Hola mundo","styles":[{"start":0,"length":4,"styles":["bold"]},{"start":2,"length":4,"styles":["underline"]}]}]"#,
            // Desordenados.
            #"[{"kind":"text","text":"Hola mundo","styles":[{"start":5,"length":2,"styles":["bold"]},{"start":0,"length":2,"styles":["underline"]}]}]"#,
            // Longitud 0.
            #"[{"kind":"text","text":"Hola","styles":[{"start":1,"length":0,"styles":["bold"]}]}]"#,
            // Longitud negativa.
            #"[{"kind":"text","text":"Hola","styles":[{"start":2,"length":-1,"styles":["bold"]}]}]"#,
            // Start negativo.
            #"[{"kind":"text","text":"Hola","styles":[{"start":-1,"length":2,"styles":["bold"]}]}]"#,
            // Sin estilos.
            #"[{"kind":"text","text":"Hola","styles":[{"start":0,"length":2,"styles":[]}]}]"#,
            // Estilo desconocido.
            #"[{"kind":"text","text":"Hola","styles":[{"start":0,"length":2,"styles":["italic"]}]}]"#,
            #"[{"kind":"text","text":"Hola","styles":[{"start":0,"length":2,"styles":["bold","italic"]}]}]"#,
            // Corta el emoji (2 unidades UTF-16) por la mitad.
            #"[{"kind":"text","text":"👍ok","styles":[{"start":1,"length":2,"styles":["bold"]}]}]"#,
            // Tramo sin campos obligatorios.
            #"[{"kind":"text","text":"Hola","styles":[{"start":0,"styles":["bold"]}]}]"#,
        ]
    )
    func invalidStyledRangeThrows(json: String) {
        #expect(throws: AppError.corruptedData) {
            try decode(json)
        }
    }

    @Test("given JSON with a styled range whose end overflows Int when decoding then throws corrupted data")
    func overflowingStyledRangeThrows() {
        let json = #"""
            [{"kind":"text","text":"Hola","styles":[{"start":1,"length":9223372036854775807,"styles":["bold"]}]}]
            """#

        #expect(throws: AppError.corruptedData) {
            try decode(json)
        }
    }

    // MARK: - Tareas con formato (spec 007, plan D-4)

    @Test(
        "given completed and pending tasks with bold, underline and strikethrough runs when encoded and decoded then keeps text, format and state (RF-35, RF-38)"
    )
    func roundTripFormattedTasks() throws {
        let blocks: [NoteBlock] = [
            .task(NoteTask(text: .formattedFixture, isDone: true)),
            .text(""),
            .task(NoteTask(text: NoteText(runs: [NoteTextRun("👍🏽 "), NoteTextRun("Pan", styles: .bold)]))),
            .task(NoteTask(text: NoteText(runs: [NoteTextRun("Todo", styles: [.bold, .underline, .strikethrough])]))),
        ]

        #expect(try roundTrip(blocks) == blocks)
    }

    @Test("given task with a bold run after an emoji when encoded then writes its styles with UTF-16 offsets")
    func encodesTaskStyles() throws {
        let blocks: [NoteBlock] = [
            .task(NoteTask(text: NoteText(runs: [NoteTextRun("👍 "), NoteTextRun("ok", styles: .bold)]), isDone: true))
        ]

        let objects = try jsonObjects(blocks)

        let block = try #require(objects.first)
        #expect(block["kind"] as? String == "task")
        #expect(block["text"] as? String == "👍 ok")
        #expect(block["isDone"] as? Bool == true)
        let styles = try #require(block["styles"] as? [[String: Any]])
        #expect(styles.count == 1)
        #expect(styles.first?["start"] as? Int == 3)
        #expect(styles.first?["length"] as? Int == 2)
        #expect(styles.first?["styles"] as? [String] == ["bold"])
    }

    @Test("given tasks without format when encoded then they do not write the styles key")
    func plainTasksDoNotWriteStyles() throws {
        let blocks: [NoteBlock] = [
            .task(NoteTask(text: "Leche", isDone: true)),
            .task(NoteTask(text: "")),
            .task(NoteTask(text: NoteText(runs: [NoteTextRun("Pan", styles: .unknownBit)]))),
        ]

        let objects = try jsonObjects(blocks)

        #expect(objects.count == 3)
        #expect(objects.allSatisfy { $0["styles"] == nil })
    }

    @Test(
        "given legacy task JSON without styles key when decoding then reads plain tasks with their stored state (RF-39)"
    )
    func legacyTasksReadAsPlain() throws {
        let json = #"""
            [{"kind":"task","text":"Tomates","isDone":false},{"kind":"task","text":"Pan integral","isDone":true}]
            """#

        let blocks = try decode(json)

        #expect(
            blocks == [
                .task(NoteTask(text: "Tomates", isDone: false)),
                .task(NoteTask(text: "Pan integral", isDone: true)),
            ]
        )
        let tasks = blocks.compactMap { block -> NoteTask? in
            guard case .task(let task) = block else { return nil }
            return task
        }
        #expect(tasks.count == 2)
        #expect(tasks.allSatisfy { $0.text.isPlain })
    }

    @Test("given legacy task JSON without isDone nor styles when decoding then reads a plain pending task (RF-39)")
    func legacyTaskWithoutIsDoneIsPending() throws {
        let blocks = try decode(#"[{"kind":"task","text":"Café"}]"#)

        #expect(blocks == [.task(NoteTask(text: "Café", isDone: false))])
    }

    @Test("given task JSON with hand-written styles when decoding then formats those characters of the task")
    func decodesTaskStyles() throws {
        let json = #"""
            [{"kind":"task","text":"Leche de avena","isDone":true,"styles":[{"start":0,"length":5,"styles":["bold","strikethrough"]}]}]
            """#

        let blocks = try decode(json)

        let text = NoteText(runs: [NoteTextRun("Leche", styles: [.bold, .strikethrough]), NoteTextRun(" de avena")])
        #expect(blocks == [.task(NoteTask(text: text, isDone: true))])
    }

    @Test(
        "given task JSON with an invalid styled range when decoding then throws corrupted data",
        arguments: [
            // Fuera de rango: "Pan" tiene 3 unidades UTF-16.
            #"[{"kind":"task","text":"Pan","isDone":false,"styles":[{"start":1,"length":5,"styles":["bold"]}]}]"#,
            #"[{"kind":"task","text":"Pan","isDone":true,"styles":[{"start":9,"length":1,"styles":["bold"]}]}]"#,
            // Estilo desconocido.
            #"[{"kind":"task","text":"Pan","isDone":false,"styles":[{"start":0,"length":3,"styles":["italic"]}]}]"#,
            // Solapados.
            #"[{"kind":"task","text":"Pan","styles":[{"start":0,"length":2,"styles":["bold"]},{"start":1,"length":2,"styles":["underline"]}]}]"#,
            // Corta el emoji por la mitad.
            #"[{"kind":"task","text":"👍ok","styles":[{"start":1,"length":2,"styles":["bold"]}]}]"#,
        ]
    )
    func invalidTaskStyledRangeThrows(json: String) {
        #expect(throws: AppError.corruptedData) {
            try decode(json)
        }
    }
}

extension NoteTextStyles {
    /// Un bit que no es negrita, subrayado ni tachado.
    fileprivate static let unknownBit = NoteTextStyles(rawValue: 1 << 5)
}
