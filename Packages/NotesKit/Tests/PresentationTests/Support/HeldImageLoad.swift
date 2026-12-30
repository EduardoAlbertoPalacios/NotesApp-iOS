import Domain
import Foundation
import Testing

@testable import Presentation

/// Foto elegida en la fototeca cuyos bytes no llegan hasta `finish(with:)`, como una de iCloud.
struct HeldImageLoad: Sendable {
    let task: Task<Data, Never>
    private let continuation: AsyncStream<Data>.Continuation

    init() {
        let (stream, continuation) = AsyncStream.makeStream(of: Data.self)
        self.continuation = continuation
        task = Task {
            for await data in stream { return data }
            return Data()
        }
    }

    func finish(with data: Data = .imageFixture) {
        continuation.yield(data)
        continuation.finish()
    }
}

/// En qué punto se queda una imagen que se está añadiendo.
enum HeldImagePhase: CaseIterable, Sendable {
    /// Sus bytes aún no han llegado.
    case loading
    /// Los bytes ya llegaron y se está guardando el archivo.
    case importing
}

extension ManualSaveHarness {
    /// Las imágenes del contenido, en orden.
    var contentImages: [NoteImage] { NoteImages.images(in: state.content) }

    /// Botón "Imagen", "Fototeca" y elegir una foto cuyos bytes aún no llegan. La fototeca quita el
    /// foco al campo, como en la app.
    func beginImageLoad() -> HeldImageLoad {
        let load = HeldImageLoad()
        send(.imageButtonTapped)
        send(.imageSourceChosen(.library))
        if let field = state.focusedField { send(.fieldUnfocused(field)) }
        send(.imagePickerDismissed)
        send(.imageLoadStarted(load.task))
        return load
    }

    /// Lo mismo, con el cursor del contenido en `place` al tocar "Imagen".
    func beginImageLoad(at place: Int) -> HeldImageLoad {
        moveCursor(to: place)
        return beginImageLoad()
    }

    func moveCursor(to offset: Int) {
        send(.fieldFocused(.content))
        send(.selectionChanged(offset..<offset))
    }

    /// Edita el contenido como el campo de texto: selecciona `range` (UTF-16) y lo sustituye.
    func edit(_ range: Range<Int>, with inserted: String) {
        send(.fieldFocused(.content))
        send(.selectionChanged(range))
        let units = Array(state.content.text.plainText.utf16)
        let text = String(
            decoding: units[..<range.lowerBound] + Array(inserted.utf16) + units[range.upperBound...], as: UTF16.self)
        let cursor = range.lowerBound + inserted.utf16.count
        send(.contentChanged(plainText: text, selection: cursor..<cursor))
    }

    /// Llegan los bytes de `load` y la imagen queda en el contenido.
    func finishAndWaitForImage(_ load: HeldImageLoad) async {
        let count = contentImages.count
        load.finish()
        await waitUntil { contentImages.count == count + 1 }
    }

    /// Elige una foto y la deja a medias en `phase`.
    func beginImage(heldIn phase: HeldImagePhase) async -> HeldImageLoad {
        let load = beginImageLoad()
        if phase == .importing {
            images.holdImports()
            load.finish()
            await waitUntil { images.heldImportCount == 1 }
        }
        return load
    }

    /// Termina una imagen que ya no se espera y da ocasión a que haga algo por error.
    func endLate(_ load: HeldImageLoad) async {
        load.finish()
        images.releaseImports()
        _ = await load.task.value
        await letTimePass()
    }

    /// Toca volver con una imagen pendiente y espera a que el editor la esté esperando.
    func goBackAndWaitForImage() async {
        send(.backTapped)
        await waitUntil { state.isWaitingForImageToLeave }
    }
}

/// Un cambio del contenido "Leche" mientras se descarga una foto cuyo lugar es "Le|che".
struct EditDuringImageLoad: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let range: Range<Int>
    let inserted: String
    /// El contenido con la foto ya insertada; "|" es su línea.
    let expected: String

    static let all: [EditDuringImageLoad] = [
        .init(testDescription: "typing before", range: 0..<0, inserted: "XY", expected: "XYLe\n|\nche"),
        .init(testDescription: "adding a line before", range: 0..<0, inserted: "Pan\n", expected: "Pan\nLe\n|\nche"),
        .init(testDescription: "deleting before", range: 0..<1, inserted: "", expected: "e\n|\nche"),
        .init(testDescription: "typing after", range: 3..<3, inserted: "XY", expected: "Le\n|\ncXYhe"),
        .init(testDescription: "deleting after", range: 3..<5, inserted: "", expected: "Le\n|\nc"),
        .init(testDescription: "typing at the place", range: 2..<2, inserted: "XY", expected: "Le\n|\nXYche"),
        .init(testDescription: "deleting around the place", range: 1..<4, inserted: "", expected: "L\n|\ne"),
        .init(testDescription: "replacing around the place", range: 1..<4, inserted: "XY", expected: "LXY\n|\ne"),
        .init(testDescription: "emoji before", range: 1..<1, inserted: "👨‍👩‍👧😀", expected: "L👨‍👩‍👧😀e\n|\nche"),
        .init(testDescription: "deleting everything", range: 0..<5, inserted: "", expected: "|\n"),
    ]
}

/// Una foto que se está cargando y la imagen que quedará en el contenido.
struct ChosenPhoto {
    let load: HeldImageLoad
    let image: NoteImage
}

/// Escribir "XY" cuando ya llegó una de las dos fotos elegidas para "Le|che" y falta la otra: el
/// contenido es "Le", la imagen y "che".
struct TypingBetweenArrivals: Sendable, CustomTestStringConvertible {
    let testDescription: String
    /// Números de elección de las fotos, en el orden en que llegan.
    let arrival: [Int]
    let place: Int
    /// Las líneas con texto o imagen al llegar la segunda; "#1" es la primera foto elegida.
    let expected: [String]

    static let all: [TypingBetweenArrivals] = [
        .init(
            testDescription: "1, 2: at the place of 2, after image 1", arrival: [1, 2], place: 5,
            expected: ["Le", "#1", "#2", "XYche"]),
        .init(
            testDescription: "2, 1: at the place of 1, before image 2", arrival: [2, 1], place: 2,
            expected: ["Le", "#1", "XY", "#2", "che"]),
        .init(
            testDescription: "2, 1: at the cursor, after image 2", arrival: [2, 1], place: 5,
            expected: ["Le", "#1", "#2", "XYche"]),
    ]
}
