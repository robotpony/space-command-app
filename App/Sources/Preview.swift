import AppKit
import Darwin
import SpaceCommandCore

/// Preview: one `hugo server` per site, started from the Posts tab, by the
/// site's folder (docs/design/posts.md, Finishing Phase 11). `hugo` runs from
/// the login shell's `PATH`, since an app launched from the Dock doesn't
/// get it. The port is read from `hugo`'s own output, never assumed. Every
/// server stops on quit, when its site's posts are hidden, and when its
/// folder goes. A `hugo server` already running in the site's folder,
/// started outside the app, is used rather than a second one started: it's
/// shown as outside, and ■ only stops showing it, never stopping it (T161).
/// Ours gets a port free over IPv4 and IPv6 alike, unless the command sets
/// one, so localhost can't reach another server on it. Each start writes its
/// output to a log, replaced at the next start.
@MainActor @Observable
final class HugoPreview {
    static let shared = HugoPreview()

    enum State: Equatable {
        case starting
        /// Up, at this address: scheme, host and port, without the site's path.
        case running(URL)
        /// `hugo` isn't on the login shell's `PATH`.
        case missing
        /// It stopped on its own, with `hugo`'s last error line.
        case failed(String?, HugoServer.Failure)
    }

    /// Each site's server, by folder; a stopped one has no entry.
    private(set) var states: [String: State] = [:]
    /// Sites whose running server was started outside the app, by folder.
    private(set) var outside: Set<String> = []
    @ObservationIgnored private var servers: [String: Process] = [:]
    /// What to open once a starting server is up: Preview on a post.
    @ObservationIgnored private var pending: [String: (URL) -> Void] = [:]
    /// The login shell's `PATH`, once `hugo` was found on it.
    @ObservationIgnored private var shellPath: String?

    #if DEBUG
    /// `--preview-state <starting|running|failed|missing>`: every site's deck
    /// shows that, on :1313, without running anything, for `--snapshot`.
    private static let fixed: State? = {
        let args = CommandLine.arguments
        guard let at = args.firstIndex(of: "--preview-state"), at + 1 < args.count else { return nil }
        return switch args[at + 1] {
        case "starting": .starting
        case "running": .running(URL(string: "http://localhost:1313")!)
        case "missing": .missing
        case "failed": .failed("failed to load config: \"hugo.toml:2:14\": unmarshal failed: toml: basic strings cannot have new lines", .site)
        default: nil
        }
    }()
    #endif

    func state(of folder: String) -> State? {
        #if DEBUG
        if let fixed = Self.fixed { return fixed }
        #endif
        return states[folder]
    }

    /// ▶, or Preview on a post: starts the site's server if it isn't
    /// running, then opens what `open` makes of its address.
    func start(_ folder: String, site: String, then open: ((URL) -> Void)? = nil) {
        switch states[folder] {
        case .running(let address)? where !outside.contains(folder):
            open?(address)
            return
        case .running?:
            // Someone else's: still there, or it's started again (or ours).
            states[folder] = nil
            outside.remove(folder)
        case .starting?:
            if let open { pending[folder] = open }
            return
        default:
            break
        }
        states[folder] = .starting
        pending[folder] = open
        Task {
            let shellPath = await hugoPATH()
            // ■ while the shell was looked in.
            guard states[folder] == .starting else { return }
            guard let shellPath else {
                states[folder] = .missing
                pending[folder] = nil
                return
            }
            // One already serving the site, started outside the app: use it.
            let ours = Set(servers.values.map(\.processIdentifier))
            let resolved = URL(filePath: folder).resolvingSymlinksInPath().path
            if let found = await Self.listeners().first(where: { !ours.contains($0.pid) && $0.folder == resolved }) {
                guard states[folder] == .starting else { return }
                outside.insert(folder)
                states[folder] = .running(found.address)
                pending.removeValue(forKey: folder)?(found.address)
                return
            }
            guard states[folder] == .starting else { return }
            run(folder, site: site, path: shellPath)
        }
    }

    /// The login shell's `PATH` when `hugo` is on it, looked for once it's
    /// found and again each time it isn't. New post runs `hugo` with it too.
    func hugoPATH() async -> String? {
        if shellPath == nil { shellPath = await Self.findHugo() }
        return shellPath
    }

    /// ■: stops the site's server, or puts away its error.
    func stop(_ folder: String) {
        pending[folder] = nil
        states[folder] = nil
        // Someone else's keeps running; it's only no longer shown.
        if outside.remove(folder) != nil { return }
        servers.removeValue(forKey: folder)?.terminate()
    }

    /// Whether the site's running server was started outside the app.
    func isOutside(_ folder: String) -> Bool { outside.contains(folder) }

    func stopAll() {
        for folder in Array(states.keys) { stop(folder) }
    }

    /// Stops the servers of sites no longer found: a folder removed, or no
    /// longer a site.
    func keep(only folders: Set<String>) {
        for folder in states.keys where !folders.contains(folder) { stop(folder) }
    }

    /// Where a site's server output goes: `~/Library/Logs/Space Command/Preview <site>.log`,
    /// the Console app's usual place.
    static func log(of site: String) -> URL {
        let name = "Preview " + site.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-") + ".log"
        return URL.libraryDirectory.appending(path: "Logs/Space Command").appending(path: name)
    }

    /// Show Log: the site's log, in Console.
    static func showLog(of site: String) {
        let log = log(of: site)
        guard let console = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Console") else {
            NSWorkspace.shared.open(log)
            return
        }
        NSWorkspace.shared.open([log], withApplicationAt: console, configuration: NSWorkspace.OpenConfiguration())
    }

    private func run(_ folder: String, site: String, path: String) {
        var command = Preferences.shared.previewCommand
        // hugo's own fallback checks only 127.0.0.1, so a server on the port
        // over IPv6 would answer localhost (T154, T161).
        if !HugoServer.setsPort(command), let port = Self.freePort() { command += " --port \(port)" }
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        // `exec`, so ■ and quit stop `hugo` itself, not only the shell.
        process.arguments = ["-c", "exec " + command]
        process.currentDirectoryURL = URL(filePath: folder)
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = path
        process.environment = environment
        let output = ServerOutput(log: Self.startLog(of: site, command: command, folder: folder))
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        process.standardInput = FileHandle.nullDevice
        for (pipe, isError) in [(out, false), (err, true)] {
            pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let data = handle.availableData
                guard !data.isEmpty, let address = output.append(data, isError: isError) else { return }
                Task { @MainActor in self?.up(folder, process, at: address) }
            }
        }
        process.terminationHandler = { [weak self] ended in
            // What's left to read, so a quick exit's error isn't lost.
            for (pipe, isError) in [(out, false), (err, true)] {
                pipe.fileHandleForReading.readabilityHandler = nil
                if let rest = try? pipe.fileHandleForReading.readToEnd(), !rest.isEmpty {
                    _ = output.append(rest, isError: isError)
                }
            }
            output.close()
            let status = ended.terminationStatus
            let signalled = ended.terminationReason == .uncaughtSignal
            Task { @MainActor in self?.ended(folder, process, status: status, signalled: signalled, output: output) }
        }
        do {
            try process.run()
            servers[folder] = process
        } catch {
            states[folder] = .failed(error.localizedDescription, .command)
            pending[folder] = nil
        }
    }

    private func up(_ folder: String, _ process: Process, at address: URL) {
        guard servers[folder] === process, states[folder] == .starting else { return }
        states[folder] = .running(address)
        pending.removeValue(forKey: folder)?(address)
    }

    private func ended(_ folder: String, _ process: Process, status: Int32, signalled: Bool, output: ServerOutput) {
        // Stopped by ■, Hide Posts or quit: nothing to say.
        guard servers[folder] === process else { return }
        servers[folder] = nil
        pending[folder] = nil
        if status == 0 || signalled {
            states[folder] = nil
        } else {
            let text = output.text
            states[folder] = .failed(HugoServer.errorLine(in: text.errors, folder: folder)
                                     ?? HugoServer.errorLine(in: text.output, folder: folder),
                                     HugoServer.failure(status: status, output: text.output + "\n" + text.errors))
        }
    }

    /// A new log for this start, headed by what ran where; nil when it can't
    /// be written, which doesn't stop the server.
    private static func startLog(of site: String, command: String, folder: String) -> FileHandle? {
        let log = log(of: site)
        let head = "\(Date.now.formatted(.iso8601)) \(command)\nin \(folder)\n\n"
        try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? Data(head.utf8).write(to: log)) != nil, let handle = try? FileHandle(forWritingTo: log) else { return nil }
        _ = try? handle.seekToEnd()
        return handle
    }

    /// The `hugo` servers listening now, from `lsof`; none when it can't say
    /// (the sandboxed build can't see other processes).
    nonisolated private static func listeners() async -> [HugoServer.Listener] {
        await Task.detached {
            func lsof(_ arguments: [String]) -> String {
                let process = Process()
                process.executableURL = URL(filePath: "/usr/sbin/lsof")
                process.arguments = ["-nP", "-a", "-c", "hugo"] + arguments + ["-F", "pn"]
                process.standardInput = FileHandle.nullDevice
                process.standardError = FileHandle.nullDevice
                let out = Pipe()
                process.standardOutput = out
                guard (try? process.run()) != nil else { return "" }
                let data = out.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                return String(decoding: data, as: UTF8.self)
            }
            let sockets = lsof(["-iTCP", "-sTCP:LISTEN"])
            guard !sockets.isEmpty else { return [] }
            return HugoServer.listeners(sockets: sockets, folders: lsof(["-d", "cwd"]))
        }.value
    }

    /// The first port from 1313 that nothing holds on 127.0.0.1 or ::1.
    nonisolated static func freePort(from first: UInt16 = 1313) -> UInt16? {
        (first..<first + 100).first { port in free(port, v6: false) && free(port, v6: true) }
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

    /// The login shell's `PATH`, when `hugo` is on it; nil when it isn't, so
    /// the next ▶ looks again. Read through `$SHELL -l`, which fish, zsh and
    /// bash all take, with ten seconds for a slow profile.
    nonisolated private static func findHugo() async -> String? {
        await Task.detached {
            let process = Process()
            process.executableURL = URL(filePath: loginShell())
            process.arguments = ["-l", "-c", "printenv PATH; command -v hugo"]
            process.standardInput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            let out = Pipe()
            process.standardOutput = out
            guard (try? process.run()) != nil else { return nil }
            let timeout = DispatchWorkItem { process.terminate() }
            DispatchQueue.global().asyncAfter(deadline: .now() + 10, execute: timeout)
            let data = out.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            timeout.cancel()
            let lines = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init)
            guard lines.count >= 2, lines.last?.hasPrefix("/") == true else { return nil }
            return lines[lines.count - 2]
        }.value
    }

    /// The user's login shell, from their account, then `$SHELL`.
    nonisolated private static func loginShell() -> String {
        if let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell {
            let path = String(cString: shell)
            if !path.isEmpty { return path }
        }
        return ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
    }
}

/// A server's output as it comes, written to its log, the tail of each
/// stream kept for its error line, watched for the "Web Server is available
/// at …" line.
private final class ServerOutput: @unchecked Sendable {
    private let lock = NSLock()
    private var log: FileHandle?
    private var output = ""
    private var errors = ""
    private var found = false
    private static let kept = 8_000

    init(log: FileHandle?) {
        self.log = log
    }

    func close() {
        lock.lock()
        defer { lock.unlock() }
        try? log?.close()
        log = nil
    }

    /// Adds what was read, and returns the server's address the first time
    /// it's seen.
    func append(_ data: Data, isError: Bool) -> URL? {
        let chunk = String(decoding: data, as: UTF8.self)
        lock.lock()
        defer { lock.unlock() }
        try? log?.write(contentsOf: data)
        if isError { errors = String((errors + chunk).suffix(Self.kept)) } else { output = String((output + chunk).suffix(Self.kept)) }
        guard !found else { return nil }
        // Whole lines only, so a port cut off mid-read isn't taken.
        let text = isError ? errors : output
        guard let end = text.lastIndex(where: \.isNewline),
              let address = text[..<end].split(whereSeparator: \.isNewline).lazy.compactMap({ HugoServer.address(in: String($0)) }).first else {
            return nil
        }
        found = true
        return address
    }

    var text: (output: String, errors: String) {
        lock.lock()
        defer { lock.unlock() }
        return (output, errors)
    }
}
