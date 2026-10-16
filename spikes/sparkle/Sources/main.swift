import AppKit
import Sparkle

// Spike: Sparkle updates for the direct build, from a local feed.
//
//   SparkleSpike --version             print the bundle version and quit
//   SparkleSpike --background [secs]   check in the background, as the real app would on
//                                       its schedule; with automatic updates on, Sparkle
//                                       downloads the update and installs it when we quit
//   SparkleSpike                        a menu bar item with Check for Updates…, to see the UI

setlinebuf(stdout)
let info = Bundle.main.infoDictionary ?? [:]
let appVersion = "\(info["CFBundleShortVersionString"] ?? "?") (\(info["CFBundleVersion"] ?? "?"))"
let args = CommandLine.arguments
if args.contains("--version") { print(appVersion); exit(0) }

/// Logs what Sparkle decides, so the background path can be followed from a shell.
final class Log: NSObject, SPUUpdaterDelegate {
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) { print("found \(item.displayVersionString) (\(item.versionString))") }
    func updaterDidNotFindUpdate(_ updater: SPUUpdater) { print("no update") }
    func updater(_ updater: SPUUpdater, didDownloadUpdate item: SUAppcastItem) { print("downloaded \(item.versionString)") }
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock: @escaping () -> Void) -> Bool {
        print("will install \(item.versionString) on quit"); return false
    }
    func updater(_ updater: SPUUpdater, didAbortWithError error: any Error) { print("aborted: \(error.localizedDescription)") }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let log = Log()
    lazy var controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: log, userDriverDelegate: nil)
    var item: NSStatusItem?

    func applicationDidFinishLaunching(_ note: Notification) {
        print("running \(appVersion) from \(Bundle.main.bundlePath)")
        if let i = args.firstIndex(of: "--background") {
            let seconds = args.dropFirst(i + 1).first.flatMap(Double.init) ?? 8
            controller.updater.checkForUpdatesInBackground()
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { NSApp.terminate(nil) }
            return
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "Sparkle \(appVersion)"
        let menu = NSMenu()
        let check = NSMenuItem(title: "Check for Updates…", action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "")
        check.target = controller
        menu.addItem(check)
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        self.item = item
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
