# /hang-watch

Sample the running Space Command while VS Code installs an update, to see what its main thread waits on (T155). Read-only: it never launches, activates or quits anything.

Run in the background: tools/hang-watch.sh [now] [--seconds n]

- With no argument it waits for VS Code's updater to log "Beginning installation", then samples for 90 s, through the install and the relaunch's verification.
- `now` samples straight away, for a beachball that's happening.
- `sample` attaches to Debug builds (`/debug`). A Release build needs `sudo spindump` instead.

Beside each sample, `-stats.txt` records how long the copy had run, its memory footprint, open files, threads and whether VS Code's updater was running, before and after. Compare it with a freshly launched copy's (`now --seconds 3`) to tell growth in a long-running copy from an outside app's install.

When it finishes, read the sample in `.build/hang/`: look at the main thread (Thread 0's heaviest stacks) for what it blocked on, and report that to the user.
