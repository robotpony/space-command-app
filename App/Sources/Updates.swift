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

    @ObservationIgnored private var watching: NSKeyValueObservation?

    func start() {
        Self.askAgainOnce()
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: channels, userDriverDelegate: nil)
        // Every build has no SUEnableAutomaticChecks in Info.plist, so
        // Sparkle asks the user on the second launch (docs/architecture.md,
        // Update checks are opt-in); the privacy page promises it. Betas ask
        // like a release (Bruce, 2026-12-08). Only read here, never written
        // back: writing it, even as false, is an answer, and Sparkle then
        // never asks.
        guard let updater = controller?.updater else { return }
        checks = updater.automaticallyChecksForUpdates
        // Sparkle's own question sets it too.
        watching = updater.observe(\.automaticallyChecksForUpdates) { [weak self] updater, _ in
            MainActor.assumeIsolated { self?.checks = updater.automaticallyChecksForUpdates }
        }
    }

    /// Builds before 0.173.2 wrote "off" at launch before Sparkle could ask,
    /// so nobody was asked. An "off" from then is cleared, once, so Sparkle
    /// asks; it never turns checks on by itself.
    private static func askAgainOnce() {
        let defaults = UserDefaults.standard
        let done = "SCUpdateQuestionReset"
        guard !defaults.bool(forKey: done) else { return }
        defaults.set(true, forKey: done)
        if defaults.object(forKey: "SUEnableAutomaticChecks") as? Bool == false {
            defaults.removeObject(forKey: "SUEnableAutomaticChecks")
        }
    }

    private var checks = false

    /// Settings › General › Updates' toggle: a change there is the user's answer.
    var automaticallyChecks: Bool {
        get { checks }
        set {
            checks = newValue
            controller?.updater.automaticallyChecksForUpdates = newValue
        }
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
