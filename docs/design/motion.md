# Motion

Part of the [design log](README.md).

Drafted 2026-10-16. The "proposed" rows aren't mocked: HTML motion looks too different from SwiftUI's, so they're reviewed in the running app and settled there.

**Rules**

- Motion shows a change of state: something appeared, moved, finished, or was refused. Nothing moves to decorate.
- System animations only (SwiftUI's default and snappy springs), short (around 0.2s). No custom curves to tune per view.
- The app doesn't move things the user didn't cause, with one exception on trial: items that arrive from a file change accordion in, so you see what it noticed. Revert if it's too much.
- One looping animation: the live dot on a running preview server.
- Reduce Motion: movement becomes a crossfade or an instant change, the pulse becomes a still halo, and smooth scrolling jumps.

**Moments**

| Moment | Motion | Status |
|---|---|---|
| Search on ⌘F | slides in under the header; Esc reverses it | decided |
| Completing an item | box fills and the text strikes through; the row stays until it rolls off (see `tasks.md` › Roll-off) | decided |
| ⌘Z | the same change, reversed; no toast | decided |
| Item leaving a view | fades out | decided (mock) |
| Idea → task | the ring morphs into a box | decided (mock) |
| Preview server | the Sage dot pulses, faster while starting | decided (mock) |
| Panel and popover appearing | system popover animation; the dockable panel slides in from the edge it's docked to (Reduce Motion: fades in place) | decided |
| Switching tabs | instant | proposed |
| Changing scope | the list crossfades | proposed |
| Items arriving from a file change | accordion in: the row's height opens from zero, like search (Reduce Motion: appear in place with a Sage tint that fades over about a second); reorders use the list's default move | decided, on trial |
| Refused write | the box border turns Terracotta and the reason appears; no shake | proposed |
| Moving focus | the focus card crossfades to the new item; the old one moves into its group | proposed |
| Progress line | its fill and its count animate to the new value | built (0.28.0) |
| Clipboard transform | the clip row updates in place; unread copies get a still dot | proposed |
| Onboarding | steps crossfade; found folders appear as the scan finds them, no counters ticking up | proposed |
