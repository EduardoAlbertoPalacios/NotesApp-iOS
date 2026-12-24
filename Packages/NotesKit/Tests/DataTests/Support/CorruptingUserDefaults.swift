import Foundation

/// Guarda otro valor cuando se escribe "days7": simula una escritura fallida a medias.
/// `@unchecked Sendable`: no añade estado propio y `UserDefaults` es seguro entre hilos.
final class CorruptingUserDefaults: UserDefaults, @unchecked Sendable {
    override func set(_ value: Any?, forKey defaultName: String) {
        super.set(value as? String == "days7" ? "corrupto" : value, forKey: defaultName)
    }
}
