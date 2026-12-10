import Foundation

/// The shell that finds the user's command-line tools (`hugo`, `zed` and the
/// like) as their terminal would: their login shell, from their account,
/// then `$SHELL`. Preview's lookup and the Opener's both ask here, so both
/// take the same shell, and `--login-shell` (Debug) for both.
enum LoginShell {
    nonisolated static func path() -> String {
        #if DEBUG
        // `--login-shell <path>`: looks for tools through that instead, so
        // T177 can test a shell without them, or a slow one.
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
