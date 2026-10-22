# /debug-test

Build the app as it stands and run it as a test run: a throwaway index and settings, so the user's real folders and settings are left alone, and its own folder configs.

Run: tools/debug.sh test [--folder <path>] [--quit | --beside]

- With no `--folder`, every run starts fresh (`--store .build/test-run/index.sqlite --reset-all`), so the welcome opens: use it to rehearse onboarding.
- `--folder <path>` grants that folder instead and skips the welcome: `~/projects/test` (after `/reset-tests`) or `.build/demo-world` (after `tools/demo-world.sh`). Pass the path the user names, if any.
- If the user's own copy is running, the script refuses (exit 2) rather than quit it. Ask the user first: quit it (`--quit`, one copy at a time, as hand tests want), or run beside it (`--beside`). Never pass `--quit` without their yes.

Before it runs, tell the user, one point per line:

- "Open at login" in the welcome registers the real login item, for this Debug build. Leave it off, or turn it off again in Settings › General before quitting.
- Add Tour writes a `Space Command Tour/` folder into the folder picked. Pick a scratch or playtest folder for it. Leave Out, ignores and the rest stay in the test run (`.build/test-run/config`).
- A shortcut set in the test run is the test run's own, but while both copies run (`--beside`), the same shortcut goes to whichever registered it first.

Report whether it built and is running, and say how to get back: quit the test copy, then `/debug` for their own copy.
