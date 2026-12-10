import Domain
import Foundation
import Testing
import UIKit

@testable import Presentation

/// Carga reducida y caché de las imágenes del editor y las tarjetas (spec 010, RF-56; plan D-13).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteImageLoaderTests {
    private func makeLoader(repository: FakeNoteImageRepository) -> NoteImageLoader {
        NoteImageLoader(loadData: LoadNoteImageDataUseCase(repository: repository))
    }

    /// PNG real de `width` × `height` píxeles.
    private func pngData(width: Int, height: Int) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        return try #require(image.pngData())
    }

    /// Repositorio con una imagen de `width` × `height` píxeles y su referencia.
    private func storedImage(width: Int, height: Int) throws -> (FakeNoteImageRepository, NoteImage) {
        let image = NoteImage.fixture(pixelWidth: width, pixelHeight: height)
        let repository = FakeNoteImageRepository(images: [image.id: try pngData(width: width, height: height)])
        return (repository, image)
    }

    // MARK: - Reducción

    @Test("given a wide image when loading for 100 pt at 2x then returns a 200 px wide image at scale 2")
    func wideImageIsDownsampledToDisplayWidth() async throws {
        let (repository, image) = try storedImage(width: 1_200, height: 800)
        let loader = makeLoader(repository: repository)

        let result = try #require(await loader.image(for: image, pointWidth: 100, scale: 2))

        let cgImage = try #require(result.cgImage)
        #expect(cgImage.width == 200)
        #expect((133...134).contains(cgImage.height))
        #expect(result.scale == 2)
        #expect(result.size.width == 100)
    }

    @Test("given a tall image when loading then the width matches the display width and the proportions are kept")
    func tallImageKeepsWidthAndProportions() async throws {
        let (repository, image) = try storedImage(width: 400, height: 1_200)
        let loader = makeLoader(repository: repository)

        let result = try #require(await loader.image(for: image, pointWidth: 50, scale: 2))

        let cgImage = try #require(result.cgImage)
        #expect(cgImage.width == 100)
        #expect(cgImage.height == 300)
    }

    @Test("given an image smaller than the display width when loading then it is not enlarged")
    func smallImageIsNotEnlarged() async throws {
        let (repository, image) = try storedImage(width: 32, height: 32)
        let loader = makeLoader(repository: repository)

        let result = try #require(await loader.image(for: image, pointWidth: 300, scale: 3))

        let cgImage = try #require(result.cgImage)
        #expect(cgImage.width == 32)
        #expect(cgImage.height == 32)
    }

    // MARK: - Caché

    @Test("given an image already loaded when loading it again at the same width then it comes from the cache")
    func secondLoadUsesCache() async throws {
        let (repository, image) = try storedImage(width: 1_200, height: 800)
        let loader = makeLoader(repository: repository)
        let first = try #require(await loader.image(for: image, pointWidth: 100, scale: 2))
        try await repository.delete([image.id])

        let second = await loader.image(for: image, pointWidth: 100, scale: 2)

        #expect(second === first)
    }

    @Test("given an image loaded at one width when loading it at another width then it asks the repository again")
    func otherWidthIsNotCached() async throws {
        let (repository, image) = try storedImage(width: 1_200, height: 800)
        let loader = makeLoader(repository: repository)
        _ = await loader.image(for: image, pointWidth: 100, scale: 2)
        try await repository.delete([image.id])

        let other = await loader.image(for: image, pointWidth: 150, scale: 2)

        #expect(other == nil)
    }

    // MARK: - Fallos (RF-56)

    @Test(
        "given the repository fails when loading then returns nil",
        arguments: [NoteImageError.notFound, .storage, .unreadable]
    )
    func repositoryFailureReturnsNil(failure: NoteImageError) async throws {
        let image = NoteImage.fixture()
        let repository = FakeNoteImageRepository(
            images: [image.id: try pngData(width: 10, height: 10)],
            readFailure: failure
        )
        let loader = makeLoader(repository: repository)

        let result = await loader.image(for: image, pointWidth: 100, scale: 2)

        #expect(result == nil)
    }

    @Test("given an image that is not in the repository when loading then returns nil")
    func missingImageReturnsNil() async {
        let loader = makeLoader(repository: FakeNoteImageRepository())

        let result = await loader.image(for: .fixture(), pointWidth: 100, scale: 2)

        #expect(result == nil)
    }

    @Test("given stored bytes that are not an image when loading then returns nil")
    func undecodableDataReturnsNil() async {
        let image = NoteImage.fixture()
        let loader = makeLoader(repository: FakeNoteImageRepository(images: [image.id: .imageFixture]))

        let result = await loader.image(for: image, pointWidth: 100, scale: 2)

        #expect(result == nil)
    }

    @Test("given a failed load when the image becomes available then the next load returns it")
    func failureIsNotCached() async throws {
        let image = NoteImage.fixture(pixelWidth: 20, pixelHeight: 20)
        let repository = FakeNoteImageRepository(importResult: image)
        let loader = makeLoader(repository: repository)
        _ = await loader.image(for: image, pointWidth: 10, scale: 2)
        _ = try await repository.importImage(try pngData(width: 20, height: 20))

        let result = await loader.image(for: image, pointWidth: 10, scale: 2)

        #expect(result != nil)
    }
}
