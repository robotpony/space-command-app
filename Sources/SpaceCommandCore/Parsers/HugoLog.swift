import Foundation

/// One look for `hugo` through the login shell, and what to say about it in
/// Preview's log (T177): an app launched from the Dock has no `PATH` of its
/// own, so this is where a site that never starts usually went wrong.
public struct HugoLookup: Equatable, Sendable {
    /// What the shell is asked. A login shell's profile can print too, so
    /// `found` reads around whatever else comes out.
    public static let script = "printenv PATH; command -v hugo"
    /// The same for another site's tool: `jekyll`, `bundle` or `npx` (0.158.0).
    public static func script(for tool: String) -> String { "printenv PATH; command -v " + Shell.quoted(tool) }
    public var script: String { Self.script(for: tool) }
    /// How long a slow profile gets before the shell is stopped.
    public static let timeout = 10

    public struct Found: Equatable, Sendable {
        public var path: String
        public var hugo: String
    }

    public var shell: String
    /// What's looked for: `hugo`, or a Jekyll or Hexo site's first word.
    public var tool = "hugo"
    /// The shell couldn't be run at all.
    public var launchError: String?
    public var status: Int32 = 0
    public var signalled = false
    public var timedOut = false
    public var seconds = 0.0
    public var output = ""
    public var errors = ""

    public init(shell: String, launchError: String? = nil, status: Int32 = 0, signalled: Bool = false,
                timedOut: Bool = false, seconds: Double = 0, output: String = "", errors: String = "", tool: String = "hugo") {
        self.shell = shell
        self.tool = tool
        self.launchError = launchError
        self.status = status
        self.signalled = signalled
        self.timedOut = timedOut
        self.seconds = seconds
        self.output = output
        self.errors = errors
    }

    /// `hugo`'s path, and the `PATH` printed on the line before it. Nil when
    /// no line is a path to `hugo`, whatever else a profile printed.
    public var found: Found? {
        let lines = output.split(whereSeparator: \.isNewline).map { String($0).trimmingWhitespace() }
        guard let at = lines.lastIndex(where: { $0.hasPrefix("/") && $0.hasSuffix("/" + tool) && !$0.contains(":") }), at > 0 else {
            return nil
        }
        return Found(path: lines[at - 1], hugo: lines[at])
    }

    /// The log's account of it: what the shell did, what it found, and, when
    /// that's nothing, everything it said.
    public var report: [String] {
        if let launchError { return ["The login shell \(shell) couldn't run: \(launchError)"] }
        var lines = [ended]
        if let found {
            lines += ["\(tool): \(found.hugo)", "PATH: \(found.path)"]
        } else {
            lines.append("\(tool) wasn't found.")
            lines += Self.said("Its output", output)
        }
        lines += Self.said("Its errors", errors)
        return lines
    }

    private var ended: String {
        let seconds = String(format: "%.1f", seconds)
        if timedOut { return "The login shell \(shell) hadn't finished after \(Self.timeout) s, and was stopped." }
        return "The login shell \(shell) \(HugoLog.ending(status: status, signalled: signalled)) after \(seconds) s."
    }

    private static func said(_ name: String, _ text: String) -> [String] {
        let text = text.trimmingWhitespace()
        guard !text.isEmpty else { return ["\(name): none"] }
        return ["\(name):"] + String(text.suffix(2_000)).split(whereSeparator: \.isNewline).map { "  " + $0 }
    }
}

/// How Preview's log is laid out and kept to size: every attempt is an entry
/// after the last, each headed by a line starting with `mark` (T177).
public enum HugoLog {
    public static let mark = "=== "
    /// At each start, a log over this loses its oldest entries.
    public static let limit = 1_000_000
    /// One run's output stops going in past this.
    public static let runLimit = 1_000_000

    /// How a process ended, to follow "The server" or "The login shell".
    public static func ending(status: Int32, signalled: Bool) -> String {
        guard signalled else { return "exited with status \(status)" }
        let name = strsignal(status).map { String(cString: $0) } ?? "unknown"
        return "ended on signal \(status) (\(name))"
    }

    /// The log to keep, or nil when it's within `limit`: its newest half,
    /// from the first whole entry there, or the first whole line when one
    /// entry fills it.
    public static func trimmed(_ log: Data, limit: Int = limit) -> Data? {
        guard log.count > limit else { return nil }
        let from = log.index(log.endIndex, offsetBy: -limit / 2)
        let note = Data("(Older entries were trimmed.)\n".utf8)
        if let entry = log.range(of: Data(("\n" + mark).utf8), in: from..<log.endIndex) {
            return note + log[log.index(after: entry.lowerBound)...]
        }
        if let line = log.range(of: Data("\n".utf8), in: from..<log.endIndex) {
            return note + log[line.upperBound...]
        }
        return note + log[from...]
    }
}
