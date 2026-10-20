# Motion

Part of the [design log](README.md).

Drafted 2026-10-16. The "proposed" rows aren't mocked: HTML motion looks too different from SwiftUI's, so they're reviewed in the running app and settled there.

**Rules**

- Motion shows a change of state: something appeared, moved, finished, or was refused. Nothing moves to decorate.
- System animations only (SwiftUI's default and snappy springs), short (around 0.2s). No custom curves to tune per view.
- The app doesn't move things the user didn't cause, with one exception on trial: items that arrive from a file change accordion in, so you see what it noticed. Revert if it's too much.
- One looping animation: the live dot on a running preview server.
- Reduce Motion: movement becomes a crossfade or an instant change, the pulse becomes a still halo, and smooth scrolling jumps.
- **Show fewer animations (decided 2026-10-19, question 66).** A switch in Settings › General, under Appearance, beside Quiet Mode, off by default. On, the app uses its Reduce Motion fallbacks even when the system's Reduce Motion is off: the same fallbacks, not a third set. The system setting still turns them on by itself. Why: some people want a calmer panel without changing every app on the Mac.
  As built (0.69.0): `Preferences.reducesMotion` is the system setting or the switch, read at the three existing Reduce Motion checks (the panel's slide, search's transition, Posts' year jumps). Rows and cards that open still don't check it (see What's built).

**Moments**

| Moment | Motion | Status |
|---|---|---|
| Search on ⌘F | slides in under the header; Esc reverses it | decided |
| Completing an item | box fills and the text strikes through; the row stays until it rolls off (see `tasks.md` › Roll-off) | decided |
| Completing an item that moves | when ticking an item changes where it sits (the focus card's item into the list, a `BUGS.md` report into Fixed, a sort), it first stays put showing its finished state (box filled, struck through) for about 0.6s, fades out over 0.2s, and fades in at its new place over 0.2s; the rows around it don't move during the pause, then close the gap with the list's default move. Same under Reduce Motion (fades are allowed). Why: keep the user anchored in their world; nothing jumps out from under the click (decided 2026-10-18) | decided |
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
| Clipboard transform | the clip row updates in place; a copy with the ␣⌘ marker gets a still Terracotta dot until opened, others get none (`clipboard.md`, 2026-10-20) | proposed |
| Onboarding | steps crossfade; found folders appear as the scan finds them, no counters ticking up | proposed |

**Completing an item that moves, as built (0.65.3).** Ticking a row or the focus card holds the shown list, with the item drawn finished, until the write is read back (2 s at most), plus about 0.6 s. If the item's place then differs (card, or group, section and index), it fades out over 0.2 s, the live list takes over with `.snappy` while it's unseen, and it fades in over 0.2 s at its new place; if its place is the same, the hold just ends. Items are followed by file and anchor text, so a `BUGS.md` report that moves to Fixed is tracked. ⌘Z does the same for every row whose done state flipped. Reduce Motion is the same. A refusal, or leaving the view, drops the hold. Not covered yet: an idea's Let Go from its action row, and undo on other tabs.

**Rows let into Today, as built (0.80.0).** The first built piece of Items arriving: when Squash Done frees budget slots in Today, the rows that come in get a Sage tint at 22% that fades over 1.2 s. The accordion and other file-change arrivals are still to come.

**As built, for the review (0.56.0)**

Every built animation, read from the code on 2026-10-18, for the review in the running app with the user (PLAN's Motion box):

- System springs throughout: `.snappy`, 0.2s for opening things, 0.3s for values and scrolling. One exception is the list's bottom fade, which fades in and out over 0.15s with ease-out. It's a fade, not a move, so it's left as is unless the review says otherwise.
- Search slides in under the header; under Reduce Motion it fades instead (`PanelView`).
- The panel slides in from its docked edge; under Reduce Motion it fades in place (`DockPanel`).
- Rows and cards that open (an item's details, a post, a clip, a health flag, the focus card, Since, a section's hidden rows) open with a 0.2s spring, and their contents fade in. Reduce Motion isn't checked here yet.
- The progress line's fill and the health card's plan bar animate to their new values over 0.3s, and the count rolls its digits.
- Posts' year row scrolls to the year with a spring, and jumps under Reduce Motion.

Not built yet: items arriving from a file change (decided, on trial), an item leaving a view, idea → task, the preview server's pulse, and every row marked proposed in the table above. Review these in the running app, one at a time:

1. Rows that open: should they skip the spring under Reduce Motion, as search does?
2. Switching tabs: keep it instant?
3. Changing scope: crossfade the list, or keep it instant?
4. Refused write: border to Terracotta with the reason, and no shake?
5. Moving focus: crossfade the card, while the old item moves into its group?
6. Clipboard transform: update the clip row in place?
7. Onboarding: crossfade the steps, with found folders appearing as the scan finds them?
