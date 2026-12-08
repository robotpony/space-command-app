import AppKit
import Combine
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// Where the demo's way out leads: a free beta key in a beta build, until
/// selling starts, else a licence (`docs/design/licensing/proposal.md` ›
/// The demo).
enum DemoLinks {
    static let buy = URL(string: "https://space-command.ca/buy/")!
    /// Where a beta key was asked for. The beta page is gone (version 1 is
    /// free, 2026-12-08), so it's the download page until version 2.
    static let betaSignup = URL(string: "https://space-command.ca/download/")!

    static var wayOut: (title: String, url: URL) {
        BuildInfo.isBeta ? ("Get a Beta Key…", betaSignup) : ("Buy a Licence…", buy)
    }

    /// "a beta key" or "a licence", for "followed with …".
    static var key: String { BuildInfo.isBeta ? "a beta key" : "a licence" }
}

/// The board's line after the demo's one project: "33 more projects,
/// followed with a licence". A click lists them by name, each with Follow
/// Instead, then the way out in Sage. It's closed again on the next visit,
/// like the Since line.
struct DemoMore: View {
    let demo: Library.Demo
    let library: Library
    /// `--unfold` starts it open, for `--snapshot`.
    @State private var open = Self.unfolded
    @State private var hovering = false

    private static var unfolded: Bool {
        #if DEBUG
        CommandLine.arguments.contains("--unfold")
        #else
        false
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(Motion.open) { open.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Text("\(demo.others.count) more \(demo.others.count == 1 ? "project" : "projects"), followed with \(DemoLinks.key)")
                        .lineLimit(2)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .rotationEffect(.degrees(open ? 90 : 0))
                    Spacer(minLength: 0)
                }
                .font(Typeface.control())
                .foregroundStyle(hovering ? Palette.text : Palette.dim)
                .frame(minHeight: 28)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(open ? "Fold the other projects" : "Show the projects the demo doesn't follow")
            .accessibilityValue(open ? "Shown" : "Folded")
            if open {
                ForEach(demo.others, id: \.ref) { project in
                    HStack(spacing: 8) {
                        Text(project.project.name)
                            .font(Typeface.body(.medium))
                            .foregroundStyle(Palette.dim)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 8)
                        Button("Follow Instead") { withAnimation(Motion.open) { library.follow(project.ref) } }
                            .buttonStyle(.plain)
                            .font(Typeface.control(.semibold))
                            .foregroundStyle(Palette.sage)
                            .help(demo.followed.flatMap { library.snapshot?.project($0)?.project.name }
                                .map { "Follow \(project.project.name) in place of \($0)" } ?? "Follow \(project.project.name)")
                    }
                    .frame(minHeight: 26)
                }
                let way = DemoLinks.wayOut
                Button(way.title) { NSWorkspace.shared.open(way.url) }
                    .buttonStyle(.plain)
                    .font(Typeface.control(.semibold))
                    .foregroundStyle(Palette.sage)
                    .frame(minHeight: 28)
                    .help("Open \(way.url.host() ?? way.url.absoluteString)")
            }
        }
        .padding(.horizontal, 12)
    }
}

/// A project the demo doesn't follow, reached from a Reveal link: its name
/// and health, "Not followed in the demo", Follow Instead and the way out.
/// Nothing else of it shows, and nothing of it is hidden from the board.
struct UnfollowedCard: View {
    let unfollowed: Library.Unfollowed
    let library: Library
    @Environment(\.friendlyDate) private var dates

    var body: some View {
        let status = ProjectStatus.text(unfollowed.health, plan: nil, dates: dates)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Circle()
                    .fill(unfollowed.health.map { TasksView.colour(TaskList.tone($0)) } ?? .clear)
                    .frame(width: 7, height: 7)
                Text(unfollowed.project.project.name)
                    .font(Typeface.body(.semibold))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("Not Now") { withAnimation(Motion.open) { library.unfollowed = nil } }
                    .buttonStyle(.plain)
                    .font(Typeface.control())
                    .foregroundStyle(Palette.dim)
            }
            Text(status.text)
                .font(Typeface.meta())
                .monospacedDigit()
                .foregroundStyle(status.stale ? Palette.amber : Palette.faint)
                .lineLimit(1)
            Text("Not followed in the demo. The demo follows one project; \(DemoLinks.key) follows all of them.")
                .font(Typeface.prose())
                .foregroundStyle(Palette.dim)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 14) {
                Button("Follow Instead") { withAnimation(Motion.open) { library.follow(unfollowed.project.ref) } }
                    .help("Follow \(unfollowed.project.project.name) in place of the project the demo follows now")
                let way = DemoLinks.wayOut
                Button(way.title) { NSWorkspace.shared.open(way.url) }
                    .help("Open \(way.url.host() ?? way.url.absoluteString)")
            }
            .buttonStyle(.plain)
            .font(Typeface.control(.semibold))
            .foregroundStyle(Palette.sage)
            .frame(minHeight: 24)
        }
        .padding(12)
        .background(Palette.surface, in: .rect(cornerRadius: 12))
    }
}

/// Under the focus card on Today, Projects, Tasks and Posts, never
/// Clipboard (`docs/design/licensing/proposal.md` › 12, A banner and the
/// title): the beta's line in its last week, else, in the demo, a Sage card
/// naming the project it follows, which ✕ hides for the rest of the day.
/// When the chosen project isn't here the card turns Amber, under the beta's
/// line if that shows too, and has no ✕ until another is picked.
struct DemoBanner: View {
    let library: Library
    /// Hourly, so a card closed yesterday comes back and a beta's last week shows.
    @State private var now = Date.now
    private let hourly = Timer.publish(every: 3600, on: .main, in: .common).autoconnect()

    var body: some View {
        let beta = BetaBanner.shows(on: now)
        VStack(alignment: .leading, spacing: 12) {
            if beta { BetaBanner() }
            if let demo = library.demo, let followed = demo.followed,
               let name = library.snapshot?.project(followed)?.project.name {
                if demo.fellBackFrom != nil || !(beta || Self.closed(on: now)) {
                    card(demo, following: name)
                }
            }
        }
        .onReceive(hourly) { now = $0 }
    }

    /// Closed with ✕ today.
    static func closed(on date: Date) -> Bool {
        Preferences.shared.demoCardClosed.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false
    }

    private func card(_ demo: Library.Demo, following name: String) -> some View {
        let fellBack = demo.fellBackFrom
        let tint = fellBack != nil ? Palette.amber : Palette.sage
        let more = demo.others.count
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Group {
                    if let fellBack {
                        Text("\(Text(fellBack).fontWeight(.semibold)) isn't here any more. The demo follows \(Text(name).fontWeight(.semibold)) for now.")
                    } else {
                        let rest = more > 0 ? " \(more) more \(more == 1 ? "is" : "are") listed on All projects." : ""
                        Text("The demo follows one project, \(Text(name).fontWeight(.semibold)), and your loose notes.\(rest)")
                    }
                }
                .font(Typeface.prose())
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if fellBack == nil {
                    Button {
                        withAnimation(Motion.open) { Preferences.shared.demoCardClosed = .now; now = .now }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Palette.faint)
                            .frame(width: 24, height: 24)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help("Hide until tomorrow")
                    .accessibilityLabel("Hide until tomorrow")
                }
            }
            HStack(spacing: 14) {
                chooser(demo, following: name)
                let way = DemoLinks.wayOut
                Button(way.title) { NSWorkspace.shared.open(way.url) }
                    .buttonStyle(.plain)
                    .help("Open \(way.url.host() ?? way.url.absoluteString)")
            }
            .font(Typeface.control(.semibold))
            .foregroundStyle(Palette.sage)
            .frame(minHeight: 24)
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 9)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(Palette.surface)
                RoundedRectangle(cornerRadius: 10).fill(tint.opacity(fellBack != nil ? 0.12 : 0.10))
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(tint.opacity(fellBack != nil ? 0.35 : 0.30)))
        .accessibilityElement(children: .contain)
    }

    /// Choose Another…: every other project, by name, to follow instead.
    /// Falling back, the project followed for now is offered too, to keep it.
    @ViewBuilder private func chooser(_ demo: Library.Demo, following name: String) -> some View {
        if !demo.others.isEmpty || demo.fellBackFrom != nil {
            Menu {
                if demo.fellBackFrom != nil, let followed = demo.followed {
                    Button("Keep \(name)") { withAnimation(Motion.open) { library.follow(followed) } }
                    if !demo.others.isEmpty { Divider() }
                }
                ForEach(demo.others, id: \.ref) { project in
                    Button(project.project.name) { withAnimation(Motion.open) { library.follow(project.ref) } }
                }
            } label: {
                Text("Choose Another…").foregroundStyle(Palette.sage)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Pick the project the demo follows")
        }
    }
}

/// The small "Demo" after every tab's scope title, Clipboard's too
/// (proposal §12, A banner and a chip): it stays when ✕ hides the card, and
/// pressing it brings the card back. Amber when the demo falls back.
struct DemoChip: View {
    var fellBack = false
    /// After the card is brought back: Clipboard goes to Today.
    var then: () -> Void = {}
    @State private var hovering = false

    var body: some View {
        let tint = fellBack ? Palette.amber : Palette.sage
        Button {
            withAnimation(Motion.open) { Preferences.shared.demoCardClosed = nil }
            then()
        } label: {
            Text("Demo")
                .font(Typeface.ui(10.5, weight: .semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 7)
                .padding(.vertical, 1)
                .background(tint.opacity(hovering ? 0.12 : 0), in: .capsule)
                .overlay(Capsule().strokeBorder(tint.opacity(fellBack ? 0.45 : 0.4)))
                .frame(minHeight: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovering = $0 }
        .help(fellBack ? "The demo's project isn't here: show what it follows" : "Show what the demo follows")
        .accessibilityLabel(fellBack ? "Demo, following another project for now" : "Demo")
        .accessibilityHint("Shows what the demo follows")
    }
}
