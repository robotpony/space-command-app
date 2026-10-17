#if canImport(Sparkle)
import Observation
import Sparkle

/// Signed Sparkle updates, in the direct build only. The store build has no
/// Sparkle, so this compiles away there.
@MainActor @Observable
final class Updates {
    private var controller: SPUStandardUpdaterController?

    /// Settings › General shows its Updates rows only when this is true.
    let isAvailable = true

    func start() {
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        automaticallyChecks = controller?.updater.automaticallyChecksForUpdates ?? true
    }

    var automaticallyChecks = true {
        didSet { controller?.updater.automaticallyChecksForUpdates = automaticallyChecks }
    }

    func checkNow() {
        controller?.checkForUpdates(nil)
    }
}
#else
@MainActor
final class Updates {
    let isAvailable = false
    var automaticallyChecks = false

    func start() {}
    func checkNow() {}
}
#endif
