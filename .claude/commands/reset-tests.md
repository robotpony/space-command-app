# /reset-tests

Put the playtest folder, `~/projects/test`, back as first written, so the user can test again from a clean start.

Run: tools/test-folder.sh

It moves the old folder to the Trash (as `test-<timestamp>`), rebuilds every case (ticks unticked, follows, ignores and created files gone, the git repos recommitted), rewrites its `README.md`, and takes any `test/` entries out of `~/projects/.spacecommand.toml` (keeping a `.bak`). It refuses a folder that isn't the playtest folder.

Report what it rebuilt and anything it took out of the config. Remind the user that app-side state isn't in files: Settings › Advanced › Hidden brings back Not Now answers and hidden checks, and Reset Panel State clears the last file used. A running Space Command picks up the new files by itself.

When a new feature needs a human check, add its case to `tools/test-folder.sh` (and its README text there), not only to the folder, so a reset keeps it.
