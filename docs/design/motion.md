# Motion

Part of the [design log](README.md).

Drafted 2026-10-16. Every row is now decided and built (0.101.0); they weren't mocked, since HTML motion looks too different from SwiftUI's, and the review in the running app is T70.

**Rules**

- Motion shows a change of state: something appeared, moved, finished, or was refused. Nothing moves to decorate.
- System animations only (SwiftUI's default and snappy springs), short (around 0.2s). No custom curves to tune per view.
- The app doesn't move things the user didn't cause, with one exception on trial: items that arrive from a file change accordion in, so you see what it noticed. Revert if it's too much.
- Looping animations only where something is running: Preview's ⏹, which fades quickly while a server starts and slowly while it runs (0.167.0; a pulsing ▶ in 0.164.0), and the launch wait's "Catching up" line (0.156.2).
- Reduce Motion: movement becomes a crossfade or an instant change, the pulse becomes a still halo, and smooth scrolling jumps.
- **Show fewer animations (decided 2026-10-19, question 66).** A switch in Settings › Appearance, beside Appearance, off by default. On, the app uses its Reduce Motion fallbacks even when the system's Reduce Motion is off: the same fallbacks, not a third set. The system setting still turns them on by itself. Why: some people want a calmer panel without changing every app on the Mac. Superseded 2026-11-05 (question 143; `settings.md` › The review): the switch is cut, and the panel follows the system's Reduce Motion only.
  As built (0.69.0): `Preferences.reducesMotion` is the system setting or the switch, read at the three existing Reduce Motion checks (the panel's slide, search's transition, Posts' year jumps). Rows and cards that open check it too since 0.83.3.

**Moments**

| Moment | Motion | Status |
|---|---|---|
| Search on ⌘F | slides in under the header; Esc reverses it | decided |
| Completing an item | one sequence wherever an item is ticked, by its box, Space or Complete: the box fills, the text strikes through about 0.25 s later, and the row holds about 0.6 s; then a row that stays in its view stays struck until it rolls off (see `tasks.md` › Roll-off), and one that leaves it fades over 0.2 s (the user, 2026-11-12, questions 129–130) | built (0.165.2, T235) |
| Completing an item that moves | when ticking an item changes where it sits (the focus card's item into the list, a `BUGS.md` report into Fixed, a sort), it first stays put showing its finished state (box filled, struck through) for about 0.6s, fades out over 0.2s, and fades in at its new place over 0.2s; the rows around it don't move during the pause, then close the gap with the list's default move. Same under Reduce Motion (fades are allowed). Why: keep the user anchored in their world; nothing jumps out from under the click (decided 2026-10-18) | decided |
| ⌘Z | the same change, reversed; no toast | decided |
| Item leaving a view | fades out | decided (mock) |
| Idea → task | the ring morphs into a box | decided (mock) |
| Preview server | the Sage dot pulses, faster while starting; since 0.167.0 the ⏹ fades instead, quickly while starting, slowly while running, and holds still under Reduce Motion | built (0.91.0, 0.167.0) |
| Panel and popover appearing | system popover animation; the dockable panel slides in from the edge it's docked to (Reduce Motion: fades in place) | decided |
| Switching tabs | instant | decided |
| Changing scope | the list crossfades, about 0.15 s | decided |
| Items arriving from a file change | accordion in: the row's height opens from zero, like search (Reduce Motion: appear in place with a Sage tint that fades over about a second); reorders use the list's default move | decided, on trial |
| Refused write | the box border turns Terracotta and the reason appears; no shake | decided |
| Moving focus | the focus card crossfades to the new item; the old one moves into its group | decided |
| Progress line | its fill and its count animate to the new value | built (0.28.0) |
| Clipboard transform | the clip row updates in place; a copy with the ␣⌘ marker gets a still Terracotta dot until opened, others get none (`clipboard.md`, 2026-10-20) | decided |
| Onboarding | steps crossfade; found folders appear as the scan finds them, no counters ticking up | decided |

**Completing an item that moves, as built (0.65.3).** Ticking a row or the focus card holds the shown list, with the item drawn finished, until the write is read back (2 s at most), plus about 0.6 s. If the item's place then differs (card, or group, section and index), it fades out over 0.2 s, the live list takes over with `.snappy` while it's unseen, and it fades in over 0.2 s at its new place; if its place is the same, the hold just ends. Items are followed by file and anchor text, so a `BUGS.md` report that moves to Fixed is tracked. ⌘Z does the same for every row whose done state flipped. Reduce Motion is the same. A refusal, or leaving the view, drops the hold. Not covered yet: an idea's Let Go from its action row, and undo on other tabs.

**One completion everywhere (the user, 2026-11-12, questions 129–130).** Ticking felt inconsistent and, on Today's p0 card, invisible: the row was gone at the next refresh, so there was no sign it had finished. Only list rows (Today, All tasks, a project) had the hold above, and even there the box filled and the text struck through in the same frame. Now every tick runs one staged sequence: the box fills at once, the strike-through follows about 0.25 s later, and the row holds about 0.6 s (and until the write is read back, as now). After the hold, a row that stays in its view stays struck until roll-off; a row that leaves its view (the p0 card, the focus card, a focus detail, a post's tasks, a move such as a report into Fixed) fades out over 0.2 s, and a move fades in at its new place as above. (129) Those timings, as recommended. (130) Space and right-click Complete run the same sequence as a click on the box; the method of ticking doesn't change what you see. Where it was missing: the p0 card, the focus detail's box (it closed the detail at once), rows in a project's focus detail, and a post's tasks in Posts. Let Go on an idea, still listed above as not covered, follows the same rule. Reduce Motion: the beats stay, as fades and a strike are allowed.

**One completion everywhere, as built (0.165.2, b13df713, T235).** The words strike through and turn Faint about 0.25 s after the box fills, wherever a row ticks; reopening clears both at once, and a row already done when drawn is struck from the start. The p0 card's rows come from the list (a `p0` field on the Tasks list), so a tick there takes the list's hold, which now tells a move (fade out, fade in at the new place) from a row leaving the card (fade out of it); the item's row in its group stays, struck. The focus detail, a project's focus detail and a post's tasks keep ticked rows struck rather than dropping them, so they take a per-item hold instead: drawn done from the tick, about 0.6 s and until the write is read back; the focus detail's own box closes the detail after that hold, not at once. Let Go on an idea, from the row, Space or right-click, takes the same hold. The timing is checked by hand in T235; snapshots draw a still frame.

**A let-go idea stays struck (the user, 2026-11-12, from playtesting 0.165.2).** Letting an idea go follows the same rule as ticking a task: after the hold it stays struck in its view until roll-off, rather than fading out. What looked like a hold that never ended was this rule, set against the p0 card's old habit of hiding rows at once.

**Rows let into Today, as built (0.80.0).** The first built piece of Items arriving: when Squash Done frees budget slots in Today, the rows that come in get a Sage tint at 22% that fades over 1.2 s. The accordion and other file-change arrivals followed in 0.101.0.

**As built, for the review (0.56.0)**

Every built animation, read from the code on 2026-10-18, for the review in the running app with the user (PLAN's Motion box):

- System springs throughout: `.snappy`, 0.2s for opening things, 0.3s for values and scrolling. One exception is the list's bottom fade, which fades in and out over 0.15s with ease-out. It's a fade, not a move, so it's left as is unless the review says otherwise.
- Search slides in under the header; under Reduce Motion it fades instead (`PanelView`).
- The panel slides in from its docked edge; under Reduce Motion it fades in place (`DockPanel`).
- Rows and cards that open (an item's details, a post, a clip, a health flag, the focus card, Since, a section's hidden rows) open with a 0.2s spring, and their contents fade in. Reduce Motion isn't checked here yet.
- The progress line's fill and the health card's plan bar animate to their new values over 0.3s, and the count rolls its digits.
- Posts' year row scrolls to the year with a spring, and jumps under Reduce Motion.

Built since (see below, 0.83.3 and 0.101.0): items arriving from a file change (on trial), an item leaving a view, idea → task, the preview server's pulse, and the rows decided below (95–101), which were settled from their descriptions rather than in the running app:

**Decided from the descriptions (the user, 2026-10-20, questions 95–101).** Each took the recommendation, so the table's proposed rows are now decided:

- Rows that open skip the spring under Reduce Motion (and Show fewer animations) and fade in place, as search does (95).
- Switching tabs stays instant (96).
- Changing scope crossfades the list, about 0.15 s (97).
- A refused write turns the box's border Terracotta and shows the reason, with no shake (98).
- Moving focus crossfades the card to the new item while the old one moves into its group (99).
- A Clipboard transform updates the row in place, with no crossfade (100).
- Onboarding's steps crossfade, and found folders appear as the scan finds them (101).

**Decided rows, as built (0.83.3).** (95) Rows and cards that open (an item's details, a post, a clip, a health flag, the focus card's source, a Suggestion card, a section's source, Since, Today's "N more" and the folds) use `Motion.open` and `Motion.reveal` (`Palette.swift`): a 0.2 s `.snappy` spring, or under Reduce Motion or Show fewer animations no animation at all, so the layout changes in place while what appears fades in over 0.2 s, as the plan's phases already did. (96) Tabs switch with no animation. (97) A scope change crossfades the list over 0.15 s: the tab's content is keyed by tab and scope in a `ZStack`, and only `setScope` animates, so a tab switch stays instant; the new scope starts at its top. (98) A refused write turns the box's border Terracotta (the `refused` environment value, set on the row, the focus card and the `#p0` card) beside the reason, until the next action clears the refusal; no shake. (99) The focus card is keyed by its item, so a new focus crossfades onto it over 0.2 s while the list moves the old one into its group. (100) A Clipboard chip updates its row in place, with no animation, as it already did. (101) Waits for onboarding (Phase 15).

**The rest, as built (0.101.0, T70).** Every row in the table is now built, through `Motion` (`Palette.swift`: `reduced`, `open`, `move`, `fade`, `morph`, `reveal`); movement drops under Reduce Motion or Show fewer animations, fades stay.

- Items arriving from a file change (on trial): on the Tasks list, rows new after a refresh open from no height, as search does, pushing the rows under them down; under Reduce Motion they appear in place with the Sage tint, fading. A row edited in place or shifted by a line added above isn't new. Today's budget letting rows in (0.80.0) opens the same way and gets the tint only under Reduce Motion, where before it always did: a change to show at the review.
- An item leaving a view: rows a file change takes out fade over 0.2 s with the list held, then the rows around close the gap with a snappy move (under Reduce Motion the gap closes at once). A ticked row keeps its own hold (0.65.3). The first scan, and any change of more than 12 rows at once (a checkout, a folder added), just update. Tasks' main list only, not Posts, Clipboard or the board.
- Idea → task: one marker shape for both, so Make a Task morphs the 12 pt Sage ring into the 14 pt box over 0.3 s; at once under Reduce Motion.
- The preview's pulse was built in 0.91.0 (`LiveDot`: fast while starting, slow while running, a still halo under Reduce Motion), and now reads `Motion.reduced`.
- Onboarding (101): the welcome's steps crossfade over 0.2 s, kept under Reduce Motion as a fade; while "Reading your folders…" shows, each chosen folder appears in a card with its project count as its scan finishes, with no counter ticking.

Left: the review in the running app with the user (T70, playtest case `~/projects/test/motion/`).
