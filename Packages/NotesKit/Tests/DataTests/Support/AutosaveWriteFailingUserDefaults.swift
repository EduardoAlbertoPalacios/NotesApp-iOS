import Foundation

/// Descarta lo que se escribe en "isAutosaveEnabled": simula que no se puede guardar el ajuste.
/// `@unchecked Sendable`: no añade estado propio y `UserDefaults` es seguro entre hilos.
final class AutosaveWriteFailingUserDefaults: UserDefaults, @unchecked Sendable {
    override func set(_ value: Bool, forKey defaultName: String) {
        guard defaultName != "isAutosaveEnabled" else { return }
        super.set(value, forKey: defaultName)
    }

    override func set(_ value: Any?, forKey defaultName: String) {
        guard defaultName != "isAutosaveEnabled" else { return }
        super.set(value, forKey: defaultName)
    }
}
