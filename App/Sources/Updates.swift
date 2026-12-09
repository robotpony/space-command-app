import Foundation

/// Whether this build is a beta: a release made by `tools/release.sh`, which
/// stamps `SCBeta` into `Info.plist`. A beta also takes Sparkle's `beta`
/// channel.
enum BuildInfo {
    static let isBeta = Bundle.main.infoDictionary?["SCBeta"] as? String == "YES"
}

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
        // Every build has no SUEnableAutomaticChecks in Info.plist, so
        // Sparkle asks the user on the second launch (docs/architecture.md,
        // Update checks are opt-in); the privacy page promises it. Betas ask
        // like a release (Bruce, 2026-12-08).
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
