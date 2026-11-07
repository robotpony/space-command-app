import Foundation

/// Why Hugo didn't do what was asked, for the card's one line, its popover
/// and Copy (docs/design/posts.md, Room for the error).
public struct HugoReport: Equatable, Sendable {
    public enum Source: Equatable, Sendable {
        case preview, newPost
    }

    /// One error: where, when `hugo` said, and what's wrong. Backticks mark code.
    public struct Problem: Equatable, Sendable {
        public var place: String?
        public var text: String
        /// The text as the card's line, when it needs its place to make sense.
        public var headline: String?

        public init(place: String? = nil, text: String, headline: String? = nil) {
            self.place = place
            self.text = text
            self.headline = headline
        }
    }

    /// A page a hint names, relative to the site, with the line to open it at.
    public struct Page: Equatable, Sendable {
        public var path: String
        public var line: Int

        public init(path: String, line: Int) {
            self.path = path
            self.line = line
        }
    }

    /// Something Hugo doesn't say: a likely cause, the command that fixes it,
    /// which the app never runs, or the pages involved, which it never edits.
    public struct Hint: Equatable, Sendable {
        /// Leads the card, in place of Hugo's errors, when it's set.
        public var line: String?
        public var text: String
        public var command: String?
        public var pages: [Page]

        public init(line: String? = nil, text: String, command: String? = nil, pages: [Page] = []) {
            self.line = line
            self.text = text
            self.command = command
            self.pages = pages
        }
    }

    public var title: String
    /// Copy's first line.
    public var summary: String
    public var site: String
    public var folder: String
    public var command: String?
    public var version: String?
    /// For the popover's meta line: "hugo exited with status 1".
    public var outcome: String
    /// For Copy's Ended line: "exit status 1".
    public var ended: String
    public var date: Date
    public var log: String
    public var problems: [Problem]
    public var hints: [Hint]
    public var full: String
    public var fullLabel = "Full error"
    /// The command or the site, for the way out; nil when Hugo never ran.
    public var failure: HugoServer.Failure?

    /// The card's one line, with backticks marking code.
    public var line: String {
        hints.lazy.compactMap(\.line).first ?? problems.last.map { $0.headline ?? $0.text } ?? title
    }

    /// The line without its marks, for a task.
    public var plainLine: String {
        line.replacingOccurrences(of: "`", with: "")
    }

    /// "2 errors · hugo exited with status 1 · 11:38".
    public func meta(clock: String) -> String {
        var parts = [outcome, clock]
        if failure != nil, !problems.isEmpty {
            parts.insert("\(problems.count) error\(problems.count == 1 ? "" : "s")", at: 0)
        }
        return parts.joined(separator: " · ")
    }

    /// What Copy takes: enough for a session or a bug report to go on.
    public func copyText(clock: String) -> String {
        var lines = [summary, "Folder: \(folder)"]
        if let command { lines.append("Command: \(command)") }
        if let version { lines.append("Hugo: \(version)") }
        lines += ["Ended: \(ended), \(clock)", "Log: \(log)"]
        for hint in hints {
            let said = hint.text.replacingOccurrences(of: "`", with: "")
            lines += ["", "Hint: " + [said, hint.command].compactMap(\.self).joined(separator: " ")]
            lines += hint.pages.map { "  " + $0.path }
        }
        lines += ["", full]
        return lines.joined(separator: "\n")
    }

    // MARK: Making one

    /// A process that ran and failed. `output` is its stderr and stdout.
    public static func failed(_ source: Source, site: String, folder: String, command: String, output: String,
                              status: Int32, signalled: Bool, date: Date, log: String, version: String? = nil,
                              hints: [Hint] = []) -> HugoReport {
        var report = base(source, site: site, folder: folder, date: date, log: log, hints: hints,
                          outcome: "hugo " + HugoLog.ending(status: status, signalled: signalled),
                          ended: signalled ? "signal \(status)" : "exit status \(status)")
        report.command = command
        report.version = HugoServer.version(in: output) ?? version
        report.problems = HugoServer.problems(in: output, folder: folder)
        report.full = HugoServer.errorText(in: output)
        report.failure = HugoServer.failure(status: status, output: output)
        return report
    }

    /// A process that couldn't run at all.
    public static func unrun(_ source: Source, site: String, folder: String, command: String, error: String,
                             date: Date, log: String, version: String? = nil) -> HugoReport {
        var report = base(source, site: site, folder: folder, date: date, log: log, hints: [],
                          outcome: "hugo couldn't run", ended: "couldn't run")
        report.command = command
        report.version = version
        report.problems = [Problem(text: error)]
        report.full = error
        report.failure = .command
        return report
    }

    /// A look for `hugo` that didn't find it: the shell may be why.
    public static func notFound(_ lookup: HugoLookup, site: String, folder: String, date: Date, log: String) -> HugoReport {
        var report = base(.preview, site: site, folder: folder, date: date, log: log, hints: [], outcome: "", ended: "")
        report.command = "\(lookup.shell) -l -c '\(lookup.script)'"
        report.full = lookup.report.joined(separator: "\n")
        let tool = lookup.tool
        let name = tool == "hugo" ? "Hugo" : tool
        report.fullLabel = "The search for \(name)"
        if lookup.launchError != nil {
            report.outcome = "the login shell couldn't run"
            report.ended = "the login shell couldn't run"
            report.problems = [Problem(text: "Your login shell couldn't run, so \(name) wasn't found")]
        } else if lookup.timedOut {
            report.outcome = "the login shell timed out"
            report.ended = "the login shell timed out"
            report.problems = [Problem(text: "Your login shell took over \(HugoLookup.timeout) s, so \(name) wasn't found")]
        } else {
            report.title = "Preview needs \(name)"
            report.outcome = "\(tool) wasn't found"
            report.ended = "\(tool) wasn't found"
            // How each is usually installed: Hugo and Node from Homebrew, Jekyll as a gem.
            let install: (String, String) = switch tool {
            case "jekyll": ("RubyGems installs it, with Bundler:", "gem install jekyll bundler")
            case "bundle": ("RubyGems installs Bundler:", "gem install bundler")
            case "npx", "npm", "node": ("Homebrew installs Node, which brings it:", "brew install node")
            default: ("Homebrew installs it:", "brew install \(tool)")
            }
            report.hints = [Hint(line: "Preview needs \(name)", text: "It isn't on your login shell's `PATH`. " + install.0,
                                 command: install.1)]
        }
        return report
    }

    /// Adds a hint for each thing Hugo says it removed, with the installed
    /// version and, for a front matter field, the pages `pages` finds with it
    /// (docs/design/posts.md, Hugo version mismatch).
    public mutating func addRemovedHints(pages: (HugoServer.Removed) -> [Page]) {
        let installed = version.flatMap { $0.firstMatch(of: /^v(\d+(?:\.\d+)*)/) }.map { ", and this Mac has Hugo \($0.1)" } ?? ""
        for removed in HugoServer.removed(in: full) {
            let what = "`\(removed.name)`\(removed.isFrontMatter ? " in front matter" : "") was removed in Hugo \(removed.version)\(installed)."
            guard removed.isFrontMatter else {
                hints.append(Hint(text: what))
                continue
            }
            let found = pages(removed)
            let which = switch found.count {
            case 0: "No page in the site's content sets it, so it may come from a theme."
            case 1: "1 page uses it:"
            default: "\(found.count) pages use it:"
            }
            hints.append(Hint(text: what + " " + which, pages: found))
        }
    }

    private static func base(_ source: Source, site: String, folder: String, date: Date, log: String, hints: [Hint],
                             outcome: String, ended: String) -> HugoReport {
        HugoReport(title: source == .preview ? "Preview couldn't start" : "hugo new couldn't make the post",
                   summary: source == .preview ? "Space Command couldn't start Preview for \(site)"
                       : "Space Command couldn't make a new post for \(site)",
                   site: site, folder: (folder as NSString).abbreviatingWithTildeInPath, outcome: outcome, ended: ended,
                   date: date, log: (log as NSString).abbreviatingWithTildeInPath, problems: [], hints: hints, full: "")
    }
}

extension HugoReport.Hint {
    /// The hint for folders a site's config names that are empty: `path` is
    /// relative to the site, and a submodule's can be fetched. Nil for none.
    public static func emptyThemes(_ themes: [(name: String, path: String, isSubmodule: Bool)]) -> HugoReport.Hint? {
        func paths(_ some: [(name: String, path: String, isSubmodule: Bool)]) -> String {
            ListFormatter.localizedString(byJoining: some.map { "`\($0.path)`" })
        }
        let submodules = themes.filter(\.isSubmodule), plain = themes.filter { !$0.isSubmodule }
        guard !themes.isEmpty else { return nil }
        let leads = submodules.isEmpty ? plain : submodules
        let names = ListFormatter.localizedString(byJoining: leads.map { "“\($0.name)”" })
        let line = submodules.isEmpty
            ? (plain.count == 1 ? "Theme \(names) has an empty folder" : "Themes \(names) have empty folders")
            : (submodules.count == 1 ? "Theme \(names) isn’t checked out" : "Themes \(names) aren’t checked out")
        var sentences: [String] = []
        if !plain.isEmpty { sentences.append("\(paths(plain)) \(plain.count == 1 ? "is" : "are") empty.") }
        if !submodules.isEmpty {
            sentences.append(submodules.count == 1
                ? "\(paths(submodules)) is empty. It’s a git submodule, and this fetches it:"
                : "\(paths(submodules)) are empty. They’re git submodules, and this fetches them:")
        }
        return HugoReport.Hint(line: line, text: sentences.joined(separator: " "),
                               command: submodules.isEmpty ? nil : "git submodule update --init")
    }
}

extension HugoServer {
    /// Something `hugo` says a version took away.
    public struct Removed: Equatable, Sendable {
        public var name: String
        public var isFrontMatter: Bool
        /// "0.144".
        public var version: String
    }

    /// What `hugo`'s errors say was "deprecated in Hugo vX and subsequently
    /// removed", without repeats.
    public static func removed(in output: String) -> [Removed] {
        var seen = Set<String>()
        return errorLines(in: output).compactMap(removed).filter { seen.insert($0.name).inserted }
    }

    static func removed(_ line: String) -> Removed? {
        guard let match = line.firstMatch(of: /^deprecated: (\S+)( in front matter)? was deprecated in Hugo v(\d+\.\d+)[\d.]* and subsequently removed/) else {
            return nil
        }
        return Removed(name: String(match.1), isFrontMatter: match.2 != nil, version: String(match.3))
    }

    /// Every error `hugo` reported, in order, each with its place, without the
    /// repeats or the closing "logged 1 error(s)". Output with no `ERROR`
    /// line gives its last line that says something.
    public static func problems(in output: String, folder: String? = nil) -> [HugoReport.Problem] {
        var seen = Set<String>()
        let found = errorLines(in: output).map { withoutFolder($0, folder) }.filter { seen.insert($0).inserted }.map(problem)
        if !found.isEmpty { return found }
        return errorLine(in: output, folder: folder).map { [problem($0)] } ?? []
    }

    /// `hugo`'s `ERROR` lines as it wrote them, or, with none, the end of its output.
    public static func errorText(in output: String) -> String {
        let lines = output.split(whereSeparator: \.isNewline).map { plain(String($0)) }
        let errors = lines.filter(isError)
        return errors.isEmpty ? String(lines.joined(separator: "\n").suffix(4_000)).trimmingWhitespace() : errors.joined(separator: "\n")
    }

    /// "v0.163.0+extended+withdeploy darwin/arm64", from `hugo`'s banner or
    /// `hugo version`.
    public static func version(in output: String) -> String? {
        output.split(whereSeparator: \.isNewline).lazy.compactMap { line -> String? in
            guard let match = plain(String(line)).firstMatch(of: /^hugo (v\S+(?: [a-z0-9]+\/[a-z0-9]+)?)/) else { return nil }
            return String(match.1)
        }.first
    }

    static func isError(_ line: String) -> Bool {
        line.hasPrefix("ERROR ") || line.hasPrefix("Error: ")
    }

    /// The closing count, which says nothing of its own.
    static func isSummary(_ line: String) -> Bool {
        line.contains(/logged \d+ error\(s\)$/)
    }

    /// The `ERROR` lines that say something, without colours or the prefix.
    static func errorLines(in output: String) -> [String] {
        output.split(whereSeparator: \.isNewline).map { plain(String($0)) }.filter { isError($0) && !isSummary($0) }.map(withoutPrefix)
    }

    static func withoutPrefix(_ line: String) -> String {
        for prefix in ["ERROR ", "Error: "] where line.hasPrefix(prefix) {
            return String(line.dropFirst(prefix.count))
        }
        return line
    }

    /// The site's folder taken out of a line's paths. `/tmp` reads as
    /// `/private/tmp` to `hugo`, so both forms go, the longer first.
    static func withoutFolder(_ line: String, _ folder: String?) -> String {
        guard let folder, !folder.isEmpty else { return line }
        var line = line
        for form in ["/private" + folder, folder] {
            line = line.replacingOccurrences(of: form + "/", with: "")
        }
        return line
    }

    /// One line read for its cause and place.
    static func problem(_ line: String) -> HugoReport.Problem {
        if let gone = removed(line) {
            return HugoReport.Problem(
                place: gone.isFrontMatter ? "Front matter" : nil,
                text: "`\(gone.name)` was removed in Hugo \(gone.version).",
                headline: "`\(gone.name)`\(gone.isFrontMatter ? " in front matter" : "") was removed in Hugo \(gone.version)")
        }
        if let match = line.firstMatch(of: /"([^"\s]+?):(\d+)(?::\d+)?"/) {
            let rest = line[match.range.upperBound...]
            let last = rest.ranges(of: ": ").last.map { String(rest[$0.upperBound...]) } ?? String(rest)
            return HugoReport.Problem(place: "\(match.1), line \(match.2)", text: cause(last.trimmingWhitespace()))
        }
        var text = line
        while let wrapper = ["command error: ", "error building site: ", "Error: "].first(where: { text.hasPrefix($0) }) {
            text = String(text.dropFirst(wrapper.count))
        }
        return HugoReport.Problem(text: cause(text))
    }

    /// `partial "x" not found` as "Partial `x` not found", and any other
    /// cause starting with a capital.
    private static func cause(_ text: String) -> String {
        let text = text.replacing(/^(partial|shortcode|template) "([^"]+)"/) { "\($0.1) `\($0.2)`" }
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}
