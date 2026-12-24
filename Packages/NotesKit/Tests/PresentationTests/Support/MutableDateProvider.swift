import Common
import Foundation
import Synchronization

/// Fecha que la prueba cambia, para simular el paso del tiempo con la pantalla abierta.
final class MutableDateProvider: DateProvider {
    private let date: Mutex<Date>

    init(_ date: Date = .fixture) {
        self.date = Mutex(date)
    }

    func now() -> Date {
        date.withLock { $0 }
    }

    func set(_ newDate: Date) {
        date.withLock { $0 = newDate }
    }
}
