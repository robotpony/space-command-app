import Foundation

// Spike: run `hugo server -D` from an unsandboxed, hardened-runtime app.
//
//   HugoSpike <site folder> [seconds] [--shell <path>] [--crash]
//
// Finds hugo through the login shell's PATH (an app launched from the Finder gets a
// minimal environment), starts the server, reads its URL, checks the page answers,
// and stops it after `seconds` (default 5). `--crash` aborts instead of stopping, to
// show the server still goes away when the app dies.

setlinebuf(stdout)
let args = CommandLine.arguments
guard args.count > 1 else { print("usage: HugoSpike <site> [seconds] [--shell <path>] [--crash]"); exit(2) }
let site = URL(filePath: (args[1] as NSString).expandingTildeInPath)
let seconds = args.dropFirst(2).compactMap(Double.init).first ?? 5
let crash = args.contains("--crash")
let started = Date()
func ms() -> String { String(format: "%4.0f ms", Date().timeIntervalSince(started) * 1000) }

print("PATH the app was given: \(ProcessInfo.processInfo.environment["PATH"] ?? "(none)")")

// MARK: - Find hugo through the login shell

/// The user's login shell, from the directory service rather than $SHELL, which a Finder launch may not set.
func loginShell() -> String {
    if let i = args.firstIndex(of: "--shell") { return args[i + 1] }
    return getpwuid(getuid()).flatMap { String(validatingCString: $0.pointee.pw_shell) } ?? "/bin/zsh"
}

/// Ask a login, interactive shell where hugo is, between markers so shell greetings don't get in the way.
func findHugo(shell: String) -> String? {
    let process = Process()
    process.executableURL = URL(filePath: shell)
    process.arguments = ["-l", "-i", "-c", "echo __SC__; command -v hugo; echo __SC__"]
    let out = Pipe()
    process.standardOutput = out
    process.standardError = FileHandle.nullDevice
    process.standardInput = FileHandle.nullDevice
    do { try process.run() } catch { print("shell FAILED: \(error.localizedDescription)"); return nil }
    process.waitUntilExit()
    let text = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    let parts = text.components(separatedBy: "__SC__\n")
    guard parts.count >= 3 else { return nil }
    let path = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
    return path.isEmpty ? nil : path
}

let shell = loginShell()
guard let hugo = findHugo(shell: shell) else {
    print("\(ms()) hugo not found through \(shell). Install it with `brew install hugo`.")
    exit(1)
}
print("\(ms()) found \(hugo) through \(shell)")

// MARK: - Pick a port

/// Hugo's own check only tries IPv4, so it happily shares 1313 with a server already on
/// IPv6 `*:1313`, and `localhost` then reaches the other one. Pick a port free on both.
func isFree(_ port: UInt16) -> Bool {
    func bind4() -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0); defer { close(fd) }
        var addr = sockaddr_in(); addr.sin_family = sa_family_t(AF_INET); addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        return withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0 } }
    }
    func bind6() -> Bool {
        let fd = socket(AF_INET6, SOCK_STREAM, 0); defer { close(fd) }
        var addr = sockaddr_in6(); addr.sin6_family = sa_family_t(AF_INET6); addr.sin6_port = port.bigEndian
        addr.sin6_addr = in6addr_loopback
        return withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in6>.size)) == 0 } }
    }
    return bind4() && bind6()
}

guard let port = (1313...1399).first(where: { isFree(UInt16($0)) }) else { print("no free port in 1313–1399"); exit(1) }
print("\(ms()) port \(port) is free on 127.0.0.1 and ::1\(port == 1313 ? "" : " (1313 is taken)")")

// MARK: - Run the server

// hugo runs under a tiny sh watchdog that holds our pipe as its stdin. If the app dies
// for any reason, the pipe closes, `read` returns, and the watchdog stops hugo.
let server = Process()
server.executableURL = URL(filePath: "/bin/sh")
server.arguments = ["-c", "\"$0\" server -D --source \"$1\" --port \"$2\" --bind 127.0.0.1 & pid=$!; read _; kill $pid; wait $pid", hugo, site.path, String(port)]
server.currentDirectoryURL = site
let keepalive = Pipe()
let output = Pipe()
server.standardInput = keepalive
server.standardOutput = output
server.standardError = output

nonisolated(unsafe) var serverURL: URL?
nonisolated(unsafe) var lines: [String] = []
output.fileHandleForReading.readabilityHandler = { handle in
    let chunk = String(decoding: handle.availableData, as: UTF8.self)
    for line in chunk.split(separator: "\n") {
        lines.append(String(line))
        // "Web Server is available at http://localhost:1313/ (bind address 127.0.0.1)"
        // Open 127.0.0.1 rather than the printed localhost, which may resolve to ::1 first.
        if serverURL == nil, line.contains("Web Server is available") {
            serverURL = URL(string: "http://127.0.0.1:\(port)/")
        }
    }
}

do { try server.run() } catch { print("run FAILED: \(error.localizedDescription)"); exit(1) }
print("\(ms()) started sh watchdog pid \(server.processIdentifier)")

for _ in 0..<300 where serverURL == nil { try await Task.sleep(for: .milliseconds(100)) }
guard let url = serverURL else {
    print("\(ms()) no server URL after 30 s. Last output:")
    lines.suffix(10).forEach { print("  \($0)") }
    exit(1)
}
print("\(ms()) server up at \(url)")

let (data, response) = try await URLSession.shared.data(from: url)
let title = String(decoding: data, as: UTF8.self).range(of: #"<title>[^<]*</title>"#, options: .regularExpression)
    .map { String(String(decoding: data, as: UTF8.self)[$0]) } ?? "(no title)"
print("\(ms()) GET \(url) -> \((response as? HTTPURLResponse)?.statusCode ?? 0), \(data.count) bytes, \(title)")

try await Task.sleep(for: .seconds(seconds))

if crash {
    print("\(ms()) aborting without stopping the server (watchdog pid \(server.processIdentifier))")
    abort()
}

// A normal quit: close the keepalive pipe, which tells the watchdog to stop hugo.
try keepalive.fileHandleForWriting.close()
server.waitUntilExit()
print("\(ms()) stopped, watchdog exit \(server.terminationStatus)")
// A plain TCP connect, so no HTTP cache or kept-alive connection can answer for the server.
func listening(_ port: Int) -> Bool {
    let fd = socket(AF_INET, SOCK_STREAM, 0); defer { close(fd) }
    var addr = sockaddr_in(); addr.sin_family = sa_family_t(AF_INET); addr.sin_port = UInt16(port).bigEndian
    addr.sin_addr.s_addr = inet_addr("127.0.0.1")
    return withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0 } }
}
print("\(ms()) server still listening after stop: \(listening(port))")
