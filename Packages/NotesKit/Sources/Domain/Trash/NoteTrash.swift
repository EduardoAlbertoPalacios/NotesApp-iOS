import Foundation

/// Reglas de tiempo de la papelera (spec 014, plan D-7).
public enum NoteTrash {
    /// La última eliminada primero (RF-23). A igual fecha, la creada después primero.
    public static func sorted(_ notes: [TrashedNote]) -> [TrashedNote] {
        notes.sorted { lhs, rhs in
            if lhs.deletedAt != rhs.deletedAt {
                return lhs.deletedAt > rhs.deletedAt
            }
            return lhs.note.sequence > rhs.note.sequence
        }
    }

    /// Lleva en la papelera más tiempo que el plazo. Con "Nunca" no vence ninguna.
    public static func isExpired(
        _ note: TrashedNote, retention: TrashRetention, now: Date, calendar: Calendar = .current
    ) -> Bool {
        guard let expiry = expiry(of: note, retention: retention, calendar: calendar) else { return false }
        return now > expiry
    }

    public static func expired(
        in notes: [TrashedNote], retention: TrashRetention, now: Date, calendar: Calendar = .current
    ) -> [TrashedNote] {
        notes.filter { isExpired($0, retention: retention, now: now, calendar: calendar) }
    }

    /// Las que muestra y cuenta la papelera (RF-65).
    public static func visible(
        in notes: [TrashedNote], retention: TrashRetention, now: Date, calendar: Calendar = .current
    ) -> [TrashedNote] {
        notes.filter { !isExpired($0, retention: retention, now: now, calendar: calendar) }
    }

    /// Días de calendario entre hoy y el día en que vence, o `nil` con "Nunca" (RF-25). Nunca es
    /// negativo ni supera el plazo, aunque se atrase el reloj del dispositivo (CL-12).
    public static func daysLeft(
        for note: TrashedNote, retention: TrashRetention, now: Date, calendar: Calendar = .current
    ) -> Int? {
        guard let days = retention.days,
            let expiry = expiry(of: note, retention: retention, calendar: calendar)
        else { return nil }
        let left =
            calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: expiry)
            ).day ?? days
        return min(max(left, 0), days)
    }

    private static func expiry(of note: TrashedNote, retention: TrashRetention, calendar: Calendar) -> Date? {
        guard let days = retention.days else { return nil }
        return calendar.date(byAdding: .day, value: days, to: note.deletedAt)
    }
}
