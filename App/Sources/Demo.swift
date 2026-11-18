import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// Where the demo's way out leads: a free beta key in a beta build, until
/// selling starts, else a licence (`docs/design/licensing/proposal.md` ›
/// The demo).
enum DemoLinks {
    static let buy = URL(string: "https://space-command.ca/buy/")!
    /// The beta signup form, where a free beta key is asked for.
    static let betaSignup = URL(string: "https://space-command.ca/pricing/#beta")!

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
