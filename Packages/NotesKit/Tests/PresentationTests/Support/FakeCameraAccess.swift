import Synchronization

@testable import Presentation

/// Permiso de cámara fijo, sin `AVCaptureDevice` (spec 010, RF-11).
final class FakeCameraAccess: CameraAccess {
    private let isGranted: Bool
    private let requests = Mutex(0)

    init(isGranted: Bool = true) {
        self.isGranted = isGranted
    }

    /// Veces que se pidió acceso.
    var requestCount: Int {
        requests.withLock { $0 }
    }

    func requestAccess() async -> Bool {
        requests.withLock { $0 += 1 }
        return isGranted
    }
}
