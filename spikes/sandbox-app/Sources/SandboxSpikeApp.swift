import SwiftUI

// Spike: prove a signed build runs sandboxed with the App Store entitlements.
// `--selftest` prints the checks and quits, so the build can be verified from a shell.

@main
struct SandboxSpikeApp: App {
    init() {
        if CommandLine.arguments.contains("--selftest") {
            for line in SandboxCheck.report() { print(line) }
            exit(SandboxCheck.isSandboxed ? 0 : 1)
        }
    }

    var body: some Scene {
        MenuBarExtra("Sandbox Spike", systemImage: "shippingbox") {
            ForEach(SandboxCheck.report(), id: \.self) { Text($0) }
            Divider()
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
    }
}

enum SandboxCheck {
    static var isSandboxed: Bool {
        ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
    }

    static func report() -> [String] {
        let realHome = getpwuid(getuid()).flatMap { String(validatingCString: $0.pointee.pw_dir) } ?? "?"
        let projects = URL(filePath: realHome).appending(path: "projects")
        let canList = (try? FileManager.default.contentsOfDirectory(atPath: projects.path)) != nil
        return [
            "sandboxed: \(isSandboxed)",
            "container home: \(NSHomeDirectory())",
            "can list ~/projects without a grant: \(canList)",
        ]
    }
}
