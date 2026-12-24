import Domain
import Foundation

extension Date {
    /// Mediodía del día de `Date.fixture` en el calendario del dispositivo, el que usa `NoteTrash`:
    /// lejos de la medianoche, para que contar días no dependa de la zona del simulador.
    static let trashNow = Calendar.current.startOfDay(for: .fixture).addingTimeInterval(12 * 3_600)

    /// La misma hora, `days` días de calendario después (antes, si es negativo).
    func addingDays(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: self) ?? self
    }
}

extension TrashedNote {
    /// Nota que entró en la papelera hace `daysAgo` días, contando desde `Date.trashNow`.
    static func fixture(
        _ title: String, daysAgo: Int, image: NoteImage? = nil, isPinned: Bool = false
    ) -> TrashedNote {
        TrashedNote(
            note: .fixture(
                title: title,
                blocks: image.map { [.image($0), .text("")] } ?? [.text("Contenido")],
                isPinned: isPinned),
            deletedAt: Date.trashNow.addingDays(-daysAgo))
    }
}
