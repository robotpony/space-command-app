import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// Preview at the right of a site's header: one button showing the next
/// action, so the header never changes width (docs/design/posts.md, Preview
/// as start and stop). Stopped, ▶ in Dim starts it. Starting, ⏹ in Sage
/// fades about once a second, and a click cancels; running, ⏹ fades slowly
/// (about 3 s), with an Amber dot while a later edit's build is broken, and
/// a click stops it. Failed, ▶ in Terracotta tries again. The server's
/// details are the Preview row of the site's card on Posts; right-click ›
/// Show Server Details goes there.
struct PreviewDeck: View {
    let site: HugoSite
    let posts: PostsController
    /// Its ▶ may ask about the site's preview config first: where the ask
    /// has room under it (a site's card, a post's detail).
    var asks = false
    /// The page the server opens: the site's home unless a post's (a post's
    /// detail, or the focus card when the focus is a post).
    var pagePath = ""
    @Environment(\.panelState) private var panel

    var body: some View {
        let state = posts.previewState(of: site)
        PlayButton(look: PlayButton.Look(state), broken: posts.previewRebuildError(of: site) != nil, action: press)
            .contextMenu {
                Button(posts.isPreviewing(site) ? "Stop Preview" : "Start Preview", action: press)
                if case .running(let server)? = state {
                    Button("Open Site") {
                        NSWorkspace.shared.open(HugoServer.pageURL(server: server, baseURL: site.baseURL, pagePath: pagePath))
                    }
                }
                Divider()
                Button("Show Server Details", action: showDetails)
                Button("Show Log") { HugoPreview.showLog(of: site.name) }
            }
            // The first failed start in a run opens the card by itself (189).
            .onChange(of: posts.detailsOpen(site), initial: true) { _, opens in
                if opens, posts.takeDetailsOpening(site) { showDetails() }
            }
            .padding(.vertical, -6)
    }

    private func press() {
        switch posts.previewState(of: site) {
        case nil:
            posts.startPreview(site, asks: asks, pagePath: pagePath)
        case .starting?, .running?:
            posts.stopPreview(site)
        case .failed?, .missing?:
            posts.stopPreview(site)
            posts.startPreview(site, asks: asks, pagePath: pagePath)
        }
    }

    private func showDetails() {
        withAnimation(Motion.open) { panel?.showServerDetails(site: site.name, ref: site.ref) }
    }
}

/// ▶ in Dim at rest, Sage under the pointer; ⏹ in Sage, fading, while the
/// server starts or runs; ▶ in Terracotta once it has failed.
struct PlayButton: View {
    enum Look: Equatable {
        case stopped, starting, running, failed

        init(_ state: HugoPreview.State?) {
            self = switch state {
            case nil: .stopped
            case .starting?: .starting
            case .running?: .running
            case .failed?, .missing?: .failed
            }
        }
    }

    let look: Look
    let broken: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let label = switch look {
        case .stopped: "Start Preview"
        case .starting: "Cancel Preview"
        case .running: broken ? "Stop Preview. The last change didn't build" : "Stop Preview"
        case .failed: "Preview couldn't start. Try again"
        }
        let colour = switch look {
        case .stopped: hovering ? Palette.sage : Palette.dim
        case .starting, .running: Palette.sage
        case .failed: Palette.terracotta
        }
        let stops = look == .starting || look == .running
        FadingSymbol(name: stops ? "stop.fill" : "play.fill", size: stops ? 10 : 12, colour: colour,
                     period: look == .starting ? 1 : look == .running ? 3 : nil)
            .frame(width: 24, height: 24)
            .overlay(alignment: .topTrailing) {
                if broken && look == .running {
                    Circle().fill(Palette.amber).frame(width: 6, height: 6).padding(2)
                }
            }
            .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
            .contentShape(.rect)
            .onHover { hovering = $0 }
            .onTapGesture(perform: action)
            .help(label)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// The site card's Preview row (docs/design/posts.md, Preview as start and
/// stop; Site info, line by line, 203): one line, the dot, the address (or
/// "Not running", or "Starting…"), and Show Log as an icon at its right.
/// The command, "Own command" and the start time are the address's tooltip.
/// A broken rebuild adds its Amber line under it; a failed start, the cause
/// in Terracotta, its details, then Copy · Add as Task.
struct PreviewRow: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            switch posts.previewState(of: site) {
            case nil:
                line {
                    Circle().strokeBorder(Palette.faint, lineWidth: 1.5).frame(width: 7, height: 7)
                    Text("Not running")
                        .foregroundStyle(Palette.faint)
                        .help("Runs " + posts.previewCommand(for: site))
                }
            case .starting?:
                line {
                    // Over a clear dot, so the line's baseline is the
                    // other states' (an NSView's reads as its top, which
                    // pulled Preview's label up to Live's).
                    Circle().fill(.clear).frame(width: 7, height: 7)
                        .overlay { FadingSymbol(name: "circle.fill", size: 7, colour: Palette.sage, period: 1) }
                    Text("Starting…")
                        .foregroundStyle(Palette.text)
                        .help(tooltip(nil))
                }
            case .running(let server)?:
                let address = HugoServer.pageURL(server: server, baseURL: site.baseURL)
                line {
                    Circle().fill(Palette.sage).frame(width: 7, height: 7)
                    PathLink(title: SiteDetails.host(address), help: tooltip(address), mono: false) {
                        NSWorkspace.shared.open(address)
                    }
                }
                if let broken = posts.previewRebuildError(of: site) {
                    BrokenBuild(errors: broken, folder: posts.previewFolder(of: site))
                }
            case .failed(let report)?, .missing(let report)?:
                line {
                    Circle().fill(Palette.terracotta).frame(width: 7, height: 7)
                    Text(PreviewNote.styled(report.line))
                        .foregroundStyle(Palette.terracotta)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HugoErrorDetails(report: report, close: {}, addTask: {}, showLog: showLog,
                                 showSettings: { state.showSiteSettings(site.ref) }, openPage: { page in
                                     let path = site.ref.path.isEmpty ? page.path : site.ref.path + "/" + page.path
                                     posts.open(RootPath(root: site.ref.root, path: path), line: page.line)
                                 }, startsFull: TaggedText.unfolds, inCard: true)
                    .padding(.top, 2)
                HStack(spacing: 14) {
                    LinkButton(title: copied ? "Copied" : "Copy", help: "Copy a report with the site, command, Hugo version and errors") {
                        copy(report)
                    }
                    LinkButton(title: "Add as Task", help: "Open a new task with this line. Nothing is written until you add it.") {
                        withAnimation(Motion.open) { posts.errorTask = (site.ref, report.plainLine) }
                    }
                }
                .padding(.top, 2)
            }
        }
        .font(Typeface.prose())
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The dot, then its words, then Show Log at the right.
    private func line(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 6) {
            content()
            Spacer(minLength: 0)
            IconButton(symbol: "doc.text", help: "Show Log", action: showLog)
        }
    }

    /// The address's tooltip: what a click opens, the command as run, then
    /// "Own command" when the site has its own, and when it started.
    private func tooltip(_ address: URL?) -> String {
        let run = posts.previewRun(of: site)
        var lines = address.map { ["Open \($0.absoluteString)", ""] } ?? []
        lines.append(run?.command ?? posts.previewCommand(for: site))
        if let started = run?.started {
            let at = "started at " + started.formatted(date: .omitted, time: .shortened)
            lines.append(Preferences.shared.previewCommands[site.ref] != nil ? "Own command · " + at : "S" + at.dropFirst())
        }
        return lines.joined(separator: "\n")
    }

    private func showLog() {
        HugoPreview.showLog(of: site.name)
    }

    private func copy(_ report: HugoReport) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report.copyText(clock: report.date.formatted(date: .omitted, time: .shortened)), forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            copied = false
        }
    }
}

/// Under the running server's address when a later edit didn't build (112),
/// in Amber: where, and that it's still serving the build before it. It goes
/// by itself once a later change builds.
struct BrokenBuild: View {
    let errors: [String]
    let folder: String

    var body: some View {
        let problem = HugoServer.problems(in: errors.joined(separator: "\n"), folder: folder).last
        let place = problem?.place.map { "\($0). " } ?? ""
        Text(PreviewNote.styled("The last change didn't build: " + (place.isEmpty ? (problem?.text ?? "") + ". " : place)
                                + "Still serving the build before it."))
            .font(Typeface.meta())
            .foregroundStyle(Palette.amber)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }
}

/// An SF Symbol that fades between full and about 55% opacity every
/// `period` seconds, with no echo; still under Reduce Motion, and with no
/// period. A `--snapshot` draws it at full. The fade is a layer animation that runs in the window server, so
/// a running preview costs nothing between frames (a TimelineView redrew
/// SwiftUI at the display's rate and held the app near 20% CPU per deck).
struct FadingSymbol: View {
    let name: String
    let size: CGFloat
    let colour: Color
    let period: Double?

    var body: some View {
        if period == nil {
            Image(systemName: name).font(.system(size: size)).foregroundStyle(colour)
        } else {
            FadeView(name: name, size: size, colour: colour, period: Motion.reduced ? nil : period)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

struct FadeView: NSViewRepresentable {
    let name: String
    let size: CGFloat
    let colour: Color
    let period: Double?

    func makeNSView(context: Context) -> Symbol { Symbol() }

    func updateNSView(_ view: Symbol, context: Context) {
        view.configure(name: name, size: size, colour: colour, period: period)
    }

    final class Symbol: NSImageView {
        private var shown: (name: String, size: CGFloat)?
        private var fading: Double??
        private var colour = Color.clear

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            imageScaling = .scaleNone
            imageAlignment = .alignCenter
            setContentHuggingPriority(.defaultLow, for: .horizontal)
            setContentHuggingPriority(.defaultLow, for: .vertical)
        }

        required init?(coder: NSCoder) { fatalError() }

        override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric) }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func configure(name: String, size: CGFloat, colour: Color, period: Double?) {
            self.colour = colour
            tint()
            if shown == nil || shown! != (name, size) {
                shown = (name, size)
                image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                    .withSymbolConfiguration(.init(pointSize: size, weight: .regular))
            }
            guard fading == nil || fading! != period, let layer else { return }
            fading = .some(period)
            layer.removeAnimation(forKey: "fade")
            layer.opacity = 1
            guard let period else { return }
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0.55
            fade.duration = period / 2
            fade.autoreverses = true
            fade.repeatCount = .infinity
            fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            fade.isRemovedOnCompletion = false
            layer.add(fade, forKey: "fade")
        }

        override func viewDidChangeEffectiveAppearance() {
            super.viewDidChangeEffectiveAppearance()
            tint()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // A layer leaving the window loses its animation: put it back.
            let period = fading ?? nil
            fading = nil
            if let shown { configure(name: shown.name, size: shown.size, colour: colour, period: period) }
        }

        private func tint() {
            effectiveAppearance.performAsCurrentDrawingAppearance {
                contentTintColor = NSColor(colour)
            }
        }
    }
}

/// Under a site's header: the ask about its preview config, and Add as
/// Task's card from the card's Preview row. A failed start's cause lives in
/// that row (docs/design/posts.md, Preview as start and stop).
struct PreviewNote: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    /// Under a site card's header; off on a project's health card, which pads its own.
    var inset = true

    var body: some View {
        Group {
            if let asking = posts.previewAsking, asking.site == site.ref {
                PreviewConfigAsk(site: site, config: asking.config, posts: posts)
            }
            if let task = posts.errorTask, task.site == site.ref {
                HugoErrorTaskCard(site: site, line: task.line, posts: posts)
            }
        }
        .font(Typeface.prose())
        .foregroundStyle(Palette.dim)
        .tint(Palette.sage)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, inset ? 12 : 0)
        .padding(.top, inset ? -4 : 0)
        .padding(.bottom, inset ? 8 : 0)
    }

    /// Whether it has anything to show: an ask or a task card.
    static func shows(_ site: HugoSite, posts: PostsController) -> Bool {
        posts.previewAsking?.site == site.ref || posts.errorTask?.site == site.ref
    }

    static let installHelp = URL(string: "https://space-command.ca/help/posts/#installing-hugo")!
    static let postsHelp = URL(string: "https://space-command.ca/help/posts/#preview")!

    /// A line with backticks marking code, in the code face at the note's size.
    static func styled(_ markdown: String) -> AttributedString {
        var note = (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
        for run in note.runs where run.inlinePresentationIntent?.contains(.code) == true {
            // The intent would draw it in the system's larger code face.
            note[run.range].inlinePresentationIntent = nil
            note[run.range].font = Typeface.code(byMeta: true)
        }
        return note
    }
}

/// "Preview with tools/hugo.preview.toml?", then Not Now · Use It.
struct PreviewConfigAsk: View {
    let site: HugoSite
    let config: String
    let posts: PostsController

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Preview with \(config)?")
                .font(Typeface.prose())
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            ChoiceRow(choices: [
                Choice(title: "Not Now", action: { posts.answerPreviewConfig(use: false, for: site) },
                       help: "Preview with the command for every site"),
                Choice(title: "Use It", action: { posts.answerPreviewConfig(use: true, for: site) },
                       help: "Set this site's Preview command in Settings › Sites"),
            ])
        }
    }
}

/// Publish asking first (questions 16 and 42): a draft with tasks open, or
/// one that's the focus. A focused draft can publish as is, keeping its
/// `#focus` (question 31: it can be meant), or end its focus in the same
/// write.
struct PublishWarning: View {
    let post: Post
    let posts: PostsController
    let open: Int
    let focus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(Typeface.prose())
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            ChoiceRow(choices: focus
                ? [Choice(title: "Publish As Is", help: "Publish, keeping its #focus") { done(); posts.publish(post) },
                   Choice(title: "Cancel") { done() },
                   Choice(title: "Publish and End Focus") { done(); posts.publishEndingFocus(post) }]
                : [Choice(title: "Cancel") { done() },
                   Choice(title: "Publish Anyway", help: "Publish with its tasks still open") { done(); posts.publish(post) }])
        }
    }

    /// "3 tasks still open in this post. Its title has #focus."
    private var text: String {
        [open > 0 ? "\(open) \(open == 1 ? "task" : "tasks") still open in this post." : nil,
         focus ? (post.titleFocus ? "Its title has #focus." : "This post is the focus.") : nil]
            .compactMap(\.self).joined(separator: " ")
    }

    private func done() { posts.publishAsking = nil }
}
