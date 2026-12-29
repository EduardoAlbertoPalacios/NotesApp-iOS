import Common
import Domain
import Foundation
import Testing
@testable import Data

/// `final class` para borrar en `deinit` la suite de `UserDefaults` única de cada prueba.
@Suite(.timeLimit(.minutes(1)))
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

    @Test("given fresh defaults when reading theme mode then is nil")
    func themeModeDefaultsToNil() throws {
        let settings = try makeSut()

        #expect(settings.themeMode == nil)
    }

    @Test(
        "given fresh defaults when setting theme mode then reads that theme",
        arguments: ThemeMode.allCases
    )
    func setThenReadThemeMode(mode: ThemeMode) throws {
        let settings = try makeSut()

        try settings.setThemeMode(mode)

        #expect(settings.themeMode == mode)
    }

    @Test("given theme mode set when setting another theme then reads the last one")
    func setOverwritesThemeMode() throws {
        let settings = try makeSut()
        try settings.setThemeMode(.dark)

        try settings.setThemeMode(.light)

        #expect(settings.themeMode == .light)
    }

    @Test("given unknown raw value stored when reading theme mode then is nil")
    func unknownThemeModeReadsNil() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set("sepia", forKey: "themeMode")

        let settings = try makeSut()

        #expect(settings.themeMode == nil)
    }

    @Test(
        "given theme mode set by one instance when a new instance uses the same suite then reads that theme",
        arguments: ThemeMode.allCases
    )
    func themeModePersistsAcrossInstances(mode: ThemeMode) throws {
        try makeSut().setThemeMode(mode)

        let settings = try makeSut()

        #expect(settings.themeMode == mode)
    }

    @Test("given theme mode set when reading the suite then stores the raw value under themeMode")
    func setStoresThemeRawValue() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))

        try makeSut().setThemeMode(.dark)

        #expect(defaults.string(forKey: "themeMode") == "dark")
    }

    @Test("given a subscriber when setting theme modes then emits each one in order")
    func updatesEmitEachMode() async throws {
        let settings = try makeSut()
        let updates = settings.themeModeUpdates()

        try settings.setThemeMode(.dark)
        try settings.setThemeMode(.light)
        try settings.setThemeMode(.dark)

        #expect(await updates.collect(first: 3) == [.dark, .light, .dark])
    }

    @Test("given a saved theme when subscribing and then setting a theme then emits only the new one")
    func updatesDoNotEmitCurrent() async throws {
        let settings = try makeSut()
        try settings.setThemeMode(.light)
        let updates = settings.themeModeUpdates()

        try settings.setThemeMode(.dark)

        #expect(await updates.collect(first: 1) == [.dark])
    }

    @Test("given two subscribers when setting a theme then both receive it")
    func twoSubscribersReceiveUpdate() async throws {
        let settings = try makeSut()
        let first = settings.themeModeUpdates()
        let second = settings.themeModeUpdates()

        try settings.setThemeMode(.dark)

        #expect(await first.collect(first: 1) == [.dark])
        #expect(await second.collect(first: 1) == [.dark])
    }

    @Test("given two subscribers when one is cancelled and a theme is set then the other still receives it")
    func cancellingOneSubscriberKeepsTheOther() async throws {
        let settings = try makeSut()
        let cancelled = settings.themeModeUpdates()
        let remaining = settings.themeModeUpdates()
        let consumer = Task {
            for await _ in cancelled {}
        }
        consumer.cancel()
        await consumer.value

        try settings.setThemeMode(.dark)

        #expect(await remaining.collect(first: 1) == [.dark])
    }

    @Test("given fresh defaults when reading notes view mode then is nil")
    func notesViewModeDefaultsToNil() throws {
        let settings = try makeSut()

        #expect(settings.notesViewMode == nil)
    }

    @Test(
        "given fresh defaults when setting notes view mode then reads that view",
        arguments: NotesViewMode.allCases
    )
    func setThenReadNotesViewMode(mode: NotesViewMode) throws {
        let settings = try makeSut()

        try settings.setNotesViewMode(mode)

        #expect(settings.notesViewMode == mode)
    }

    @Test("given notes view mode set when setting another view then reads the last one")
    func setOverwritesNotesViewMode() throws {
        let settings = try makeSut()
        try settings.setNotesViewMode(.list)

        try settings.setNotesViewMode(.grid)

        #expect(settings.notesViewMode == .grid)
    }

    @Test("given unknown raw value stored when reading notes view mode then is nil")
    func unknownNotesViewModeReadsNil() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set("carousel", forKey: "notesViewMode")

        let settings = try makeSut()

        #expect(settings.notesViewMode == nil)
    }

    @Test(
        "given notes view mode set by one instance when a new instance uses the same suite then reads that view",
        arguments: NotesViewMode.allCases
    )
    func notesViewModePersistsAcrossInstances(mode: NotesViewMode) throws {
        try makeSut().setNotesViewMode(mode)

        let settings = try makeSut()

        #expect(settings.notesViewMode == mode)
    }

    @Test("given notes view mode set when reading the suite then stores the raw value under notesViewMode")
    func setStoresNotesViewRawValue() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))

        try makeSut().setNotesViewMode(.list)

        #expect(defaults.string(forKey: "notesViewMode") == "list")
    }

    @Test("given a subscriber when setting notes view modes then emits each one in order")
    func notesViewUpdatesEmitEachMode() async throws {
        let settings = try makeSut()
        let updates = settings.notesViewModeUpdates()

        try settings.setNotesViewMode(.list)
        try settings.setNotesViewMode(.grid)
        try settings.setNotesViewMode(.list)

        #expect(await updates.collect(first: 3) == [.list, .grid, .list])
    }

    @Test("given a saved view when subscribing and then setting a view then emits only the new one")
    func notesViewUpdatesDoNotEmitCurrent() async throws {
        let settings = try makeSut()
        try settings.setNotesViewMode(.grid)
        let updates = settings.notesViewModeUpdates()

        try settings.setNotesViewMode(.list)

        #expect(await updates.collect(first: 1) == [.list])
    }

    @Test("given two subscribers when setting a notes view then both receive it")
    func twoSubscribersReceiveNotesViewUpdate() async throws {
        let settings = try makeSut()
        let first = settings.notesViewModeUpdates()
        let second = settings.notesViewModeUpdates()

        try settings.setNotesViewMode(.list)

        #expect(await first.collect(first: 1) == [.list])
        #expect(await second.collect(first: 1) == [.list])
    }

    @Test("given two subscribers when one is cancelled and a notes view is set then the other still receives it")
    func cancellingOneNotesViewSubscriberKeepsTheOther() async throws {
        let settings = try makeSut()
        let cancelled = settings.notesViewModeUpdates()
        let remaining = settings.notesViewModeUpdates()
        let consumer = Task {
            for await _ in cancelled {}
        }
        consumer.cancel()
        await consumer.value

        try settings.setNotesViewMode(.list)

        #expect(await remaining.collect(first: 1) == [.list])
    }

    @Test("given a theme set when setting the notes view then the theme does not change")
    func settingNotesViewKeepsTheme() throws {
        let settings = try makeSut()
        try settings.setThemeMode(.dark)

        try settings.setNotesViewMode(.list)

        #expect(settings.themeMode == .dark)
        #expect(try makeSut().themeMode == .dark)
    }

    @Test("given only the theme set when reading the notes view then is nil")
    func settingThemeDoesNotSetNotesView() throws {
        let settings = try makeSut()

        try settings.setThemeMode(.dark)

        #expect(settings.notesViewMode == nil)
        #expect(try makeSut().notesViewMode == nil)
    }

    // MARK: - Plazo de la papelera (spec 014, D-8, D-9)

    @Test("given fresh defaults when reading trash retention then is nil (RF-60)")
    func trashRetentionDefaultsToNil() throws {
        let settings = try makeSut()

        #expect(try settings.trashRetention == nil)
    }

    @Test("given unknown text stored when reading trash retention then throws corrupted data (RF-61)")
    func unknownTrashRetentionThrows() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set("days15", forKey: "trashRetention")
        let settings = try makeSut()

        #expect(throws: AppError.corruptedData) { try settings.trashRetention }
    }

    @Test("given a number stored when reading trash retention then throws corrupted data (RF-61)")
    func numberTrashRetentionThrows() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set(30, forKey: "trashRetention")
        let settings = try makeSut()

        #expect(throws: AppError.corruptedData) { try settings.trashRetention }
    }

    @Test("given a list stored when reading trash retention then throws corrupted data (RF-61)")
    func listTrashRetentionThrows() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set(["days7"], forKey: "trashRetention")
        let settings = try makeSut()

        #expect(throws: AppError.corruptedData) { try settings.trashRetention }
    }

    @Test("given fresh defaults when setting trash retention then reads it", arguments: TrashRetention.allCases)
    func setThenReadTrashRetention(retention: TrashRetention) throws {
        let settings = try makeSut()

        try settings.setTrashRetention(retention)

        #expect(try settings.trashRetention == retention)
    }

    @Test("given an unreadable value stored when setting trash retention then reads the new one (RF-61)")
    func setReplacesUnreadableTrashRetention() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set(30, forKey: "trashRetention")
        let settings = try makeSut()

        try settings.setTrashRetention(.days90)

        #expect(try settings.trashRetention == .days90)
    }

    @Test(
        "given trash retention set by one instance when a new instance uses the same suite then reads it (RF-59)",
        arguments: TrashRetention.allCases
    )
    func trashRetentionPersistsAcrossInstances(retention: TrashRetention) throws {
        try makeSut().setTrashRetention(retention)

        let settings = try makeSut()

        #expect(try settings.trashRetention == retention)
    }

    @Test("given trash retention set when reading the suite then stores the raw value under trashRetention")
    func setStoresTrashRetentionRawValue() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))

        try makeSut().setTrashRetention(.days7)

        #expect(defaults.string(forKey: "trashRetention") == "days7")
    }

    @Test(
        "given a write that leaves another value when setting trash retention then throws and keeps the previous (RF-62)",
        arguments: [TrashRetention.days90, nil]
    )
    func failedTrashRetentionWriteKeepsPrevious(previous: TrashRetention?) throws {
        if let previous { try makeSut().setTrashRetention(previous) }
        let settings = DataAssembly.makeSettingsRepository(
            defaults: try #require(CorruptingUserDefaults(suiteName: suiteName)))

        #expect(throws: AppError.storageUnavailable) { try settings.setTrashRetention(.days7) }

        #expect(try settings.trashRetention == previous)
        #expect(try makeSut().trashRetention == previous)
    }

    // MARK: - Guardado automático (spec 016, D-1)

    @Test("given fresh defaults when reading autosave then is nil (RF-5)")
    func autosaveDefaultsToNil() throws {
        let settings = try makeSut()

        #expect(settings.isAutosaveEnabled == nil)
    }

    @Test("given text stored when reading autosave then is nil (RF-6)", arguments: ["desactivado", "false", "NO", "0"])
    func textAutosaveReadsNil(stored: String) throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set(stored, forKey: "isAutosaveEnabled")

        let settings = try makeSut()

        #expect(settings.isAutosaveEnabled == nil)
    }

    @Test("given a number other than 0 or 1 stored when reading autosave then is nil (RF-6)", arguments: [2, -1, 30])
    func numberAutosaveReadsNil(stored: Int) throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set(stored, forKey: "isAutosaveEnabled")

        let settings = try makeSut()

        #expect(settings.isAutosaveEnabled == nil)
    }

    @Test("given an unreadable value stored when setting autosave then a new instance reads the new one (RF-6)")
    func setReplacesUnreadableAutosave() throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set("desactivado", forKey: "isAutosaveEnabled")

        try makeSut().setAutosaveEnabled(false)

        #expect(try makeSut().isAutosaveEnabled == false)
    }

    @Test("given autosave set when setting the opposite value then reads the last one", arguments: [true, false])
    func setOverwritesAutosave(isEnabled: Bool) throws {
        let settings = try makeSut()
        try settings.setAutosaveEnabled(!isEnabled)

        try settings.setAutosaveEnabled(isEnabled)

        #expect(settings.isAutosaveEnabled == isEnabled)
        #expect(try makeSut().isAutosaveEnabled == isEnabled)
    }

    @Test(
        "given autosave set by one instance when a new instance uses the same suite then reads it (RF-4)",
        arguments: [true, false]
    )
    func autosavePersistsAcrossInstances(isEnabled: Bool) throws {
        try makeSut().setAutosaveEnabled(isEnabled)

        let settings = try makeSut()

        #expect(settings.isAutosaveEnabled == isEnabled)
    }

    @Test(
        "given writes fail when setting autosave then throws and stays in effect only for the session (RF-7)",
        arguments: [true, false]
    )
    func failedAutosaveWriteStaysInSession(isEnabled: Bool) throws {
        try makeSut().setAutosaveEnabled(!isEnabled)
        let settings = try makeSutFailingAutosaveWrites()

        #expect(throws: AppError.storageUnavailable) { try settings.setAutosaveEnabled(isEnabled) }

        #expect(settings.isAutosaveEnabled == isEnabled)
        #expect(try makeSut().isAutosaveEnabled == !isEnabled)
    }

    @Test("given a subscriber when setting autosave then emits each value in order")
    func autosaveUpdatesEmitEachValue() async throws {
        let settings = try makeSut()
        let updates = settings.autosaveUpdates()

        try settings.setAutosaveEnabled(false)
        try settings.setAutosaveEnabled(true)
        try settings.setAutosaveEnabled(false)

        #expect(await updates.collect(first: 3) == [false, true, false])
    }

    @Test("given a saved value when subscribing and then setting autosave then emits only the new one")
    func autosaveUpdatesDoNotEmitCurrent() async throws {
        let settings = try makeSut()
        try settings.setAutosaveEnabled(true)
        let updates = settings.autosaveUpdates()

        try settings.setAutosaveEnabled(false)

        #expect(await updates.collect(first: 1) == [false])
    }

    @Test("given writes fail when setting autosave then subscribers still receive it (RF-7)")
    func failedAutosaveWriteIsStillEmitted() async throws {
        let settings = try makeSutFailingAutosaveWrites()
        let updates = settings.autosaveUpdates()

        #expect(throws: AppError.storageUnavailable) { try settings.setAutosaveEnabled(false) }

        #expect(await updates.collect(first: 1) == [false])
    }

    @Test("given two subscribers when setting autosave then both receive it")
    func twoSubscribersReceiveAutosaveUpdate() async throws {
        let settings = try makeSut()
        let first = settings.autosaveUpdates()
        let second = settings.autosaveUpdates()

        try settings.setAutosaveEnabled(false)

        #expect(await first.collect(first: 1) == [false])
        #expect(await second.collect(first: 1) == [false])
    }

    @Test("given two subscribers when one is cancelled and autosave is set then the other still receives it")
    func cancellingOneAutosaveSubscriberKeepsTheOther() async throws {
        let settings = try makeSut()
        let cancelled = settings.autosaveUpdates()
        let remaining = settings.autosaveUpdates()
        let consumer = Task {
            for await _ in cancelled {}
        }
        consumer.cancel()
        await consumer.value

        try settings.setAutosaveEnabled(false)

        #expect(await remaining.collect(first: 1) == [false])
    }

    private func makeSutFailingAutosaveWrites() throws -> any SettingsRepository {
        DataAssembly.makeSettingsRepository(
            defaults: try #require(AutosaveWriteFailingUserDefaults(suiteName: suiteName)))
    }
}
