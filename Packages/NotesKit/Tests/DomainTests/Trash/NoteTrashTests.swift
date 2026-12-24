import Foundation
import Testing

@testable import Domain

/// Reglas de tiempo de la papelera (spec 014, plan D-7), con calendario y fechas fijas.
struct NoteTrashTests {
    private static let limited: [TrashRetention] = [.days7, .days30, .days90]

    private let utc: Calendar
    /// Horario de verano: empieza el 2026-03-29 (día de 23 h) y termina el 2026-10-25 (día de 25 h).
    private let madrid: Calendar

    init() throws {
        utc = try Self.calendar("UTC")
        madrid = try Self.calendar("Europe/Madrid")
    }

    private static func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: identifier))
        return calendar
    }

    private func date(
        _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0, in calendar: Calendar
    ) throws -> Date {
        try #require(
            calendar.date(
                from: DateComponents(
                    year: 2026, month: month, day: day, hour: hour, minute: minute, second: second)))
    }

    private func adding(days: Int, to date: Date, in calendar: Calendar) throws -> Date {
        try #require(calendar.date(byAdding: .day, value: days, to: date))
    }

    // MARK: - Vencimiento

    @Test("given a note just before its expiry when checking then is not expired", arguments: limited)
    func justBeforeExpiry(retention: TrashRetention) throws {
        let expiry = try adding(days: #require(retention.days), to: .fixture, in: utc)

        let isExpired = NoteTrash.isExpired(
            .fixture(), retention: retention, now: expiry.addingTimeInterval(-1), calendar: utc)

        #expect(!isExpired)
    }

    @Test("given a note exactly at its expiry when checking then is not expired yet", arguments: limited)
    func exactlyAtExpiry(retention: TrashRetention) throws {
        let expiry = try adding(days: #require(retention.days), to: .fixture, in: utc)

        #expect(!NoteTrash.isExpired(.fixture(), retention: retention, now: expiry, calendar: utc))
    }

    @Test("given a note just after its expiry when checking then is expired", arguments: limited)
    func justAfterExpiry(retention: TrashRetention) throws {
        let expiry = try adding(days: #require(retention.days), to: .fixture, in: utc)

        let isExpired = NoteTrash.isExpired(
            .fixture(), retention: retention, now: expiry.addingTimeInterval(1), calendar: utc)

        #expect(isExpired)
    }

    @Test("given never when years have passed then the note is not expired and has no days left")
    func neverDoesNotExpire() throws {
        let now = try adding(days: 5_000, to: .fixture, in: utc)

        #expect(!NoteTrash.isExpired(.fixture(), retention: .never, now: now, calendar: utc))
        #expect(NoteTrash.daysLeft(for: .fixture(), retention: .never, now: now, calendar: utc) == nil)
    }

    // MARK: - Días que faltan

    @Test("given a note just deleted when counting days left then is the whole retention", arguments: limited)
    func justDeletedHasWholeRetention(retention: TrashRetention) {
        let left = NoteTrash.daysLeft(for: .fixture(), retention: retention, now: .fixture, calendar: utc)

        #expect(left == retention.days)
    }

    @Test("given a note deleted just before midnight when the day changes then has one day less")
    func daysLeftCountsCalendarDays() throws {
        let note = TrashedNote.fixture(deletedAt: try date(11, 9, 23, 59, in: utc))

        let left = NoteTrash.daysLeft(
            for: note, retention: .days7, now: try date(11, 10, 0, 1, in: utc), calendar: utc)

        #expect(left == 6)
    }

    @Test("given a note that expires tomorrow when counting days left then is one all day long")
    func expiresTomorrow() throws {
        let note = TrashedNote.fixture(deletedAt: try date(11, 9, 10, in: utc))

        for now in [try date(11, 15, in: utc), try date(11, 15, 23, 59, 59, in: utc)] {
            #expect(NoteTrash.daysLeft(for: note, retention: .days7, now: now, calendar: utc) == 1)
        }
    }

    @Test("given a note that expires later today when counting days left then is zero and still visible")
    func expiresToday() throws {
        let note = TrashedNote.fixture(deletedAt: try date(11, 9, 10, in: utc))
        let now = try date(11, 16, 9, 59, 59, in: utc)

        #expect(NoteTrash.daysLeft(for: note, retention: .days7, now: now, calendar: utc) == 0)
        #expect(!NoteTrash.isExpired(note, retention: .days7, now: now, calendar: utc))
    }

    // MARK: - Reloj del dispositivo (CL-12, CL-13)

    @Test("given the clock set back when counting days left then never exceeds the retention", arguments: limited)
    func clockSetBack(retention: TrashRetention) throws {
        let now = try adding(days: -10, to: .fixture, in: utc)

        #expect(NoteTrash.daysLeft(for: .fixture(), retention: retention, now: now, calendar: utc) == retention.days)
        #expect(!NoteTrash.isExpired(.fixture(), retention: retention, now: now, calendar: utc))
    }

    @Test("given the clock set forward when counting days left then is zero and it is expired", arguments: limited)
    func clockSetForward(retention: TrashRetention) throws {
        let now = try adding(days: 400, to: .fixture, in: utc)

        #expect(NoteTrash.daysLeft(for: .fixture(), retention: retention, now: now, calendar: utc) == 0)
        #expect(NoteTrash.isExpired(.fixture(), retention: retention, now: now, calendar: utc))
    }

    // MARK: - Cambio de hora

    @Test("given a 25 hour day within the retention when checking then expires at the same local time")
    func autumnClockChange() throws {
        let deletedAt = try date(10, 20, 10, in: madrid)
        let note = TrashedNote.fixture(deletedAt: deletedAt)
        let expiry = try date(10, 27, 10, in: madrid)
        try #require(expiry.timeIntervalSince(deletedAt) == 7 * 86_400 + 3_600)

        #expect(!NoteTrash.isExpired(note, retention: .days7, now: expiry, calendar: madrid))
        #expect(NoteTrash.isExpired(note, retention: .days7, now: expiry.addingTimeInterval(1), calendar: madrid))
    }

    @Test("given a 23 hour day within the retention when checking then expires at the same local time")
    func springClockChange() throws {
        let deletedAt = try date(3, 25, 10, in: madrid)
        let note = TrashedNote.fixture(deletedAt: deletedAt)
        let expiry = try date(4, 1, 10, in: madrid)
        try #require(expiry.timeIntervalSince(deletedAt) == 7 * 86_400 - 3_600)

        #expect(!NoteTrash.isExpired(note, retention: .days7, now: expiry, calendar: madrid))
        #expect(NoteTrash.isExpired(note, retention: .days7, now: expiry.addingTimeInterval(1), calendar: madrid))
    }

    @Test("given a day of 23 or 25 hours when counting days left then still counts as one day")
    func daysLeftAcrossClockChange() throws {
        // Vencen el día siguiente al cambio de hora.
        let spring = TrashedNote.fixture(deletedAt: try date(3, 23, 10, in: madrid))
        let autumn = TrashedNote.fixture(deletedAt: try date(10, 19, 10, in: madrid))

        let springLeft = NoteTrash.daysLeft(
            for: spring, retention: .days7, now: try date(3, 29, 0, 30, in: madrid), calendar: madrid)
        let autumnLeft = NoteTrash.daysLeft(
            for: autumn, retention: .days7, now: try date(10, 25, 0, 30, in: madrid), calendar: madrid)

        #expect(springLeft == 1)
        #expect(autumnLeft == 1)
    }

    // MARK: - Orden y filtros

    @Test("given notes deleted at different times when sorting then the last deleted goes first (RF-23)")
    func sortsByDeletionDate() {
        let oldest = TrashedNote.fixture(.fixture(sequence: 9), deletedAt: .fixture)
        let middle = TrashedNote.fixture(.fixture(sequence: 1), deletedAt: .fixture.addingTimeInterval(1))
        let newest = TrashedNote.fixture(.fixture(sequence: 5), deletedAt: .fixture.addingTimeInterval(2))

        #expect(NoteTrash.sorted([middle, oldest, newest]) == [newest, middle, oldest])
    }

    @Test("given notes deleted at the same time when sorting then the last created goes first")
    func sortTieBreak() {
        let first = TrashedNote.fixture(.fixture(sequence: 1))
        let second = TrashedNote.fixture(.fixture(sequence: 2))
        let third = TrashedNote.fixture(.fixture(sequence: 3))

        #expect(NoteTrash.sorted([second, first, third]) == [third, second, first])
    }

    @Test("given notes around the expiry when filtering then visible and expired split them keeping the order")
    func visibleAndExpiredAreComplementary() throws {
        let now = Date.fixture
        let limit = try adding(days: -7, to: now, in: utc)
        let recent = TrashedNote.fixture(deletedAt: now)
        let past = TrashedNote.fixture(deletedAt: limit.addingTimeInterval(-1))
        let atLimit = TrashedNote.fixture(deletedAt: limit)
        let ancient = TrashedNote.fixture(deletedAt: limit.addingTimeInterval(-86_400))
        let notes = [recent, past, atLimit, ancient]

        let visible = NoteTrash.visible(in: notes, retention: .days7, now: now, calendar: utc)
        let expired = NoteTrash.expired(in: notes, retention: .days7, now: now, calendar: utc)

        #expect(visible == [recent, atLimit])
        #expect(expired == [past, ancient])
    }

    @Test("given never when filtering then every note is visible and none is expired")
    func neverShowsEverything() throws {
        let now = Date.fixture
        let notes = [
            TrashedNote.fixture(deletedAt: now),
            TrashedNote.fixture(deletedAt: try adding(days: -5_000, to: now, in: utc)),
        ]

        #expect(NoteTrash.visible(in: notes, retention: .never, now: now, calendar: utc) == notes)
        #expect(NoteTrash.expired(in: notes, retention: .never, now: now, calendar: utc).isEmpty)
    }
}
