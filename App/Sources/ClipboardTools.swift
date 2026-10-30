import AppKit
import Carbon.HIToolbox
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The clipboard transforms outside the panel (docs/architecture.md,
/// Clipboard tools): in the Services menu, which changes selected text in
/// place in any app, and on hotkeys, which change the clipboard in place.
/// Every hotkey ships unbound; Settings sets each beside what it does: the
/// panel's and Quiet Mode's on General, the transforms' on Clipboard.
enum ClipboardTools {
    /// The transforms offered outside the panel, in the Services menu and
    /// Settings › Clipboard. Markdown turns copied rich text into Markdown.
    static let transforms: [ClipTransform] = [.unwrap, .unindent, .stripPrompts, .markdown, .plain, .typography, .verbatim, .slack, .notion,
                                              .cleanLink]

    /// Changes what's on the clipboard in place. Beeps when there's no text
    /// there, or it's from a password manager.
    @MainActor static func transformClipboard(_ transform: ClipTransform) {
        let pasteboard = NSPasteboard.general
        guard let text = text(from: pasteboard, markdown: transform == .markdown) else { return NSSound.beep() }
        ClipboardController.write(apply(transform, to: text), to: pasteboard)
    }

    /// `transform` on `text` outside the panel, in the Markdown chip's
    /// style; Unindent in the mode the copy suggests.
    @MainActor static func apply(_ transform: ClipTransform, to text: String) -> String {
        transform.apply(to: text, style: ClipboardController.markdownStyle,
                        unindent: ClipAnalysis.of(text, unindentMode: Preferences.shared.unindentMode).unindent,
                        linkParameters: Preferences.shared.linkParameters)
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
        pasteboard.setString(ClipboardTools.apply(transform, to: text), forType: .string)
    }

    @objc func unwrap(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.unwrap, pasteboard, error)
    }

    @objc func unindent(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.unindent, pasteboard, error)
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

    @objc func cleanLink(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        run(.cleanLink, pasteboard, error)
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
        // A named key (Space) as written; a character in capitals.
        return text + (key.count > 1 ? key : key.uppercased())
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

/// What a global hotkey does: shows or hides the panel, turns Quiet Mode
/// on or off, or runs a clipboard transform.
enum HotKeyAction: Hashable {
    case panel
    case quietMode
    case clipboard(ClipTransform)

    static let all: [HotKeyAction] = [.panel, .quietMode] + ClipboardTools.transforms.map { .clipboard($0) }

    /// How it's kept in the preferences: `panel`, or the transform's name.
    var key: String {
        switch self {
        case .panel: "panel"
        case .quietMode: "quietMode"
        case .clipboard(let transform): transform.rawValue
        }
    }

    init?(key: String) {
        if key == "panel" { self = .panel } else if key == "quietMode" { self = .quietMode } else if let transform = ClipTransform(rawValue: key) { self = .clipboard(transform) } else { return nil }
    }

    /// Carbon's id for it.
    var id: UInt32 { UInt32(Self.all.firstIndex(of: self) ?? 0) }
}

/// Global hotkeys, through Carbon's `RegisterEventHotKey`, which works in
/// both builds without Accessibility. Each action's shortcut is kept in the
/// app's preferences; none is set until you set it.
@MainActor @Observable
final class HotKeys {
    static let shared = HotKeys()

    private(set) var shortcuts: [HotKeyAction: Shortcut] {
        didSet {
            let stored = Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.key, $0.value) })
            UserDefaults.app.set(try? JSONEncoder().encode(stored), forKey: Self.key)
        }
    }

    /// Shows or hides the panel, for the panel's hotkey.
    @ObservationIgnored var togglePanel: () -> Void = {}
    @ObservationIgnored private var registered: [HotKeyAction: EventHotKeyRef] = [:]
    @ObservationIgnored private var handler: EventHandlerRef?
    // The name it had when only the clipboard took hotkeys; panel's key joins them.
    private static let key = "shortcuts.clipboard"
    private static let signature: OSType = 0x5343_4D44 // 'SCMD'

    private init() {
        let stored = UserDefaults.app.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode([String: Shortcut].self, from: $0) } ?? [:]
        shortcuts = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in
            HotKeyAction(key: key).map { ($0, value) }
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
                    guard HotKeyAction.all.indices.contains(index) else { return }
                    HotKeys.shared.run(HotKeyAction.all[index])
                }
            }
            return noErr
        }, 1, &spec, nil, &handler)
        for action in shortcuts.keys { register(action) }
    }

    private func run(_ action: HotKeyAction) {
        switch action {
        case .panel: togglePanel()
        case .quietMode: Preferences.shared.quietMode.toggle()
        case .clipboard(let transform): ClipboardTools.transformClipboard(transform)
        }
    }

    /// Sets an action's shortcut, or (nil) clears it. Returns false when
    /// the system or another app already has that one.
    @discardableResult
    func set(_ shortcut: Shortcut?, for action: HotKeyAction) -> Bool {
        unregister(action)
        let previous = shortcuts[action]
        shortcuts[action] = shortcut
        // Clearing the panel's may take the hidden menu bar icon's last other way in.
        defer { Preferences.shared.checkMenuBarIcon() }
        guard shortcut != nil else { return true }
        // One action per shortcut.
        for (other, existing) in shortcuts where other != action && existing == shortcut {
            unregister(other)
            shortcuts[other] = nil
        }
        if register(action) { return true }
        shortcuts[action] = previous
        if previous != nil { register(action) }
        return false
    }

    @discardableResult
    private func register(_ action: HotKeyAction) -> Bool {
        guard handler != nil, let shortcut = shortcuts[action] else { return false }
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: action.id)
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        registered[action] = ref
        return true
    }

    private func unregister(_ action: HotKeyAction) {
        if let ref = registered.removeValue(forKey: action) { UnregisterEventHotKey(ref) }
    }
}

/// A shortcut field: click to record, press the keys, Esc to cancel,
/// Delete to clear.
struct ShortcutRecorder: View {
    let action: HotKeyAction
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
            Button(recording ? "Type a shortcut…" : hotKeys.shortcuts[action]?.display ?? "Record Shortcut") {
                recording ? stop() : start()
            }
            .help(recording ? "Press the keys for the shortcut" : "Click to record a shortcut")
            .font(hotKeys.shortcuts[action] == nil || recording ? .body : .body.monospaced())
            .frame(minWidth: 130)
            if hotKeys.shortcuts[action] != nil, !recording {
                Button {
                    hotKeys.set(nil, for: action)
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
                hotKeys.set(nil, for: action)
                stop()
            default:
                guard let shortcut = Shortcut(event) else { return nil }
                taken = !hotKeys.set(shortcut, for: action)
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

/// Settings › Clipboard: Copies, then a line per chip, its description as
/// its tooltip, with its hotkey and a switch that hides the chip only
/// (Services and hotkeys stay, since you set those up on purpose).
/// Unindent, Markdown and Clean Link open their own options under their
/// line with ▸ (docs/design/settings.md, Settings regroup, B). All on by
/// default.
struct ClipboardSettings: View {
    let library: Library
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Keep copies while the panel is closed", group: "Copies", also: "history"),
        SettingsEntry("Squash clipboard copies", group: "Copies", also: "clipboard history clear copies roll off rolled off automatic auto delay clean up draft in progress today"),
        SettingsEntry("Chips and their shortcuts", group: "Chips", also: "shortcut hotkey services transforms"),
        SettingsEntry("Unindent", group: "Chips", also: "indent flush"),
        SettingsEntry("Markdown styles", group: "Chips", also: "markdown"),
        SettingsEntry("Clean Link", group: "Chips", also: "tracking utm url"),
        SettingsEntry("Save copies to", group: "References", also: "references reference file save"),
        SettingsEntry("All copies save to", group: "References", also: "reference file folder agent map"),
    ]
    @Bindable private var prefs = Preferences.shared
    /// Clean Link's list as typed, so a trailing comma survives until the next name.
    @State private var linkDraft = Preferences.shared.linkParameters.joined(separator: ", ")
    /// The chips whose options are open under their line; all of them with
    /// `--unfold`, for --snapshot.
    @State private var open: Set<ClipTransform> = {
        #if DEBUG
        if CommandLine.arguments.contains("--unfold") { return ClipboardSettings.withOptions }
        #endif
        return []
    }()

    /// The chips with options of their own.
    private static let withOptions: Set<ClipTransform> = [.cleanLink, .unindent, .markdown]

    var body: some View {
        Form {
            Section(settings: "Copies") {
                Toggle(isOn: $prefs.keepCopiesClosed) {
                    Text("Keep copies while the panel is closed")
                    Text(prefs.keepCopiesClosed && NSPasteboard.general.accessBehavior != .alwaysAllow
                         ? "Needs Allow in Paste from Other Apps: without it, macOS would ask on every copy. Until then, copies show only while the panel is open."
                         : "Copies made with the panel hidden are listed when you open it. Needs Allow in Paste from Other Apps.").font(SettingsType.note)
                }
                if prefs.keepCopiesClosed, NSPasteboard.general.accessBehavior != .alwaysAllow {
                    HStack {
                        Spacer()
                        Button("Open System Settings") { ClipboardController.openPasteSettings() }
                            .help("Open Paste from Other Apps in System Settings")
                    }
                }
                Picker(selection: $prefs.squashCopies) {
                    ForEach(ClearFinished.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("Squash clipboard copies")
                    Text("Copies leave the Clipboard tab, counted from when each was copied. Your newest copy, an open one, and one with questions still to answer stay. Today's Draft in progress line goes on the same delay, counted from your last edit.").font(SettingsType.note)
                }
            }
            Section {
                ForEach(ClipTransform.allCases, id: \.self) { transform in
                    chipRow(transform)
                    if open.contains(transform) { options(transform) }
                }
            } header: { Group {
                Text("Chips")
            }.font(SettingsType.header)
            } footer: { Group {
                Text("Off hides the chip only; its shortcut and Services entry still work.")
                    .font(SettingsType.caption)
                    .foregroundStyle(.secondary)
            }.font(SettingsType.note)
            }
            Section(settings: "References") {
                LabeledContent {
                    TextField("Save copies to", text: $prefs.referencesFile, prompt: Text(IndexSettings.defaultReferenceFile))
                        .labelsHidden()
                        .font(SettingsType.mono)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 180)
                } label: {
                    Text("Save copies to")
                    Text("In each project's top folder, never read for tasks. You're asked before it's made.").font(SettingsType.note)
                }
                allCopiesFolder
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    /// Where All copies saves: the one granted folder's top, shown, or with
    /// several a choice of them, "Ask" until Save as Reference picks one.
    @ViewBuilder private var allCopiesFolder: some View {
        let roots = library.roots
        let file = Preferences.shared.referencesName
        if roots.count == 1 {
            LabeledContent {
                Text(WelcomeView.abbreviated(roots[0].info.url.appending(path: file)))
                    .font(SettingsType.mono)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            } label: {
                Text("All copies save to")
                Text("Saving from All copies, agent maps among them, goes to your folder's top.").font(SettingsType.note)
            }
        } else if roots.count > 1 {
            Picker(selection: Binding(get: { prefs.referencesFolder.flatMap { id in roots.contains { $0.id == id } ? id : nil } },
                                      set: { prefs.referencesFolder = $0 })) {
                Text("Ask").tag(RootID?.none)
                ForEach(roots) { root in
                    Text(WelcomeView.abbreviated(root.info.url.appending(path: file))).tag(Optional(root.id))
                }
            } label: {
                Text("All copies save to")
                Text("Saving from All copies, agent maps among them, goes to a folder's top. Ask picks one at the first save.").font(SettingsType.note)
            }
        }
    }

    /// One line: ▸ for a chip with options, its name (described in its
    /// tooltip), its hotkey where it has one, and its switch.
    private func chipRow(_ transform: ClipTransform) -> some View {
        HStack(spacing: 8) {
            if Self.withOptions.contains(transform) {
                Button {
                    withAnimation(Motion.open) {
                        if open.contains(transform) { open.remove(transform) } else { open.insert(transform) }
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .rotationEffect(.degrees(open.contains(transform) ? 90 : 0))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help(open.contains(transform) ? "Hide \(transform.title)'s options" : "Show \(transform.title)'s options")
                .accessibilityLabel("\(transform.title) options")
                .accessibilityValue(open.contains(transform) ? "Shown" : "Hidden")
            } else {
                Color.clear.frame(width: 24, height: 24)
            }
            Text(transform.title)
                .help(Self.detail(transform))
            Spacer(minLength: 8)
            if ClipboardTools.transforms.contains(transform) {
                ShortcutRecorder(action: .clipboard(transform))
            }
            Toggle(transform.title, isOn: shows(transform))
                .labelsHidden()
                .toggleStyle(.checkbox)
        }
        .help(Self.detail(transform))
    }

    /// A chip's own options, under its line.
    @ViewBuilder private func options(_ transform: ClipTransform) -> some View {
        switch transform {
        case .unindent:
            Toggle(isOn: $prefs.unindentByDefault) {
                Text("On by default")
                Text("A copy with an indent, blank lines at its ends or trailing spaces opens with Unindent on. Off, it's on only for a copy started mid-line.").font(SettingsType.note)
            }
            .padding(.leading, 32)
            Picker(selection: $prefs.unindentMode) {
                // The chip's names (question 66).
                ForEach(UnindentMode.allCases, id: \.self) { mode in
                    Text(mode.title)
                }
            } label: {
                Text("Starts at")
                Text("Flush takes every line to the margin. Unindent takes out the indent all lines share, and Unindent ↳ the one the lines after the first share. Click the chip to step through them.").font(SettingsType.note)
            }
            .padding(.leading, 32)
        case .markdown:
            ForEach(MarkdownStyle.allCases, id: \.self) { style in
                HStack {
                    Text(style.title)
                    Spacer()
                    Toggle(style.title, isOn: uses(style))
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                        .disabled(prefs.markdownStyles == [style])
                }
                .padding(.leading, 32)
            }
            Text("The chip's menu lists the styles that are on.")
                .font(SettingsType.caption)
                .foregroundStyle(.secondary)
                .padding(.leading, 32)
        case .cleanLink:
            // The list runs long, so the field takes the row's width under its label.
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Takes out")
                        Text("Separated by commas. A name ending in * matches any that start with it.")
                            .font(SettingsType.note)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Restore Defaults") { linkDraft = LinkCleaner.defaults.joined(separator: ", ") }
                        .disabled(prefs.linkParameters == LinkCleaner.defaults)
                }
                TextField("Tracking in links", text: $linkDraft, prompt: Text("utm_*, fbclid"), axis: .vertical)
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .font(SettingsType.mono)
                    .lineLimit(2...4)
                    .onChange(of: linkDraft) { _, typed in
                        prefs.linkParameters = typed.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }
                    }
            }
            .padding(.leading, 32)
        default:
            EmptyView()
        }
    }

    private func shows(_ transform: ClipTransform) -> Binding<Bool> {
        Binding(get: { !prefs.hiddenTransforms.contains(transform) },
                set: { on in
                    if on { prefs.hiddenTransforms.remove(transform) } else { prefs.hiddenTransforms.insert(transform) }
                })
    }

    private func uses(_ style: MarkdownStyle) -> Binding<Bool> {
        Binding(get: { prefs.markdownStyles.contains(style) },
                set: { on in
                    if on { prefs.markdownStyles.insert(style) } else if prefs.markdownStyles != [style] { prefs.markdownStyles.remove(style) }
                })
    }

    static func detail(_ transform: ClipTransform) -> String {
        switch transform {
        case .cleanLink: "Takes tracking (utm_ and the like) out of a copied link, before Open and Copy."
        case .unindent: "Takes out an indent (the one every line shares, the one after the first line, or all of it), blank lines at the ends and trailing spaces."
        case .unwrap: "Joins hard-wrapped lines and spaces the blocks between them."
        case .stripPrompts: "Drops `$ ` from the start of each line."
        case .markdown: "Copied rich text as Markdown, links kept, in the style picked in the chip's menu."
        case .plain: "Markdown's marks taken out."
        case .typography: "Curly quotes, dashes, arrows and ellipses, outside code."
        case .verbatim: "Every character kept, as a fenced code block."
        case .slack: "Slack's format: bold headings, *bold*, _italic_."
        case .notion: "Obsidian's links, embeds and callouts made plain, the app's tags removed."
        }
    }
}
