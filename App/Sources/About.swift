import AppKit
import SpaceCommandCore
import SwiftUI

/// About is the app's own window, in its palette (docs/design/settings.md, About).
/// Type sits on the panel's scale, a step up since it's read once.
struct AboutView: View {
    @State private var copied = false
    @State private var acknowledgementsOpen = CommandLine.arguments.contains("--acknowledgements")

    private static let info = Bundle.main.infoDictionary
    private static let version = (info?["CFBundleShortVersionString"] as? String ?? "?") + debugTag

    /// " Debug" after the version in a Debug build, so it's told apart from
    /// a Release one (the user, question 82). Snapshots leave it out, since
    /// they're drawn for the help pages and the site.
    static let debugTag: String = {
        #if DEBUG
        CommandLine.arguments.contains("--snapshot") ? "" : " Debug"
        #else
        ""
        #endif
    }()
    private static let build = info?["CFBundleVersion"] as? String ?? "?"

    /// The top CHANGELOG entry, bundled with the app.
    private static let whatsNew: ChangelogEntry? = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        .flatMap { ChangelogEntry.whatsNew(in: $0) }

    /// What the app is built on, with their licences.
    private static let acknowledgements: [(name: String, licence: String)] = {
        var all = [("GRDB.swift", "MIT")]
        #if canImport(Sparkle)
        all.append(("Sparkle", "MIT"))
        #endif
        return all
    }()

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                AppMarkImage()
                    .frame(width: 56, height: 56)
                Text("Space Command")
                    .font(Typeface.ui(20, weight: .semibold))
                    .foregroundStyle(Palette.text)
                    .padding(.top, 6)
                versionButton
                #if LICENSING
                if Licensing.on { AboutLicenceLine() }
                #endif
            }
            blurb
            if let whatsNew = Self.whatsNew, !whatsNew.items.isEmpty {
                WhatsNew(entry: whatsNew)
            }
            HStack(spacing: 18) {
                AboutLink(title: "Website", url: URL(string: "https://space-command.ca/")!)
                AboutLink(title: "Help", url: AppMenu.helpURL)
                AboutLink(title: "Changelog", url: URL(string: "https://space-command.ca/changelog/")!)
                AboutLink(title: "Privacy", url: URL(string: "https://space-command.ca/privacy.html")!)
            }
            acknowledgementsLine
            // The flag is drawn larger than the line so it reads, and
            // nudged down onto the baseline.
            Text("© 2026 Bruce Alderson · Built in Canada \(Text("🇨🇦").font(.system(size: 16)).baselineOffset(-2))")
                .font(Typeface.ui(11))
                .foregroundStyle(Palette.faint)
        }
        .multilineTextAlignment(.center)
        // Clears the stripe.
        .padding(EdgeInsets(top: 38, leading: 22, bottom: 18, trailing: 22))
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) { AboutStripe() }
        // A way out that doesn't rely on clicking away, under the stripe.
        .overlay(alignment: .topLeading) { CloseLight().padding(.top, 20).padding(.leading, 8) }
        .background(Palette.base)
    }

    /// Click to copy, then it says so for a moment.
    private var versionButton: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("\(Self.version) (\(Self.build))", forType: .string)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
        } label: {
            Text(copied ? "Copied" : "Version \(Self.version) (\(Self.build))")
                .font(Typeface.ui(12))
                .monospacedDigit()
                .foregroundStyle(Palette.dim)
        }
        .buttonStyle(.plain)
        .help("Copy the version")
    }

    /// From the site: the first sentence in Text, the rest in Dim, then
    /// who it's for, as its own short paragraph.
    private var blurb: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("""
                \(Text("Your projects already live in plain text.").fontWeight(.semibold).foregroundStyle(Palette.text)) \
                \(Text("Space Command reads your notes, plans, and TODO lists, then shows you the one thing to do next. Nothing leaves your Mac. No account, no cloud, and no tracking.").foregroundStyle(Palette.dim))
                """)
            Text("Made for people who work in Markdown and plain text, with tools like Obsidian, Hugo, VS Code, and Git. If your to-do list is already a text file, this is for you.")
                .foregroundStyle(Palette.dim)
        }
        .font(Typeface.ui(13))
        .lineSpacing(13 * 0.45 - 3)
        // Left-aligned at the card's width below, sharing its left edge:
        // centred body text left each line's start to be hunted for.
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// One quiet line that opens in place.
    private var acknowledgementsLine: some View {
        VStack(spacing: 6) {
            Button("Acknowledgements") { acknowledgementsOpen.toggle() }
                .help(acknowledgementsOpen ? "Hide the acknowledgements" : "Show the software Space Command is built with")
                .buttonStyle(.plain)
                .font(Typeface.ui(12))
                .foregroundStyle(Palette.dim)
            if acknowledgementsOpen {
                VStack(spacing: 3) {
                    ForEach(Self.acknowledgements, id: \.name) { item in
                        HStack(spacing: 16) {
                            Text(item.name).fontWeight(.semibold)
                            Spacer()
                            Text(item.licence)
                        }
                    }
                }
                .font(Typeface.ui(11.5))
                .foregroundStyle(Palette.dim)
                .frame(width: 200)
            }
        }
    }
}

/// Recently added features, or the top CHANGELOG entry, on a card, its
/// items in SF Mono like the changelog itself.
private struct WhatsNew: View {
    let entry: ChangelogEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.title)
                .font(Typeface.ui(12, weight: .semibold))
                .foregroundStyle(Palette.dim)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(entry.items.prefix(4), id: \.self) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("•")
                        Text(item).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .font(Typeface.mono(12))
            .lineSpacing(2)
            .foregroundStyle(Palette.text)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .background(Palette.surface, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.edge))
    }
}

private struct AboutLink: View {
    let title: String
    let url: URL

    var body: some View {
        Button(title) {
            // About stays open behind the browser.
            (NSApp.keyWindow as? TransientWindow)?.stayOpen()
            NSWorkspace.shared.open(url)
        }
            .help("Open \(url.absoluteString)")
            .buttonStyle(.plain)
            .font(Typeface.ui(13, weight: .semibold))
            .foregroundStyle(Palette.sage)
    }
}

/// The red stoplight: the system's small utility-window close button, as
/// the panel's, which closes the window it's in, as Esc does (⌘W in
/// Settings). Coloured while that window is key. A click anywhere in its
/// 24×24 closes too.
struct CloseLight: NSViewRepresentable {
    var hint = "Close (Esc)"

    final class Light: NSView {
        let close = NSWindow.standardWindowButton(.closeButton, for: [.titled, .closable, .utilityWindow])!
        private static let side: CGFloat = 24

        override init(frame: NSRect) {
            super.init(frame: frame)
            close.target = self
            close.action = #selector(closeClicked)
            close.isEnabled = true
            close.setAccessibilityLabel("Close")
            addSubview(close)
        }

        required init?(coder: NSCoder) { fatalError() }

        override var intrinsicContentSize: NSSize { NSSize(width: Self.side, height: Self.side) }

        override func layout() {
            super.layout()
            close.setFrameOrigin(NSPoint(x: (bounds.width - close.frame.width) / 2,
                                         y: (bounds.height - close.frame.height) / 2))
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        // Around the light, the view takes the click itself.
        override func mouseDown(with event: NSEvent) {}

        override func mouseUp(with event: NSEvent) {
            if bounds.contains(convert(event.locationInWindow, from: nil)) { closeClicked() }
        }

        @objc private func closeClicked() { window?.close() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            guard let window else { return }
            for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(keyChanged), name: name, object: window)
            }
        }

        @objc private func keyChanged() { close.needsDisplay = true }
    }

    func makeNSView(context: Context) -> Light { Light() }

    func updateNSView(_ view: Light, context: Context) {
        view.close.toolTip = hint
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: Light, context: Context) -> CGSize? {
        nsView.intrinsicContentSize
    }
}

/// The teaser site's stripe across About's and Settings' top edge, 16pt
/// thick: Moss, Amber, Clay and Terracotta blocks at each end of a long
/// Sage bar.
struct AboutStripe: View {
    /// The panel's is thinner, 6 pt with 12 pt blocks.
    var height: CGFloat = 16
    var block: CGFloat = 24

    var body: some View {
        let ends = [Palette.stripe.moss, Palette.stripe.amber, Palette.stripe.clay, Palette.stripe.terracotta]
        HStack(spacing: 0) {
            ForEach(ends.indices, id: \.self) { ends[$0].frame(width: block) }
            Palette.stripe.sage
            ForEach(ends.indices.reversed(), id: \.self) { ends[$0].frame(width: block) }
        }
        .frame(height: height)
    }
}
