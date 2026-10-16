#if canImport(Sparkle)
import Sparkle

/// Signed Sparkle updates, in the direct build only. The store build has no
/// Sparkle, so this compiles away there.
@MainActor
final class Updates {
    private var controller: SPUStandardUpdaterController?

    func start() {
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    }
}
#else
@MainActor
final class Updates {
    func start() {}
}
#endif
