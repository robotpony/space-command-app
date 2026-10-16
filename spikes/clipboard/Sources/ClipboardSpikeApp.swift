import AppKit
import SwiftUI

// Spike: clipboard privacy on macOS 26, with the developer preview turned on for this
// app only: `defaults write ca.space-command.spike.clipboard EnablePasteboardPrivacyDeveloperPreview -bool yes`.
// Nothing here prints what's on the clipboard, only its length and types.
//
//   ClipboardSpike --status   access behaviour, change count, and pattern detection (shouldn't prompt)
//   ClipboardSpike --types    the type list, as a concealed-type check would read it
//   ClipboardSpike --read     a programmatic read of the text (should prompt under Ask)
//   ClipboardSpike            a window: ⌘V, and a programmatic read from a button

@MainActor let pasteboard = NSPasteboard.general

@MainActor func behavior() -> String {
    switch pasteboard.accessBehavior {
    case .default: "default"
    case .ask: "ask"
    case .alwaysAllow: "alwaysAllow"
    case .alwaysDeny: "alwaysDeny"
    @unknown default: "unknown"
    }
}

@MainActor func status() async -> [String] {
    var lines = ["access behavior: \(behavior())", "change count: \(pasteboard.changeCount)"]
    do {
        let names: [PartialKeyPath<NSPasteboard.DetectedValues>: String] = [
            \.probableWebURL: "web URL", \.probableWebSearch: "web search", \.number: "number",
        ]
        nonisolated(unsafe) let board = NSPasteboard.general // detection runs off the main actor
        let found = try await board.detectedPatterns(for: Set(names.keys))
        lines.append("detected patterns: \(found.compactMap { names[$0] }.sorted())")
    } catch {
        lines.append("detect patterns FAILED: \(error.localizedDescription)")
    }
    return lines
}

@MainActor func types() -> String {
    let list = pasteboard.types?.map(\.rawValue) ?? []
    let concealed = list.contains("org.nspasteboard.ConcealedType") || list.contains("org.nspasteboard.TransientType")
    return "types (\(list.count)): \(list.prefix(6).joined(separator: ", "))\(list.count > 6 ? ", …" : ""); concealed or transient: \(concealed)"
}

@MainActor func programmaticRead() -> String {
    let text = pasteboard.string(forType: .string)
    return "programmatic read: \(text.map { "\($0.count) characters" } ?? "nil (denied or no text)"); behavior now \(behavior())"
}

struct ClipboardSpikeApp: App {
    var body: some Scene {
        Window("Clipboard Spike", id: "main") { PasteView() }
            .defaultSize(width: 520, height: 360)
    }
}

struct PasteView: View {
    @State private var log: [String] = []
    @FocusState private var focused: Bool
    @State private var field = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Answer every alert with Don't Allow Paste, and note its step.").bold()
                Text("1. Wait 5 seconds")
                Text("2. Click Box A, press ⌘V")
                Text("3. Click Box B, press ⌘V")
                Text("4. Click Box C, press ⌘V")
                Text("5. Click Read Programmatically")
            }
            .font(.callout)
            Text("Box A · SwiftUI onPasteCommand")
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(focused ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.1))
                .focusable()
                .focused($focused)
                .onPasteCommand(of: [.plainText]) { providers in
                    note("A: ⌘V received, loading…")
                    for provider in providers {
                        _ = provider.loadObject(ofClass: NSString.self) { text, _ in
                            let count = (text as? String)?.count
                            Task { @MainActor in note("A: ⌘V paste: \(count.map { "\($0) characters" } ?? "nil"); behavior \(behavior())") }
                        }
                    }
                }
            AppKitPasteBox { line in note(line) }
                .frame(maxWidth: .infinity, minHeight: 44)
            TextField("Box C · a plain system text field", text: $field)
                .textFieldStyle(.roundedBorder)
                .onChange(of: field) { _, value in note("C: text field now holds \(value.count) characters; behavior \(behavior())") }
            HStack {
                // No PasteButton: it reads the pasteboard when created, and under the privacy preview
                // that deadlocked behind the access alert and crashed the app (see ARCHITECTURE.md).
                Button("5 · Read Programmatically") { note("Read button pressed, reading…"); note(programmaticRead()) }
                Button("Status") { Task { for line in await status() { note(line) } } }
            }
            ScrollView {
                Text(log.joined(separator: "\n"))
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .onAppear { note("window appeared; behavior \(behavior()), change count \(pasteboard.changeCount)") }
    }

    private func note(_ line: String) {
        let stamped = "\(Date.now.formatted(.dateTime.hour().minute().second())) \(line)"
        print(stamped)
        log.append(stamped)
    }
}

/// Box B: the AppKit way. `paste(_:)` runs inside the ⌘V event and reads the pasteboard
/// synchronously, which is what Apple calls "user originated and paste related".
struct AppKitPasteBox: NSViewRepresentable {
    let note: @MainActor (String) -> Void

    func makeNSView(context: Context) -> PasteTarget {
        let view = PasteTarget()
        view.note = note
        return view
    }

    func updateNSView(_ view: PasteTarget, context: Context) { view.note = note }

    final class PasteTarget: NSView {
        var note: (@MainActor (String) -> Void)?
        override var acceptsFirstResponder: Bool { true }
        override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self); needsDisplay = true }
        override func becomeFirstResponder() -> Bool { needsDisplay = true; return true }
        override func resignFirstResponder() -> Bool { needsDisplay = true; return true }

        @objc func paste(_ sender: Any?) {
            note?("B: paste(_:) received, reading…")
            let text = NSPasteboard.general.string(forType: .string)
            note?("B: ⌘V paste: \(text.map { "\($0.count) characters" } ?? "nil"); behavior \(behavior())")
        }

        override func draw(_ dirtyRect: NSRect) {
            let first = window?.firstResponder === self
            (first ? NSColor.controlAccentColor.withAlphaComponent(0.15) : NSColor.secondaryLabelColor.withAlphaComponent(0.1)).setFill()
            bounds.fill()
            let label = "Box B · AppKit paste(_:)" as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.labelColor]
            let size = label.size(withAttributes: attrs)
            label.draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2), withAttributes: attrs)
        }
    }
}
