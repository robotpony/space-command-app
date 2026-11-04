import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The tour (docs/design/settings.md, Onboarding, question 65): a small
/// project, `Space Command Tour/` with a `Tour.md` of real tagged lines (a
/// notes file, since in a task file only boxes are items), written through
/// the Writer when the welcome's offer is accepted, and never written again.
/// Once every task is ticked or snoozed, a card leads Tasks with Keep Tour ·
/// Remove Tour; the project's right-click menu has Remove Tour… any time.
/// Only the folder the app wrote is ever removed, to the Trash.
@MainActor @Observable
final class Tour {
    static let shared = Tour()
    static let folderName = "Space Command Tour"
    static let fileName = "Tour.md"
    static let setupHelp = URL(string: "https://space-command.ca/help/setup/")!

    /// The tour's folder, once written.
    private(set) var folder: RootPath? {
        didSet {
            UserDefaults.app.set(folder.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.folderKey)
        }
    }
    /// The file it wrote. A tour written before 0.150.2 has no record of
    /// one, and is a `TODO.md`.
    private var name: String {
        didSet { UserDefaults.app.set(name, forKey: Self.fileKey) }
    }
    /// Keep Tour: the card doesn't come back.
    private(set) var kept: Bool {
        didSet { UserDefaults.app.set(kept, forKey: Self.keptKey) }
    }
    /// What was written, to tell an edited tour from one only acted on.
    @ObservationIgnored private var written: String? {
        didSet { UserDefaults.app.set(written, forKey: Self.textKey) }
    }
    @ObservationIgnored var library: Library?

    private static let folderKey = "tour.folder"
    private static let fileKey = "tour.file"
    private static let keptKey = "tour.kept"
    private static let textKey = "tour.text"
    /// Cleared by `--reset-all`, with the folders.
    static let keys = [folderKey, fileKey, keptKey, textKey]

    private init() {
        folder = UserDefaults.app.data(forKey: Self.folderKey).flatMap { try? JSONDecoder().decode(RootPath.self, from: $0) }
        name = UserDefaults.app.string(forKey: Self.fileKey) ?? "TODO.md"
        kept = UserDefaults.app.bool(forKey: Self.keptKey)
        written = UserDefaults.app.string(forKey: Self.textKey)
    }

    var file: RootPath? {
        folder.map { RootPath(root: $0.root, path: $0.path + "/" + name) }
    }

    func isTour(_ project: RootPath) -> Bool { project == folder }

    /// Every task in the tour's file is done or snoozed, and the file's
    /// still there. A snoozed task has left every list, and snoozing is what
    /// its line asks for.
    func isDone(in snapshot: IndexSnapshot) -> Bool {
        guard let file else { return false }
        // Tasks only: the tour's idea is never done, and a notes file's
        // tagged heading is an item of its own that nothing ticks.
        let items = snapshot.items.filter { $0.file == file && $0.item.kind == .todo && $0.item.source != .taggedHeading }
        return !items.isEmpty && items.allSatisfy { $0.item.isDone || $0.item.isSnoozed }
    }

    /// Where the card goes: Tasks, on All or the tour's project.
    func cardBelongs(in scope: TaskList.Scope) -> Bool {
        switch scope {
        case .all: true
        case .project(let project): isTour(project)
        case .today: false
        }
    }

    /// The card: done, not kept, not yet removed.
    func showsCard(in snapshot: IndexSnapshot) -> Bool {
        #if DEBUG
        if CommandLine.arguments.contains("--tour-done") { return true }
        #endif
        return !kept && isDone(in: snapshot)
    }

    /// Writes the tour into `root` (under `inside`, a folder in it), with
    /// the Hugo section when a site was found, then treats it as a
    /// project. Returns why it couldn't, or nil.
    func add(in root: RootID, inside: String = "", hugo: Bool) async -> String? {
        guard let library else { return "The index isn't open." }
        let path = inside.isEmpty ? Self.folderName : inside + "/" + Self.folderName
        let folder = RootPath(root: root, path: path)
        let text = Self.text(hugo: hugo)
        if let refused = await library.perform("Add Tour", [FileChange(RootPath(root: root, path: path + "/" + Self.fileName), .create(text))]) {
            return RefusalText(refused, rootName: { _ in nil })?.message ?? "Couldn't add the tour."
        }
        self.folder = folder
        name = Self.fileName
        written = text
        kept = false
        library.promote(folder)
        return nil
    }

    func keep() { kept = true }

    /// Something in the tour's folder was edited past ticks and tags, or added.
    func isEdited() -> Bool {
        guard let library, let folder, let base = library.url(of: folder.root) else { return false }
        let url = base.appending(path: folder.path)
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []).filter { $0 != ".DS_Store" }
        guard names == [name] else { return true }
        guard let now = try? String(contentsOf: url.appending(path: name), encoding: .utf8), let written else { return true }
        return Self.lines(now) != Self.lines(written)
    }

    /// The tour's lines with what the panel changes taken out: boxes,
    /// tags, strikes and spacing.
    private static func lines(_ text: String) -> [String] {
        text.split(separator: "\n").map { line in
            line.replacing(/\[[xX ]\]/, with: "[ ]")
                .replacing(/(^|\s)#[\w-]+/, with: "")
                .replacing("~~", with: "")
                .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }.filter { !$0.isEmpty }
    }

    /// Remove Tour: from the card it asks first only when the tour was
    /// edited; from the right-click menu it always asks.
    func remove(asking: Bool) {
        guard let library, let folder else { return }
        let edited = isEdited()
        if asking || edited {
            let alert = NSAlert()
            alert.messageText = "Remove the tour?"
            alert.informativeText = (edited ? "Something in it was edited or added since the tour was written. " : "")
                + "Its folder, \(Self.folderName), moves to the Trash. ⌘Z brings it back."
            let remove = alert.addButton(withTitle: "Remove Tour")
            remove.hasDestructiveAction = true
            remove.keyEquivalent = ""
            alert.addButton(withTitle: "Cancel").keyEquivalent = "\r"
            NSApp.activate()
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        Task {
            if let problem = await library.trash(folder) {
                NSLog("Remove Tour: \(problem)")
                NSSound.beep()
            } else {
                kept = true
            }
        }
    }

    #if DEBUG
    /// `--add-tour --tour-done`: the tour just written, as it reads once
    /// done, its snooze line snoozed and every other box ticked. A write of
    /// its own, after the first read, so the ticks count as progress.
    func finishForShot() async {
        guard let library, let file else { return }
        let refused = await library.perform("Finish Tour", [FileChange(file, .edit { text in
            .success(text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
                guard line.hasPrefix("- [ ] ") else { return String(line) }
                return line.contains("Snooze") ? line + " #snooze" : "- [x] " + line.dropFirst(6)
            }.joined(separator: "\n"))
        })])
        if refused != nil { NSLog("Finish Tour: refused") }
    }
    #endif

    /// The tour's file, from the mock (docs/design/mocks/space-command-ux.html › Onboarding).
    static func text(hugo: Bool) -> String {
        var text = """
        # Space Command tour

        Everything here is plain text. Act on these
        in the panel and watch this file change.
        Tick every box and Space Command offers to
        remove this tour for you.

        ### Try these #todo

        - [ ] Click the → above to see this file
        - [ ] Tick this box in the panel
        - [ ] Click this one, then give it p1
        - [ ] Click this one, then Focus
        - [ ] Click this one, then Snooze; search still finds it

        A thought on any line can be an #idea.

        ~~A struck-through line counts as done #todo~~

        Tags in code, like `#todo`, are never items.

        """
        if hugo {
            text += """

            ### Your Hugo site #todo

            - [ ] On Posts, press ▶ on a site to preview it
            - [ ] Press + on it to start a draft post

            """
        }
        return text
    }
}

/// "Tour done.", leading Tasks once every task in the tour is ticked or snoozed.
struct TourDoneCard: View {
    private let tour = Tour.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(.suggestion("**Tour done.** You've ticked, prioritized, focused, and snoozed: that's onboarding finished. The tour can go now."))
                .font(Typeface.prose())
                .foregroundStyle(Palette.dim)
            HStack(spacing: 4) {
                Text("Next:")
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.dim)
                Button("Setting up Space Command") { NSWorkspace.shared.open(Tour.setupHelp) }
                    .help("Open the Setting up help page")
                    .buttonStyle(.plain)
                    .font(Typeface.prose(.medium))
                    .foregroundStyle(Palette.sage)
                    .frame(minHeight: 24)
                    .contentShape(.rect)
            }
            ChoiceRow(choices: [Choice(title: "Keep Tour", help: "Keep the tour's files") { tour.keep() },
                                Choice(title: "Remove Tour", help: "Remove the tour's files") { tour.remove(asking: false) }])
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            DashedCard(radius: 12)
                .stroke(Palette.sage.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }
}
