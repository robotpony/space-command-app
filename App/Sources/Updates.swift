#if canImport(Sparkle)
import Observation
import Sparkle

/// Signed Sparkle updates, in the direct build only. The store build has no
/// Sparkle, so this compiles away there.
@MainActor @Observable
final class Updates {
    private var controller: SPUStandardUpdaterController?
    private let channels = Channels()

    /// Settings › General shows its Updates rows only when this is true.
    let isAvailable = true

    func start() {
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: channels, userDriverDelegate: nil)
        automaticallyChecks = controller?.updater.automaticallyChecksForUpdates ?? true
    }

    var automaticallyChecks = true {
        didSet { controller?.updater.automaticallyChecksForUpdates = automaticallyChecks }
    }

    func checkNow() {
        controller?.checkForUpdates(nil)
    }
}

/// A beta takes the appcast's `beta` channel as well as its releases; any
/// other build sees only the releases (`docs/architecture.md`, A keyed beta first).
private final class Channels: NSObject, SPUUpdaterDelegate {
    func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        BuildInfo.isBeta ? ["beta"] : []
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
