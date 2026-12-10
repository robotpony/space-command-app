import AppKit
import Darwin
import SpaceCommandCore
import SpaceCommandIndex

/// Preview: one `hugo server` per site, started from the Posts tab, by the
/// site's folder (docs/design/posts.md, Finishing Phase 11). `hugo` runs from
/// the login shell's `PATH`, since an app launched from the Dock doesn't
/// get it. The port is read from `hugo`'s own output, never assumed. Every
/// server stops on quit, when its site's posts are hidden, and when its
/// folder goes. Preview is self-contained: a server started outside the app
/// is never used (docs/design/posts.md, Preview is self-contained). Ours
/// gets a port free over IPv4 and IPv6 alike, unless the command sets one,
/// so localhost can't reach another server on it (T161). Each start adds an
/// entry to the site's log: the look for `hugo`, the output, how it ended (T177).
@MainActor @Observable
final class HugoPreview {
    static let shared = HugoPreview()

    enum State: Equatable {
        case starting
        /// Up, at this address: scheme, host and port, without the site's path.
        case running(URL)
        /// `hugo` isn't on the login shell's `PATH`, or the shell didn't say.
        case missing(HugoReport)
        /// It stopped on its own, or couldn't run.
        case failed(HugoReport)
    }

    /// Each site's server, by folder; a stopped one has no entry.
    private(set) var states: [String: State] = [:]

    /// What a server runs, for the drop's details: the command as run, and when.
    struct Run: Equatable {
        var command: String
        var started: Date
    }

    /// Each starting or running server's run, by folder.
    private(set) var runs: [String: Run] = [:]
    /// A running server's last rebuild that failed, as its `ERROR` lines, by
    /// folder: it's still serving the build before it (112). It goes once a
    /// later change builds.
    private(set) var rebuildErrors: [String: [String]] = [:]
    /// Sites whose server details open by themselves, on their first failed
    /// start (189): the deck that takes it removes it.
    var opensDetails: Set<String> = []
    @ObservationIgnored private var failedBefore: Set<String> = []
    @ObservationIgnored private var servers: [String: Process] = [:]
    /// What to open once a starting server is up: Preview on a post.
    @ObservationIgnored private var pending: [String: (URL) -> Void] = [:]
    /// The current attempt's log, by folder, from ▶ until it has ended.
    @ObservationIgnored private var logs: [String: PreviewLog] = [:]
    /// The port each server was given, from its start until it ends: a
    /// server starting hasn't bound its port yet, so a bind can't tell.
    @ObservationIgnored private var ports: [String: Int] = [:]
    /// `hugo` and the login shell's `PATH`, once it was found on it.
    @ObservationIgnored private var found: HugoLookup.Found?
    /// Other tools found, by name: Jekyll's, Bundler's, `npx` (0.158.0).
    @ObservationIgnored private var foundTools: [String: HugoLookup.Found] = [:]
    /// The last look for it, for the report when it wasn't.
    @ObservationIgnored private var lastLookup: HugoLookup?
    /// `hugo version`, for a report when an early failure's output hasn't the banner.
    @ObservationIgnored private(set) var version: String?

    /// Why a server was stopped, for its log.
    enum Stop: String {
        case button = "Stopped by Stop"
        case hidden = "Stopped by Hide Posts"
        case quit = "Stopped by quitting"
        case gone = "Stopped: its folder went, or is no longer a site"
    }

    /// How long a server may start before its log says so. It's left
    /// running: a big site can take this long to build.
    private static let startWarning = 60

    #if DEBUG
    private static let sampleError = """
    hugo v0.163.0+extended+withdeploy darwin/arm64 BuildDate=2026-06-08T14:13:03Z VendorInfo=Homebrew
    ERROR deprecated: kind in front matter was deprecated in Hugo v0.144.0 and subsequently removed.
    ERROR error building site: render: [en v1.0.0 guest] failed to render pages: render of "/" failed: "layouts/index.html:45:18": execute of template failed: template: index.html:45:18: executing "main" at <partial "method/is.html" .>: error calling partial: partial "method/is.html" not found
    """

    private static func sample(hints: [HugoReport.Hint] = []) -> HugoReport {
        var report = HugoReport.failed(.preview, site: "site", folder: "/tmp/site", command: "hugo server -D -F --renderToMemory --port 1313",
                                       output: sampleError, status: 1, signalled: false, date: .now, log: "/tmp/Preview site.log", hints: hints)
        report.addRemovedHints { _ in (1...7).map { HugoReport.Page(path: "content/glossary/term-\($0).md", line: 3) } }
        return report
    }

    /// `--preview-state <starting|running|failed|theme|missing>`: every site's deck
    /// shows that, on :1313, without running anything, for `--snapshot`.
    private static let fixed: State? = {
        let args = CommandLine.arguments
        guard let at = args.firstIndex(of: "--preview-state"), at + 1 < args.count else { return nil }
        return switch args[at + 1] {
        case "starting": .starting
        case "running", "broken": .running(URL(string: "http://localhost:1313")!)
        case "missing": .missing(.notFound(HugoLookup(shell: "/bin/zsh", output: "/usr/bin:/bin\n"), site: "site", folder: "/tmp/site", date: .now, log: "/tmp/Preview site.log"))
        case "failed": .failed(sample())
        case "theme": .failed(sample(hints: [.emptyThemes([("fugu", "themes/fugu", true)])].compactMap(\.self)))
        default: nil
        }
    }()

    /// `--preview-state broken`: running, with a later edit's error.
    private static let broken: Bool = {
        let args = CommandLine.arguments
        guard let at = args.firstIndex(of: "--preview-state"), at + 1 < args.count else { return false }
        return args[at + 1] == "broken"
    }()
    #endif

    func state(of folder: String) -> State? {
        #if DEBUG
        if let fixed = Self.fixed { return fixed }
        #endif
        return states[folder]
    }

    func run(of folder: String) -> Run? {
        #if DEBUG
        if Self.fixed != nil { return Run(command: "hugo server -D -F --renderToMemory --port 1313", started: .now.addingTimeInterval(-25 * 60)) }
        #endif
        return runs[folder]
    }

    /// The running server's last failed rebuild, as its `ERROR` lines.
    func rebuildError(of folder: String) -> [String]? {
        #if DEBUG
        if Self.broken { return [#"ERROR Rebuild failed: process: "layouts/index.html:45:18": parse of template failed unexpected "<" in operand"#] }
        #endif
        return rebuildErrors[folder]
    }

    /// ▶, or Preview on a post: starts the site's server if it isn't
    /// running, then opens what `open` makes of its address.
    func start(_ folder: String, site: String, command: String, basePath: String, then open: ((URL) -> Void)? = nil) {
        switch states[folder] {
        case .running(let address)?:
            open?(address)
            return
        case .starting?:
            if let open { pending[folder] = open }
            return
        default:
            break
        }
        states[folder] = .starting
        pending[folder] = open
        let log = PreviewLog(site: site)
        logs[folder] = log
        log.begin("Preview \(site)", folder: folder)
        Task {
            let tool = Self.tool(of: command)
            let path = tool == "hugo" ? await hugoPATH(logging: log) : await toolPATH(tool, logging: log)
            // ■ while the shell was looked in, perhaps then ▶ again.
            guard logs[folder] === log else { return }
            guard let path else {
                log.note("Not started: Preview needs \(tool).")
                logs[folder] = nil
                states[folder] = .missing(.notFound(lastLookup ?? HugoLookup(shell: Self.loginShell(), tool: tool), site: site, folder: folder,
                                                    date: .now, log: Self.log(of: site).path(percentEncoded: false)))
                pending[folder] = nil
                failed(folder)
                return
            }
            run(folder, site: site, command: command, basePath: basePath, path: path, log: log)
        }
    }

    /// The login shell's `PATH` when `hugo` is on it, looked for once it's
    /// found and again each time it isn't, each look going in `log`. New
    /// post runs `hugo` with it too.
    func hugoPATH(logging log: PreviewLog) async -> String? {
        if let found {
            log.note(["hugo was found earlier: \(found.hugo)", "PATH: \(found.path)"])
            return found.path
        }
        log.note("Looking for hugo: \(Self.loginShell()) -l -c '\(HugoLookup.script)'")
        let lookup = await Self.findHugo()
        log.note(lookup.report)
        lastLookup = lookup
        found = lookup.found
        if let path = found?.path {
            Task { version = await Self.hugoVersion(path: path) }
        }
        return found?.path
    }

    /// The tool a command runs: its first word, past `exec` and `env`
    /// settings (`bundle exec jekyll serve` runs `bundle`).
    nonisolated static func tool(of command: String) -> String {
        let words = command.split(whereSeparator: \.isWhitespace).map(String.init)
        return words.first { $0 != "exec" && $0 != "env" && !$0.contains("=") }.map { ($0 as NSString).lastPathComponent } ?? "hugo"
    }

    /// The login shell's `PATH` when `tool` is on it, as `hugoPATH` looks
    /// for `hugo`.
    func toolPATH(_ tool: String, logging log: PreviewLog) async -> String? {
        if let found = foundTools[tool] {
            log.note(["\(tool) was found earlier: \(found.hugo)", "PATH: \(found.path)"])
            return found.path
        }
        log.note("Looking for \(tool): \(Self.loginShell()) -l -c '\(HugoLookup.script(for: tool))'")
        let lookup = await Task.detached { Self.lookForHugo(tool: tool) }.value
        log.note(lookup.report)
        lastLookup = lookup
        foundTools[tool] = lookup.found
        return lookup.found?.path
    }

    /// Stop, in the drop: stops the site's server, or puts away its error.
    func stop(_ folder: String, _ why: Stop = .button) {
        logs.removeValue(forKey: folder)?.note(why.rawValue + (states[folder] == .starting ? ", while still starting." : "."))
        pending[folder] = nil
        states[folder] = nil
        runs[folder] = nil
        rebuildErrors[folder] = nil
        ports[folder] = nil
        // Stopped even when its top process has ended: its children may not have.
        if let process = servers.removeValue(forKey: folder), process.processIdentifier > 0 {
            ServerProcesses.stop(process.processIdentifier, started: ServerProcesses.started(of: process.processIdentifier))
        }
    }

    func stopAll() {
        for folder in Array(states.keys) { stop(folder, .quit) }
    }

    /// Stops the servers of sites no longer found: a folder removed, or no
    /// longer a site.
    func keep(only folders: Set<String>) {
        for folder in states.keys where !folders.contains(folder) { stop(folder, .gone) }
    }

    /// Where a site's server output goes: `~/Library/Logs/Space Command/Preview <site>.log`,
    /// the Console app's usual place.
    nonisolated static func log(of site: String) -> URL {
        let name = "Preview " + site.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-") + ".log"
        return URL.libraryDirectory.appending(path: "Logs/Space Command").appending(path: name)
    }

    /// Show Log: the site's log, in Console, with a line saying so when
    /// nothing has written to it yet.
    static func showLog(of site: String) {
        let log = log(of: site)
        if !FileManager.default.fileExists(atPath: log.path(percentEncoded: false)) {
            PreviewLog(site: site).note("Nothing has run for \(site) yet. Press ▶ to start its preview.")
        }
        guard let console = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Console") else {
            NSWorkspace.shared.open(log)
            return
        }
        NSWorkspace.shared.open([log], withApplicationAt: console, configuration: NSWorkspace.OpenConfiguration())
    }

    /// `StaticBlog.loopbackPreload`, written beside the index each time, so
    /// it's always this build's.
    private static func loopbackPreload() -> URL? {
        let folder = URL.applicationSupportDirectory.appending(path: "Space Command")
        let file = folder.appending(path: "preview-loopback.cjs")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(StaticBlog.loopbackPreload.utf8).write(to: file, options: .atomic)
            return file
        } catch {
            return nil
        }
    }

    private func run(_ folder: String, site: String, command given: String, basePath: String, path: String, log: PreviewLog) {
        // A port free over IPv4 and IPv6 (hugo's own fallback checks only
        // 127.0.0.1, so a server on it over IPv6 would answer localhost:
        // T154, T161), and a baseURL there, so its pages link the address
        // opened (T165).
        let claimed = Set(ports.values)
        let free = { Self.freePort(except: claimed).map(Int.init) }
        // Jekyll and Hexo get a free port of their own; nothing else is added.
        let command = Self.tool(of: given) == "hugo" ? HugoServer.prepared(given, basePath: basePath, freePort: free)
                                                     : StaticBlog.prepared(given, freePort: free)
        ports[folder] = HugoServer.port(in: command)
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        // `exec`, so ■ and quit stop `hugo` itself, not only the shell.
        process.arguments = ["-c", "exec " + command]
        process.currentDirectoryURL = URL(filePath: folder)
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = path
        if StaticBlog.runsEleventy(command) {
            // Eleventy's server takes no address and would listen on every
            // one, so Node loads a preload that keeps it on 127.0.0.1.
            if let preload = Self.loopbackPreload() {
                environment["NODE_OPTIONS"] = StaticBlog.loopbackNodeOptions(preload: preload.path(percentEncoded: false),
                                                                              existing: environment["NODE_OPTIONS"])
                log.note("Listening on 127.0.0.1 only, with NODE_OPTIONS=\(environment["NODE_OPTIONS"] ?? "")")
            } else {
                log.note("Couldn't write the preload that keeps Eleventy on 127.0.0.1, so it may listen on every address.")
            }
        }
        process.environment = environment
        log.note("Running: \(command)")
        runs[folder] = Run(command: command, started: .now)
        let output = ServerOutput(log: log)
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        process.standardInput = FileHandle.nullDevice
        for (pipe, isError) in [(out, false), (err, true)] {
            pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let data = handle.availableData
                guard !data.isEmpty else { return }
                let read = output.append(data, isError: isError)
                if let address = read.address {
                    Task { @MainActor in self?.up(folder, process, at: address) }
                }
                if read.roundEnded {
                    Task { @MainActor in self?.rebuilt(folder, process, output: output) }
                }
            }
        }
        process.terminationHandler = { [weak self] ended in
            let pid = ended.processIdentifier
            Task { @MainActor in ServerProcesses.ended(pid) }
            // What's left to read, so a quick exit's error isn't lost.
            for (pipe, isError) in [(out, false), (err, true)] {
                pipe.fileHandleForReading.readabilityHandler = nil
                if let rest = try? pipe.fileHandleForReading.readToEnd(), !rest.isEmpty {
                    _ = output.append(rest, isError: isError)
                }
            }
            let status = ended.terminationStatus
            let signalled = ended.terminationReason == .uncaughtSignal
            log.note("The server \(HugoLog.ending(status: status, signalled: signalled)).")
            Task { @MainActor in self?.ended(folder, site: site, command: command, process, status: status, signalled: signalled, output: output) }
        }
        do {
            try process.run()
            servers[folder] = process
            ServerProcesses.started(process.processIdentifier)
            warnIfStillStarting(folder, process, tool: Self.tool(of: command), command: command, log: log)
        } catch {
            log.note("Couldn't run it: \(error.localizedDescription)")
            logs[folder] = nil
            ports[folder] = nil
            runs[folder] = nil
            failed(folder)
            states[folder] = .failed(.unrun(.preview, site: site, folder: folder, command: command, error: error.localizedDescription,
                                            date: .now, log: Self.log(of: site).path(percentEncoded: false), version: version))
            pending[folder] = nil
        }
    }

    /// A server still starting after a while says so in its log, in case the
    /// "Web Server is available at" line never comes.
    private func warnIfStillStarting(_ folder: String, _ process: Process, tool: String, command: String, log: PreviewLog) {
        Task {
            try? await Task.sleep(for: .seconds(Self.startWarning))
            guard servers[folder] === process, states[folder] == .starting else { return }
            // Each server's own words: Hugo's, Jekyll's or Hexo's.
            let line = switch tool {
            case "hugo": "\"Web Server is available at\""
            case "bundle", "jekyll": "\"Server address:\""
            case _ where command.contains("eleventy"): "\"Server at\""
            case _ where command.contains("astro"): "where it's running (\"Local\")"
            default: "\"Hexo is running at\""
            }
            log.note("Still starting after \(Self.startWarning) s: \(tool) is running, but hasn't said \(line). Stop, in the drop under ▶, stops it.")
        }
    }

    /// A rebuild ended: a moment later, once a late `ERROR` line has been
    /// read too, whether it built.
    private func rebuilt(_ folder: String, _ process: Process, output: ServerOutput) {
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard servers[folder] === process, let errors = output.settle() else { return }
            if let lines = errors {
                logs[folder]?.note("A rebuild failed: still serving the build before it.")
                rebuildErrors[folder] = lines
            } else {
                logs[folder]?.note("Rebuilt: the earlier error is gone.")
                rebuildErrors[folder] = nil
            }
        }
    }

    /// A start that failed: the site's server details open by themselves the first time (189).
    private func failed(_ folder: String) {
        if failedBefore.insert(folder).inserted { opensDetails.insert(folder) }
    }

    private func up(_ folder: String, _ process: Process, at address: URL) {
        guard servers[folder] === process, states[folder] == .starting else { return }
        states[folder] = .running(address)
        logs[folder]?.note("Up at \(address.absoluteString).")
        pending.removeValue(forKey: folder)?(address)
    }

    private func ended(_ folder: String, site: String, command: String, _ process: Process, status: Int32, signalled: Bool, output: ServerOutput) {
        // Stopped by Stop, Hide Posts or quit: its log has said so already.
        guard servers[folder] === process else { return }
        let wasUp = if case .running? = states[folder] { true } else { false }
        servers[folder] = nil
        pending[folder] = nil
        ports[folder] = nil
        runs[folder] = nil
        rebuildErrors[folder] = nil
        let log = logs.removeValue(forKey: folder)
        if status == 0 || signalled {
            log?.note("Stopped on its own, not by Space Command.")
            states[folder] = nil
        } else {
            let text = output.text
            let line = HugoServer.errorLine(in: text.errors, folder: folder) ?? HugoServer.errorLine(in: text.output, folder: folder)
            log?.note("Failed: " + (line ?? "no error line found."))
            let report = HugoReport.failed(.preview, site: site, folder: folder, command: command,
                                           output: text.errors + "\n" + text.output, status: status, signalled: false, date: .now,
                                           log: Self.log(of: site).path(percentEncoded: false), version: version,
                                           hints: [HugoThemes.hint(site: URL(filePath: folder))].compactMap(\.self))
            states[folder] = .failed(report)
            // Only a start that failed, not a server that ran and then ended.
            if !wasUp { failed(folder) }
            // Reading every page takes a moment, so it follows.
            guard !HugoServer.removed(in: report.full).isEmpty else { return }
            Task {
                let filled = await Task.detached { report.withRemovedHints(site: URL(filePath: folder)) }.value
                if states[folder] == .failed(report) { states[folder] = .failed(filled) }
            }
        }
    }

    /// The first port from 1313 that nothing holds on 127.0.0.1 or ::1, and
    /// that no server of ours is about to.
    nonisolated static func freePort(from first: UInt16 = 1313, except claimed: Set<Int> = []) -> UInt16? {
        (first..<first + 100).first { port in !claimed.contains(Int(port)) && free(port, v6: false) && free(port, v6: true) }
    }

    /// Whether a socket can bind `port` on loopback, without SO_REUSEADDR,
    /// so a wildcard listener on it counts as taken.
    nonisolated private static func free(_ port: UInt16, v6: Bool) -> Bool {
        let socket = Darwin.socket(v6 ? AF_INET6 : AF_INET, SOCK_STREAM, 0)
        guard socket >= 0 else { return false }
        defer { close(socket) }
        if v6 {
            var address = sockaddr_in6()
            address.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
            address.sin6_family = sa_family_t(AF_INET6)
            address.sin6_port = port.bigEndian
            address.sin6_addr = in6addr_loopback
            return withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(socket, $0, socklen_t(MemoryLayout<sockaddr_in6>.size)) == 0 }
            }
        }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr = in_addr(s_addr: UInt32(0x7F00_0001).bigEndian)
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(socket, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0 }
        }
    }

    /// One look through `$SHELL -l`, which fish, zsh and bash all take, with
    /// ten seconds for a slow profile. It reads until the shell has exited,
    /// not until its pipes close, so something a profile left running can't
    /// hold this up.
    nonisolated private static func findHugo() async -> HugoLookup {
        await Task.detached { lookForHugo() }.value
    }

    nonisolated private static func lookForHugo(tool: String = "hugo") -> HugoLookup {
        let shell = loginShell()
        let process = Process()
        process.executableURL = URL(filePath: shell)
        process.arguments = ["-l", "-c", HugoLookup.script(for: tool)]
        process.standardInput = FileHandle.nullDevice
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        let started = Date.now
        do {
            try process.run()
        } catch {
            return HugoLookup(shell: shell, launchError: error.localizedDescription, tool: tool)
        }
        let said = LookupOutput()
        let closed = DispatchSemaphore(value: 0)
        for (pipe, isError) in [(out, false), (err, true)] {
            pipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    closed.signal()
                } else {
                    said.append(data, isError: isError)
                }
            }
        }
        let stop = DispatchWorkItem {
            said.timedOut = true
            process.terminate()
        }
        // A shell stuck past its SIGTERM.
        let pid = process.processIdentifier
        let kill = DispatchWorkItem { _ = Darwin.kill(pid, SIGKILL) }
        let timeout = TimeInterval(HugoLookup.timeout)
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: stop)
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout + 2, execute: kill)
        process.waitUntilExit()
        stop.cancel()
        kill.cancel()
        // A moment for what's left to read, closed or not.
        for _ in 0..<2 { _ = closed.wait(timeout: .now() + 1) }
        out.fileHandleForReading.readabilityHandler = nil
        err.fileHandleForReading.readabilityHandler = nil
        return HugoLookup(shell: shell, status: process.terminationStatus,
                          signalled: process.terminationReason == .uncaughtSignal, timedOut: said.timedOut,
                          seconds: Date.now.timeIntervalSince(started), output: said.text.output, errors: said.text.errors, tool: tool)
    }

    /// What `hugo version` says, for a report, within five seconds.
    nonisolated private static func hugoVersion(path: String) async -> String? {
        await Task.detached {
            let process = Process()
            process.executableURL = URL(filePath: "/usr/bin/env")
            process.arguments = ["hugo", "version"]
            var environment = ProcessInfo.processInfo.environment
            environment["PATH"] = path
            process.environment = environment
            process.standardInput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            let out = Pipe()
            process.standardOutput = out
            guard (try? process.run()) != nil else { return nil }
            // Its whole tree, then SIGKILL to what ignores SIGTERM.
            let pid = process.processIdentifier
            let stop = DispatchWorkItem { ServerProcesses.stop(pid) }
            DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: stop)
            let data = out.fileHandleForReading.readDataToEndOfFile()
            stop.cancel()
            return HugoServer.version(in: String(decoding: data, as: UTF8.self))
        }.value
    }

    /// The user's login shell, from their account, then `$SHELL`.
    nonisolated private static func loginShell() -> String {
        #if DEBUG
        // `--login-shell <path>`: looks for `hugo` through that instead, so
        // T177 can test a shell without it, or a slow one.
        let args = CommandLine.arguments
        if let at = args.firstIndex(of: "--login-shell"), at + 1 < args.count { return args[at + 1] }
        #endif
        if let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell {
            let path = String(cString: shell)
            if !path.isEmpty { return path }
        }
        return ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
    }
}

/// A site's Preview log: `~/Library/Logs/Space Command/Preview <site>.log`,
/// one object per attempt, every attempt an entry after the last (T177). It
/// opens the file for each write, to append, so a Preview and a New post
/// sharing it can't overwrite each other, and a failed write stops nothing.
final class PreviewLog: Sendable {
    private let url: URL
    private static let lock = NSLock()

    init(site: String) {
        url = HugoPreview.log(of: site)
    }

    /// Starts this attempt's entry, first trimming the log if it's over its
    /// limit.
    func begin(_ title: String, folder: String) {
        Self.lock.withLock {
            let size = (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))[.size] as? Int) ?? 0
            if size > HugoLog.limit, let log = try? Data(contentsOf: url), let kept = HugoLog.trimmed(log) {
                try? kept.write(to: url, options: .atomic)
            }
            write(Data("\n\(HugoLog.mark)\(Self.timestamp()) \(title)\nin \(folder)\n".utf8))
        }
    }

    /// A step, timed.
    func note(_ line: String) {
        note([line])
    }

    /// A step, timed, then its detail under it.
    func note(_ lines: [String]) {
        let time = Self.timestamp().dropFirst(11).prefix(8)
        let text = lines.enumerated().map { $0 == 0 ? "[\(time)] \($1)\n" : "  \($1)\n" }.joined()
        Self.lock.withLock { write(Data(text.utf8)) }
    }

    /// What the server printed.
    func append(_ data: Data) {
        Self.lock.withLock { write(data) }
    }

    private func write(_ data: Data) {
        let path = url.path(percentEncoded: false)
        var descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
        // The folder only when it's missing, not on every write (CR-29).
        if descriptor < 0, errno == ENOENT {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
        }
        guard descriptor >= 0 else { return }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        try? handle.write(contentsOf: data)
    }

    /// Local time with its offset, as `2026-11-03T10:59:21-0700`.
    private static func timestamp() -> String {
        Date.ISO8601FormatStyle(timeZone: .current).format(.now)
    }
}

/// What the login shell said, as it comes, while looking for `hugo`.
private final class LookupOutput: @unchecked Sendable {
    private let lock = NSLock()
    private var output = Data()
    private var errors = Data()
    private var stopped = false

    func append(_ data: Data, isError: Bool) {
        lock.withLock { if isError { errors += data } else { output += data } }
    }

    var timedOut: Bool {
        get { lock.withLock { stopped } }
        set { lock.withLock { stopped = newValue } }
    }

    var text: (output: String, errors: String) {
        lock.withLock { (String(decoding: output, as: UTF8.self), String(decoding: errors, as: UTF8.self)) }
    }
}

/// A server's output as it comes, written to its log, the tail of each
/// stream kept for its error line, watched for the "Web Server is available
/// at …" line.
private final class ServerOutput: @unchecked Sendable {
    /// The address a server's line gives: Hugo's, Jekyll's, Hexo's or Eleventy's.
    static func serverAddress(in line: String) -> URL? {
        HugoServer.address(in: line) ?? StaticBlog.address(in: line) ?? Eleventy.address(in: line) ?? Astro.address(in: line)
    }

    private let lock = NSLock()
    private let log: PreviewLog
    private var written = 0
    private var output = ""
    private var errors = ""
    private var found = false
    /// Once it's up, each stream's unfinished line, and its rebuilds.
    private var partial: [Bool: String] = [:]
    private var rebuilds = HugoRebuilds()
    private static let kept = 8_000

    init(log: PreviewLog) {
        self.log = log
    }

    /// What a read found: the server's address, the first time it's seen,
    /// and whether a rebuild ended, so `settle()` should follow.
    struct Read {
        var address: URL?
        var roundEnded = false
    }

    /// Adds what was read.
    func append(_ data: Data, isError: Bool) -> Read {
        let chunk = String(decoding: data, as: UTF8.self)
        lock.lock()
        defer { lock.unlock() }
        // A server left running can't fill the disk; how it ends still goes in.
        if written <= HugoLog.runLimit {
            written += data.count
            log.append(data)
            if written > HugoLog.runLimit { log.note("Its output stops here in the log: over 1 MB this run.") }
        }
        if isError { errors = String((errors + chunk).suffix(Self.kept)) } else { output = String((output + chunk).suffix(Self.kept)) }
        guard !found else { return Read(roundEnded: rebuild(chunk, isError: isError)) }
        // Whole lines only, so a port cut off mid-read isn't taken.
        let text = isError ? errors : output
        guard let end = text.lastIndex(where: \.isNewline),
              let address = text[..<end].split(whereSeparator: \.isNewline).lazy.compactMap({ Self.serverAddress(in: String($0)) }).first else {
            return Read()
        }
        found = true
        return Read(address: address)
    }

    /// Reads a running server's whole lines for its rebuilds.
    private func rebuild(_ chunk: String, isError: Bool) -> Bool {
        var text = (partial[isError] ?? "") + chunk
        guard let end = text.lastIndex(where: \.isNewline) else {
            partial[isError] = String(text.suffix(Self.kept))
            return false
        }
        let lines = text[..<end].split(whereSeparator: \.isNewline)
        text = String(text[text.index(after: end)...])
        partial[isError] = text
        var ended = false
        for line in lines where rebuilds.read(String(line)) { ended = true }
        return ended
    }

    /// The rebuild that ended: nil when nothing changed, else its errors, or
    /// nil inside when it built.
    func settle() -> [String]?? {
        lock.lock()
        defer { lock.unlock() }
        guard rebuilds.settle() else { return nil }
        return .some(rebuilds.broken)
    }

    var text: (output: String, errors: String) {
        lock.lock()
        defer { lock.unlock() }
        return (output, errors)
    }
}

extension HugoReport {
    /// With hints for what Hugo removed, its front matter fields' pages read
    /// from the site's files.
    nonisolated func withRemovedHints(site: URL) -> HugoReport {
        var report = self
        report.addRemovedHints { HugoThemes.pages(using: $0.name, site: site) }
        return report
    }
}
