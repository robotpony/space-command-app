import AppKit
import Carbon.HIToolbox
import SpaceCommandCore
import SwiftUI

/// The clipboard transforms outside the panel (docs/architecture.md,
/// Clipboard tools): in the Services menu, which changes selected text in
/// place in any app, and on hotkeys, which change the clipboard in place.
/// Every hotkey ships unbound; Settings › Shortcuts sets them.
enum ClipboardTools {
    /// The transforms offered outside the panel, in the Services menu and
    /// Settings › Shortcuts. Markdown turns copied rich text into Markdown.
    static let transforms: [ClipTransform] = [.unwrap, .stripPrompts, .markdown, .plain, .typography, .verbatim, .slack, .notion]

    /// Changes what's on the clipboard in place. Beeps when there's no text
    /// there, or it's from a password manager.
    @MainActor static func transformClipboard(_ transform: ClipTransform) {
        let pasteboard = NSPasteboard.general
        guard let text = text(from: pasteboard, markdown: transform == .markdown) else { return NSSound.beep() }
        ClipboardController.write(transform.apply(to: text), to: pasteboard)
    }

    /// The text on a pasteboard, rich text as Markdown when asked. Nil for
    /// concealed or transient copies, which are never read.
    @MainActor static func text(from pasteboard: NSPasteboard, markdown: Bool) -> String? {
        let types = pasteboard.types ?? []
        if types.contains(where: { $0.rawValue == "org.nspasteboard.ConcealedType" || $0.rawValue == "org.nspasteboard.TransientType" }) {
            return nil
        }
        if markdown, let rich = ClipboardController.attributed(from: pasteboard) {
            return ClipFormats.markdown(ClipboardController.runs(rich))
        }
        return pasteboard.string(forType: .string)
    }
}

/// The Services menu's provider: each message is one transform, on the
/// selected text, returned in its place (`NSServices` in the Info.plist).
/// AppKit sends these on the main thread.
@MainActor
final class ClipboardServices: NSObject {
    private func run(_ transform: ClipTransform, _ pasteboard: NSPasteboard,
                     _ error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let text = ClipboardTools.text(from: pasteboard, markdown: transform == .markdown) else {
            error.pointee = "Space Command couldn't read the selected text." as NSString
            return
        }
        pasteboard.clearContents()
        pasteboard.setString(transform.apply(to: text), forType: .string)
    }

    @objc func unwrap(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.unwrap, pasteboard, error)
    }

    @objc func stripPrompts(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.stripPrompts, pasteboard, error)
    }

    @objc func markdown(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.markdown, pasteboard, error)
    }

    @objc func plain(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.plain, pasteboard, error)
    }

    @objc func typography(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.typography, pasteboard, error)
    }

    @objc func verbatim(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.verbatim, pasteboard, error)
    }

    @objc func slack(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.slack, pasteboard, error)
    }

    @objc func notion(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.notion, pasteboard, error)
    }
}

/// A key and its modifiers, as recorded and as shown (`⌃⌥U`).
struct Shortcut: Codable, Hashable {
    var keyCode: UInt32
    /// Carbon modifier flags (`cmdKey`, `optionKey`, ...).
    var modifiers: UInt32
    /// The key's character, for showing it.
    var key: String

    var display: String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text + key.uppercased()
    }

    /// From a key press, when it has ⌘, ⌃ or ⌥: a bare key or ⇧ alone would
    /// take that key from every app.
    init?(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        guard carbon & UInt32(cmdKey | optionKey | controlKey) != 0 else { return nil }
        keyCode = UInt32(event.keyCode)
        modifiers = carbon
        key = event.charactersIgnoringModifiers ?? "?"
    }
}

/// Global hotkeys, through Carbon's `RegisterEventHotKey`, which works in
/// both builds without Accessibility. Each transform's shortcut is kept in
/// the app's preferences; none is set until you set it.
@MainActor @Observable
final class HotKeys {
    static let shared = HotKeys()

    private(set) var shortcuts: [ClipTransform: Shortcut] {
        didSet {
            let stored = Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.rawValue, $0.value) })
            UserDefaults.app.set(try? JSONEncoder().encode(stored), forKey: Self.key)
        }
    }

    @ObservationIgnored private var registered: [ClipTransform: EventHotKeyRef] = [:]
    @ObservationIgnored private var handler: EventHandlerRef?
    private static let key = "shortcuts.clipboard"
    private static let signature: OSType = 0x5343_4D44 // 'SCMD'

    private init() {
        let stored = UserDefaults.app.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode([String: Shortcut].self, from: $0) } ?? [:]
        shortcuts = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in
            ClipTransform(rawValue: key).map { ($0, value) }
        })
    }

    /// At launch: listens for presses and registers every saved shortcut.
    func start() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let index = Int(id.id)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard ClipTransform.allCases.indices.contains(index) else { return }
                    ClipboardTools.transformClipboard(ClipTransform.allCases[index])
                }
            }
            return noErr
        }, 1, &spec, nil, &handler)
        for transform in shortcuts.keys { register(transform) }
    }

    /// Sets a transform's shortcut, or (nil) clears it. Returns false when
    /// the system or another app already has that one.
    @discardableResult
    func set(_ shortcut: Shortcut?, for transform: ClipTransform) -> Bool {
        unregister(transform)
        let previous = shortcuts[transform]
        shortcuts[transform] = shortcut
        guard shortcut != nil else { return true }
        // One transform per shortcut.
        for (other, existing) in shortcuts where other != transform && existing == shortcut {
            unregister(other)
            shortcuts[other] = nil
        }
        if register(transform) { return true }
        shortcuts[transform] = previous
        if previous != nil { register(transform) }
        return false
    }

    @discardableResult
    private func register(_ transform: ClipTransform) -> Bool {
        guard handler != nil, let shortcut = shortcuts[transform],
              let index = ClipTransform.allCases.firstIndex(of: transform) else { return false }
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        registered[transform] = ref
        return true
    }

    private func unregister(_ transform: ClipTransform) {
        if let ref = registered.removeValue(forKey: transform) { UnregisterEventHotKey(ref) }
    }
}

/// A shortcut field: click to record, press the keys, Esc to cancel,
/// Delete to clear.
struct ShortcutRecorder: View {
    let transform: ClipTransform
    @State private var recording = false
    @State private var monitor: Any?
    @State private var taken = false
    private var hotKeys: HotKeys { .shared }

    var body: some View {
        HStack(spacing: 6) {
            if taken {
                Text("In use elsewhere")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button(recording ? "Type a shortcut…" : hotKeys.shortcuts[transform]?.display ?? "Record Shortcut") {
                recording ? stop() : start()
            }
            .font(hotKeys.shortcuts[transform] == nil || recording ? .body : .body.monospaced())
            .frame(minWidth: 130)
            if hotKeys.shortcuts[transform] != nil, !recording {
                Button {
                    hotKeys.set(nil, for: transform)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Clear the shortcut")
                .accessibilityLabel("Clear the shortcut")
            }
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        taken = false
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            switch Int(event.keyCode) {
            case kVK_Escape:
                stop()
            case kVK_Delete, kVK_ForwardDelete:
                hotKeys.set(nil, for: transform)
                stop()
            default:
                guard let shortcut = Shortcut(event) else { return nil }
                taken = !hotKeys.set(shortcut, for: transform)
                stop()
            }
            return nil
        }
    }

    private func stop() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

/// Settings › Shortcuts: a hotkey for each clipboard transform, none set
/// until you set one.
struct ShortcutsSettings: View {
    var body: some View {
        Form {
            Section {
                ForEach(ClipboardTools.transforms, id: \.self) { transform in
                    LabeledContent {
                        ShortcutRecorder(transform: transform)
                    } label: {
                        Text(transform.title)
                        Text(Self.detail(transform))
                    }
                }
            } header: {
                Text("Clipboard")
            } footer: {
                Text("Each changes what's on your clipboard in place, ready to paste. They're also in the Services menu, for selected text.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(height: 520)
    }

    static func detail(_ transform: ClipTransform) -> String {
        switch transform {
        case .unwrap: "Joins hard-wrapped lines and removes the common indent."
        case .stripPrompts: "Drops `$ ` from the start of each line."
        case .markdown: "Copied rich text as Markdown, links kept."
        case .plain: "Markdown's marks taken out."
        case .typography: "Curly quotes, dashes, arrows and ellipses, outside code."
        case .verbatim: "Every character kept, as a fenced code block."
        case .slack: "Slack's format: bold headings, *bold*, _italic_."
        case .notion: "Obsidian's links, embeds and callouts made plain, the app's tags removed."
        }
    }
}
