# /debug-release

Build the app as it stands in the Release configuration and run it, for timing and review.

Run: tools/debug.sh release

It regenerates the Xcode project from `project.yml`, builds the app (`SpaceCommand`, Release, signed with Developer ID, never notarized) into `.build/xcode-release`, separate from Debug's `.build/xcode`, quits a copy that's already running, and opens the new one on your real folders. A cold build takes about a minute. On a failed build it prints the errors and leaves the running copy alone.

Debug-only flags (`--snapshot`, `--store`, `--trace-windows` and the rest) don't exist in Release.

Report whether it built and is running. To go back to the Debug copy, run `/debug`.
