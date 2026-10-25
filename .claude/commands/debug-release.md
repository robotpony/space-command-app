# /debug-release

Build the app as it stands in the Release configuration and run it, for timing and review.

Run: tools/debug.sh release [store]

It regenerates the Xcode project from `project.yml`, builds the direct build (`SpaceCommand`, Release, signed with Developer ID, never notarized) into `.build/xcode-release`, separate from Debug's `.build/xcode`, quits a copy of either build that's already running, and opens the new one on your real folders. Pass `store` for the sandboxed build instead. A cold build takes about a minute. On a failed build it prints the errors and leaves the running copy alone.

Debug-only flags (`--snapshot`, `--store`, `--trace-windows` and the rest) don't exist in Release. Like a `/debug` build, it runs as an alpha, 14 days from its build date, until a licence key is published.

Report whether it built and is running. To go back to the Debug copy, run `/debug`.
