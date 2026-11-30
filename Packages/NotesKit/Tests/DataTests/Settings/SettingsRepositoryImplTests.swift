import Domain
import Foundation
import Testing
@testable import Data

/// `final class` para borrar en `deinit` la suite de `UserDefaults` única de cada prueba.
final class SettingsRepositoryImplTests {
    private let suiteName = "SettingsRepositoryImplTests.\(UUID().uuidString)"

    deinit {
        UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
    }

    private func makeSut() throws -> any SettingsRepository {
        DataAssembly.makeSettingsRepository(defaults: try #require(UserDefaults(suiteName: suiteName)))
    }

    @Test("given fresh defaults when reading seeded flag then is false")
    func defaultsToFalse() throws {
        let settings = try makeSut()

        #expect(settings.hasSeededSampleNotes == false)
    }

    @Test("given fresh defaults when marking sample notes seeded then flag is true")
    func markSetsTrue() throws {
        let settings = try makeSut()

        settings.markSampleNotesSeeded()

        #expect(settings.hasSeededSampleNotes)
    }

    @Test("given flag marked by one instance when a new instance uses the same suite then flag is true")
    func persistsAcrossInstances() throws {
        try makeSut().markSampleNotesSeeded()

        let settings = try makeSut()

        #expect(settings.hasSeededSampleNotes)
    }

    @Test("given fresh defaults when reading default note color then is nil")
    func defaultNoteColorDefaultsToNil() throws {
        let settings = try makeSut()

        #expect(settings.defaultNoteColor == nil)
    }

    @Test(
        "given fresh defaults when setting default note color then reads that color",
        arguments: NoteColor.allCases
    )
    func setThenReadDefaultNoteColor(color: NoteColor) throws {
        let settings = try makeSut()

        try settings.setDefaultNoteColor(color)

        #expect(settings.defaultNoteColor == color)
    }

    @Test("given default note color set when setting another color then reads the last one")
    func setOverwritesDefaultNoteColor() throws {
        let settings = try makeSut()
        try settings.setDefaultNoteColor(.sand)

        try settings.setDefaultNoteColor(.mint)

        #expect(settings.defaultNoteColor == .mint)
    }

    @Test("given unknown raw value stored when reading default note color then is nil")
    func unknownDefaultNoteColorReadsNil() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set("magenta", forKey: SettingsKey.defaultNoteColor.rawValue)

        let settings = try makeSut()

        #expect(settings.defaultNoteColor == nil)
    }

    @Test("given default note color set by one instance when a new instance uses the same suite then reads that color")
    func defaultNoteColorPersistsAcrossInstances() throws {
        try makeSut().setDefaultNoteColor(.plain)

        let settings = try makeSut()

        #expect(settings.defaultNoteColor == .plain)
    }

    @Test("given default note color set when reading the suite then stores the raw value")
    func setStoresRawValue() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))

        try makeSut().setDefaultNoteColor(.sand)

        #expect(defaults.string(forKey: SettingsKey.defaultNoteColor.rawValue) == "sand")
    }
}
