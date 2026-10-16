import AppKit

// Command-line modes run without building any SwiftUI scene: a PasteButton reads the
// pasteboard as soon as it's created, which would muddle what each mode tests.
setlinebuf(stdout)
let args = CommandLine.arguments
if args.count > 1 {
    Task { @MainActor in
        if args.contains("--status") { for line in await status() { print(line) } }
        if args.contains("--types") { print(types()) }
        if args.contains("--read") { print(programmaticRead()) }
        exit(0)
    }
    dispatchMain()
} else {
    ClipboardSpikeApp.main()
}
