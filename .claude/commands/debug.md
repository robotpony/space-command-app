# /debug

Build the app as it stands and run it, for review.

Run: tools/debug.sh [store]

It regenerates the Xcode project from `project.yml`, builds the direct build (`SpaceCommand`, Debug) into `.build/xcode`, quits a copy that's already running, and opens the new one with `--sample` (sample items in the Tasks tab, until the tabs read real folders). Pass `store` for the sandboxed build instead. On a failed build it prints the errors and leaves the running copy alone; the full log is `.build/xcode-build.log`.

Report whether it built and is running, and what's on screen to review (the app lives in the menu bar: left-click the ␣⌘ mark for the tray, right-click for Show Panel, About, Settings and Quit).
