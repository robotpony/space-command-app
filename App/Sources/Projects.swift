import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

// Projects are scopes of Tasks (docs/design/panel.md, Three tabs): All
// projects is the momentum board, and a project's scope opens with its
// health and plan progress (docs/design/projects.md).

extension TasksController {
    /// A project's health dot for the scope menu: Moss, or Amber when
    /// anything needs a look. Vaults have no health yet, so no dot.
    func healthImage(scope name: String) -> NSImage? {
        guard let snapshot = library.snapshot,
              case .project(let ref)? = TaskList.scopes(in: snapshot).first(where: { $0.name == name })?.scope,
              let health = snapshot.health[ref] else { return nil }
        return Self.dot(TasksView.colour(TaskList.tone(health)))
    }

    private static func dot(_ colour: Color) -> NSImage {
        let image = NSImage(size: NSSize(width: 12, height: 12), flipped: false) { rect in
            NSColor(colour).setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 2.5, dy: 2.5)).fill()
            return true
        }
        return image
    }

    /// A project's `PLAN.md`, at its top.
    func plan(of project: RootPath) -> Plan? {
        let path = project.path.isEmpty ? "PLAN.md" : "\(project.path)/PLAN.md"
        return library.snapshot?.plans[RootPath(root: project.root, path: path)].flatMap { $0.total > 0 ? $0 : nil }
    }
}

/// How a project's health reads: short phrases, coloured by tone.
enum HealthPhrase {
    static func text(_ signal: HealthSignal, dates: FriendlyDate) -> String {
        switch signal {
        case .recency(let last, let stale): recency(last, stale: stale, dates: dates)
        case .docDrift(let doc, _, _): "\(doc) may be out of date"
        case .missingSetup(let files): "No " + ListFormatter.localizedString(byJoining: files).replacingOccurrences(of: " and ", with: " or ")
        }
    }

    /// "Active 3 days ago", or "Active on Mar 18th" past the relative range.
    /// Past the stale threshold, "Quiet since Aug 3rd", with the year only
    /// when it isn't this one.
    static func recency(_ date: Date, stale: Bool, dates: FriendlyDate, now: Date = .now) -> String {
        if stale {
            let thisYear = Calendar.current.isDate(date, equalTo: now, toGranularity: .year)
            return "Quiet since \(dates.absolute(date, withYear: !thisYear))"
        }
        return dates.isRelative(date, now: now) ? "Active \(dates.relative(date, now: now))" : "Active on \(dates.absolute(date))"
    }

    /// The current phase and its progress, or that the plan is done.
    static func plan(_ plan: Plan) -> String {
        guard let phase = plan.currentPhase else { return "Plan complete" }
        return "\(phase.name) · \(phase.done) of \(phase.total)"
    }
}

/// When you last looked at each project, by its folder: when you last
/// opened or left its scope. A project with activity since shows its name
/// in full on the board. Until a project has been looked at, the first
/// launch with this stands in, so nothing is news on day one.
enum ProjectLooks {
    private static let lookedKey = "projects.looked"
    private static let sinceKey = "projects.lookedSince"
    static let keys = [lookedKey, sinceKey]

    static func lastLooked(_ folder: String) -> Date {
        let defaults = UserDefaults.app
        if let seconds = (defaults.dictionary(forKey: lookedKey) as? [String: Double])?[folder] {
            return Date(timeIntervalSince1970: seconds)
        }
        if defaults.object(forKey: sinceKey) == nil { defaults.set(Date.now.timeIntervalSince1970, forKey: sinceKey) }
        return Date(timeIntervalSince1970: defaults.double(forKey: sinceKey))
    }

    static func look(_ folder: String, at date: Date = .now) {
        var looked = UserDefaults.app.dictionary(forKey: lookedKey) as? [String: Double] ?? [:]
        looked[folder] = date.timeIntervalSince1970
        UserDefaults.app.set(looked, forKey: lookedKey)
    }

    static func hasNews(_ folder: String, health: ProjectHealth?) -> Bool {
        guard let last = health?.lastActivity else { return false }
        return last > lastLooked(folder)
    }
}

/// A project's scope opens with its health and plan progress, on a raised
/// card, above its items.
struct ProjectSummary: View {
    let project: RootPath
    let tasks: TasksController
    @Environment(\.friendlyDate) private var dates

    var body: some View {
        let health = tasks.library.snapshot?.health[project]
        let plan = tasks.plan(of: project)
        if health != nil || plan != nil {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(health?.signals ?? [], id: \.self) { signal in
                    HStack(spacing: 7) {
                        Circle().fill(TasksView.colour(signal.tone)).frame(width: 7, height: 7)
                        Text(HealthPhrase.text(signal, dates: dates))
                            .font(Typeface.ui(12))
                            .foregroundStyle(Palette.text)
                    }
                }
                if let plan {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(HealthPhrase.plan(plan))
                            .font(Typeface.ui(12))
                            .foregroundStyle(Palette.dim)
                        ProgressBar(fraction: plan.currentPhase.map { Double($0.done) / Double($0.total) } ?? 1)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.raised, in: .rect(cornerRadius: 12))
            .onAppear(perform: look)
            .onDisappear(perform: look)
        }
    }

    private func look() {
        ProjectLooks.look(tasks.library.folder(of: project))
    }
}

/// A thin Moss bar, for plan progress.
private struct ProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.overlay)
                Capsule().fill(Palette.moss).frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 4)
        .accessibilityElement()
        .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
    }
}

/// All projects: every project in one card, busiest first, each with its
/// health dot and its plan's current phase, or when it was last active.
/// Clicking one opens its scope. ⌘F matches a name or a folder.
struct ProjectBoard: View {
    let state: PanelState
    let tasks: TasksController
    @Environment(\.friendlyDate) private var dates

    struct Row: Identifiable {
        var name: String
        var ref: RootPath
        var folder: String
        var health: ProjectHealth?
        var plan: Plan?
        var news: Bool
        var id: String { "\(ref.root)/\(ref.path)" }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                TodaysFocus(state: state, tasks: tasks)
                if let snapshot = tasks.library.snapshot {
                    let rows = rows(snapshot)
                    if rows.isEmpty {
                        EmptyNote(text: state.query.isEmpty ? "No projects yet." : "No projects match.")
                    } else {
                        // The bars share one scale, so a busy week reads as busy beside the others.
                        let tallest = max(rows.flatMap { $0.health?.weeks ?? [] }.max() ?? 0, 1)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(rows) { row in
                                BoardRow(row: row, tallest: tallest, dates: dates) { state.setScope(row.name) }
                            }
                        }
                        .padding(.vertical, 4)
                        .background(Palette.surface, in: .rect(cornerRadius: 12))
                    }
                } else {
                    EmptyNote(text: "Reading your folders…")
                }
            }
            // Room for the focus card's glow, which the scroll view clips.
            .padding(.vertical, 8)
        }
        .scrollIndicators(.never)
        .padding(.top, -8)
    }

    private func rows(_ snapshot: IndexSnapshot) -> [Row] {
        let query = state.query.trimmingCharacters(in: .whitespaces)
        let rows = TaskList.scopes(in: snapshot).compactMap { entry -> Row? in
            guard case .project(let ref) = entry.scope else { return nil }
            let root = snapshot.roots.first { $0.id == ref.root }?.name ?? ""
            let folder = ref.path.isEmpty ? root : "\(root)/\(ref.path)"
            let health = snapshot.health[ref]
            return Row(name: entry.name, ref: ref, folder: folder, health: health, plan: tasks.plan(of: ref),
                       news: ProjectLooks.hasNews(tasks.library.folder(of: ref), health: health))
        }
        // Busiest first: activity in the last four weeks, then the latest.
        return rows
            .filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.folder.localizedCaseInsensitiveContains(query) }
            .sorted { a, b in
                let (ra, rb) = (a.health?.recentActivity ?? 0, b.health?.recentActivity ?? 0)
                if ra != rb { return ra > rb }
                return (a.health?.lastActivity ?? .distantPast) > (b.health?.lastActivity ?? .distantPast)
            }
    }
}

/// The dot, the name over its plan or recency, and the weekly bars. The
/// name is dim unless there's been activity since you last looked.
private struct BoardRow: View {
    let row: ProjectBoard.Row
    let tallest: Int
    let dates: FriendlyDate
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(row.health.map { TasksView.colour(TaskList.tone($0)) } ?? .clear)
                .frame(width: 7, height: 7)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .font(Typeface.ui(13, weight: row.news ? .semibold : .medium))
                    .foregroundStyle(row.news ? Palette.text : Palette.dim)
                    .lineLimit(1)
                Text(detail)
                    .font(Typeface.ui(10.5))
                    .monospacedDigit()
                    .foregroundStyle(row.plan == nil && stale ? Palette.amber : Palette.faint)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            WeekBars(weeks: row.health?.weeks ?? [], tallest: tallest)
                .padding(.top, 3)
        }
        .padding(8)
        .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 8))
        .padding(.horizontal, 4)
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture(perform: open)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
    }

    private var stale: Bool {
        row.health?.signals.contains { if case .recency(_, true) = $0 { true } else { false } } ?? false
    }

    private var detail: String {
        if let plan = row.plan { return HealthPhrase.plan(plan) }
        if let last = row.health?.lastActivity { return HealthPhrase.recency(last, stale: stale, dates: dates) }
        return ""
    }
}

/// Eight weeks of activity, oldest first: Moss bars on a shared scale, a
/// short Overlay stub for a quiet week.
private struct WeekBars: View {
    let weeks: [Int]
    let tallest: Int

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(Array(weeks.enumerated()), id: \.offset) { _, count in
                RoundedRectangle(cornerRadius: 1)
                    .fill(count > 0 ? Palette.moss : Palette.overlay)
                    .frame(width: 3, height: count > 0 ? 3 + (11 * Double(count) / Double(tallest)).rounded() : 2)
            }
        }
        .frame(height: 14, alignment: .bottom)
        .help("Activity, last 8 weeks")
        .accessibilityLabel("Activity, last 8 weeks")
        .accessibilityValue(weeks.map(String.init).joined(separator: ", "))
    }
}
