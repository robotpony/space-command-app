# Site messaging review

A review of space-command.ca's home page against ten other Mac task and text apps, with ranked suggestions to score. Part of the [design log](README.md); the site's decisions are in [site.md](site.md). Written 2026-12-11, against the live templates in `site/layouts/_partials/home/`.

## Summary

The page is honest, calm and well made, but it explains the app to people who already understand it. A first-time visitor gets a name, one line, a cycling panel with no captions, three short cards, and then a download box. The page never names the problem the app solves, never shows the link between a file and the panel, and buries its strongest difference from Things and Todoist (your files stay yours, in formats you already use) in the fourth FAQ answer.

The five suggestions worth doing first:

1. Name the problem in the hero: your tasks are already written down, scattered across repos and notes.
2. Show one file becoming the panel, side by side.
3. Promote "your files stay yours" to its own section.
4. Caption the cycling shots, or cut the ones the page never explains.
5. Put "Free, no account, macOS 26" in the hero.

None of these needs a redesign. They fit the README layout the user chose on 2026-12-08.

## Decision (Bruce, 2026-12-11)

Bruce took the commander's groupings rather than scoring each row. Work stays local (mock at :1315, site preview at :1320) with nothing deployed until he says.

- **Do now, as copy:** 1 (the problem in the hero), 5 (Free · No account · macOS 26 or later under the hero link), 7 (ticked in the file), 12 (calm card), 13 (three new questions; iCloud and Dropbox answered), 14 (Claude Code hint "Tells sessions what you ticked").
- **Do now, as structure:** 3 (a "your files stay yours" section; the two overlapping questions shrink to a line each), 4 (caption the six shots, option 1, not trim), 6 (the FAQ line "Already happy with Things or Reminders? Keep them." only, no line near the top).
- **Mock first:** 2 (a demo-world file beside the panel section it becomes, after the Annotated file concept).
- **Waiting for Bruce:** 10 (the maker's note, in his words) and 11 (working beside coding agents; where it sits on the page).
- **Skipped for now:** 8 (panel beside an editor), 9 (covered by the captions), 15 (version in the hero).

How it's built: the designer makes all of it as a variant of `mocks/site-v2-readme.html`, `mocks/site-v2-readme-messaging.html`, so the live page and the proposal sit side by side. Once Bruce approves, the variant replaces `site-v2-readme.html` and the web agent syncs it into `site/` with `tools/site-v2-sync.py` and checks it at :1320.

**After the first mock (Bruce, 2026-12-11).** "One file, one panel" was a second picture saying what the hero should, so it merges into the hero: each of the six shots is paired with the few lines of file it comes from (Today with a `TODO.md` holding a focus line, All projects with three folders' `PLAN.md`, the project and Tasks views with sourdough-book's `PLAN.md`, Posts with a draft's front matter, Clipboard with a hard-wrapped paragraph), file left and panel right, fading together with one caption per pair; the file pane hides on a phone, and the hero's picture widens to the download area's 792 px. No new shot is needed; any drawing goes to the designer. Also: "`[x]` and all" stays out (a boxless line gets `#todone`); update checks aren't mentioned on the home page at all, since the privacy page covers them and it reads as bragging (taken out of the live mock too); Dropbox isn't named; "Your files stay yours" keeps its sentence heading.

**Arrows (Bruce, 2026-12-11).** The hero's pairs hold 8 s each (a 48 s loop), and option A goes in: blueprint leader lines from each file line to the panel row it becomes, drawn in as the pair arrives, at 832 px and wider only (`mocks/site-v2-readme-arrows.html`; option B's numbered markers, behind `?callouts`, were not chosen). The arrow ends are measured by hand from the shots, so a retake means re-measuring (the designer, about 20 minutes). The commander checked every snippet against `marketing/demo-world/` and the shots: the text matches, except the Posts snippet's written-out date, which the world makes relative.

**Band, captions and scroll (Bruce, 2026-12-11).** Each pair's caption moves above its file pane and speaks to that file (what kind of file it is and what the panel makes of it, naming Hugo for the post); on a phone it sits above the shot. The Today pair shows the chapter note alone (starter-timer's `PLAN.md` and its crossing `#p0` arrow made `#p1` look as if it became the P0 card), captioned "…its `#focus` line leads Today, with `#p1` first in its project." A full-width band, option c (Deep), sits behind the whole top, headline and picture, with a hard bottom edge. "Download for Mac ↓" scrolls smoothly in CSS only (no JavaScript), stops 56 px below the window's top (24 px on a phone), and the download area settles with a small bounce. The arrows variant then became `mocks/site-v2-readme.html`, for the web agent to sync into `site/`; nothing deploys until Bruce says.

**Phones (Bruce, 2026-12-11).** Below 700 px each pair stacks as caption, file, then shot, with no arrows (11 px mono, long lines wrap), so the captions still have their file. Each pair aligns to the top, so the first caption sits a normal 32 px under the meta line; the shot shifts a little between pairs, which reads as a new view (71847d81, chosen through the web agent). Top alignment then left too much space below the shot, since the phone files run from 88 to 373 px, so every file pane is a fixed 240 px on a phone: a short file keeps blank space inside its pane, like an editor window, and a long one fades out at the bottom, so all six pairs are one height (18479ab8). On desktop, every arrowhead stops about 2 px clear of the panel's window and card borders, in the panel's left margin, so no head touches a line (88f0187a).

## How to score

Each suggestion has my impact and effort estimate and a blank Score column. Fill in Score (1–5, or `cut`), then sort. Mocks come next, for whatever scores 4 or 5.

- **Impact:** 3 = changes whether a visitor understands or trusts the app; 2 = clearer or more convincing; 1 = polish.
- **Effort:** S = copy only; M = copy plus a new block or shot; L = new visual or new content.

## Ranked suggestions

| # | Suggestion | Impact | Effort | Score |
|---|---|---|---|---|
| 1 | Name the problem in the hero | 3 | S | |
| 2 | Show a file becoming the panel | 3 | M | |
| 3 | A "your files stay yours" section | 3 | S | |
| 4 | Caption the cycling shots, or trim them | 3 | S | |
| 5 | Free, no account and macOS 26 in the hero | 2 | S | |
| 6 | Say who it's for, and who it isn't for | 2 | S | |
| 7 | "Tick it here, it's ticked in the file" | 2 | S | |
| 8 | Show the panel in place, beside an editor | 2 | M | |
| 9 | Give Posts and Clipboard a line each | 2 | S | |
| 10 | A short maker's note | 2 | S | |
| 11 | Working beside coding agents | 2 | M | |
| 12 | Calm as a feature: one thing, not 214 | 2 | S | |
| 13 | Four new questions | 1 | S | |
| 14 | Plugin hints that make sense cold | 1 | S | |
| 15 | Proof of life: version and date in the hero | 1 | S | |

### 1. Name the problem in the hero

Today: "A Mac sidebar that reads the Markdown you already keep, and shows you the one thing to do next." It describes the mechanism and the outcome, but not the pain. Every competitor that converts well names the pain first. OmniFocus asks "More to do than you can keep in your head?" NotePlan says "Notes in one app, tasks in a second, meetings in a third."

Our pain is specific and recognizable: tasks are already written down, in `PLAN.md`, `TODO.md`, `BUGS.md` and notes, across twenty folders, and nothing shows them together. A to-do app asks you to copy them into it.

Draft:

> Your tasks are already written down, in `TODO.md` files and notes across every project. Space Command gathers them into one Mac sidebar and shows you what to do next.

Trade-off: a longer hero. It stays inside the 8–12 words a line in the copy style if set as two lines.

### 2. Show a file becoming the panel

The core "aha" is that the panel is your files. No current section shows it; the old How it works was cut on 2026-12-09, and the Annotated file and Mise en place concepts (kept in `docs/design/mocks/`) both did this well. Obsidian Tasks' clearest line, "it will update the source file", lands because the reader can picture both ends.

Proposal: one block under the hero. On the left, a real demo-world `PLAN.md` as mono text, headed by its path. On the right, the panel section it becomes. One caption. This is the strongest single addition for someone who has never seen the app.

Trade-off: a new visual to keep in step with the demo world. `tools/screenshots.sh` already draws the panel half.

### 3. A "your files stay yours" section

This is the difference from Things, OmniFocus and Todoist, and the page says it only in the FAQ ("Will it change my files?", "Does anything leave my Mac?"). NotePlan gives it a full section ("Your notes are yours. Forever.") and TaskPaper a card ("No locks"). We have a stronger claim than either: there is no Space Command format at all.

Points, each true today:

- No import and no database of your tasks. The index is a cache of your files.
- Your files work the same in any editor, and keep working if you stop using the app.
- Scanning never writes. A tick writes only that line, checks the file first, and ⌘Z puts it back.
- No account, no cloud, no tracking.

Trade-off: it overlaps two FAQ answers, which would shrink to a line each.

### 4. Caption the cycling shots, or trim them

The hero cycles six shots, 4 s each, with no label. A visitor sees Posts and Clipboard views the page never mentions, and can't tell which view they're looking at. Things and Bear label every shot.

Options, in order of preference:

1. A one-line caption under the shot that changes with it ("Today: your focus, then what's next").
2. Cut to the three Tasks views (Today, All projects, a project), matching the three cards.

Trade-off: captions need a little more CSS in the crossfade. Option 2 hides real features unless suggestion 9 covers them.

### 5. Free, no account and macOS 26 in the hero

"Free, with no limits" first appears in the download card, past the fold. Price and requirements are the two things every visitor checks first; Raycast puts "macOS Tahoe and Apple Silicon" by its button, Tot puts "Free" in its first lines. The hero kept one plain link on 2026-12-09, so this is one meta line under it:

> Download for Mac ↓
> Free · No account · macOS 26 or later

Trade-off: the user removed the hero's meta line on 2026-12-09. This brings back a shorter one, without the version.

### 6. Say who it's for, and who it isn't for

The copy style says the page should state plainly who it's for "so the wrong visitor leaves early rather than disappointed". The page doesn't do that yet. OmniFocus's "The to-do app built for pros" is blunt and works.

Draft, near the top: "For people whose projects live in folders: code in Git, notes in Obsidian, posts in Hugo." And in the FAQ: "Already happy with Things or Reminders? Keep them. Space Command is for tasks that live in files."

### 7. "Tick it here, it's ticked in the file"

"Finds your tasks" ends "Tick them off in the panel." That undersells the round trip. Draft: "Tick one in the panel and it's ticked in the file, `[x]` and all." Short, concrete, and true for every source.

### 8. Show the panel in place, beside an editor

Every shot is the panel alone. The app is a sidebar; its value is sitting beside VS Code or Obsidian while you work. One wide shot of a desktop with the panel docked beside an editor would explain "sidebar" and "menu bar" without words.

Trade-off: a composed screenshot needs the user's screen or a staged desktop, so it's the most expensive shot here. It could replace the hero shot on wide screens only.

### 9. Give Posts and Clipboard a line each

The page shows both views and never names them. Two short cards after the three, or one line each:

- **Posts, ready to publish.** Drafts from Hugo, Jekyll, Hexo, Eleventy and Astro sites, with a preview.
- **Copies, cleaned up.** Reflow hard-wrapped text, fix Markdown, turn a copy into a task.

Trade-off: five cards breaks the three in a row. A second, quieter row ("Also in the panel") keeps the first row the core.

### 10. A short maker's note

Small Mac apps earn trust from a person: TaskPaper's "since 2006", Things' "around for over ten years", Tot's maker voice. The site has a copyright line and nothing else. The copy style allows "I" where a person speaks.

Draft (placeholder for the user): "[MAKER'S NOTE: two or three sentences on why you built it, in your words.] Bruce Alderson, Victoria" with a link to the blog.

Fact to keep straight: the source is public on GitHub, but the licence is "All rights reserved", so the page must say "source on GitHub", never "open source".

### 11. Working beside coding agents

NotePlan now leads a section with "Your AI's memory, in notes you own." Our angle is sharper and already built: coding agents write `PLAN.md` and `TODO.md`, and Space Command shows them beside your own, tells a Claude Code session what you ticked, and carries its questions to the Clipboard tab and your answers back.

Draft section heading: "Plans your agents can read." One paragraph, linking the Claude Code help.

Trade-off: it narrows the audience for some visitors and must describe only what's built (the MCP server is not). Placed low on the page it costs little.

### 12. Calm as a feature

"Puts one thing first" is the card. The help's Focus and calm page has more to say: snoozing, Quiet, a finished task that lingers long enough to undo. NotePlan's "Start with 3 tasks, not 214." shows how sharp this can be. Draft for the card: "Tag a line `#focus` and it leads every view. The rest waits, sorted, until you want it."

### 13. Four new questions

Gaps visitors will have:

- **Do I have to tag everything?** No. `PLAN.md`, `TODO.md` and `BUGS.md` work with no tags at all.
- **Does it work with my Obsidian vault, iCloud or Dropbox folders?** Yes. iCloud Drive folders work as roots; Dropbox is untested but assumed to work (Bruce, 2026-12-11), so the copy can say both.
- **What happens if I stop using it?** Nothing. Your files never held anything of the app's.
- **How is it different from Things or Todoist?** (Folds into suggestion 6.)

### 14. Plugin hints that make sense cold

"Sessions see your ticks" means nothing to someone who hasn't used the plugin. "Tags as you type" is fine. Draft: Claude Code, "Tells sessions what you ticked". Small, but it's the last thing read before downloading.

### 15. Proof of life in the hero

The page has no social proof yet, and shouldn't invent any. What it can show truthfully is momentum: the version and its date ("0.173.49 beta, 11 December"), linking to the changelog. Weekly releases are evidence the app is alive. This is the only proof available until there are quotes worth using.

## What the competitors do

| App | Headline | Leads with | Proof | Lesson for us |
|---|---|---|---|---|
| Things | "Things" + award-winning planner | Design, awards | Video, Apple awards, press | A name-only H1 works only with heavy proof below |
| OmniFocus | "Accomplish more every day" | Overload, control | One David Allen quote | Name the pain as a question |
| Todoist | "The task system you'll actually stick with" | Teams, reliability | User counts, reviews | Not our audience; skip |
| TaskPaper | "Plain text to-do lists" | Plain text, "No locks" | "Since 2006" | Plain text as identity, said in four words |
| NotePlan | "One daily note for everything you're running." | Fewer apps, files you own | Ratings, press, quotes | Closest rival; "Your notes are yours. Forever." |
| Obsidian Tasks | "Task management for the Obsidian knowledge base" | Queries | Screenshots | "It will update the source file" |
| Tot | "Your tiny text companion" | Simplicity | Press quotes | Says what it does in the first line |
| Drafts | "A Different Kind of Notes App" | Capture first | Awards | A vague headline needs the body to rescue it |
| Bear | "Markdown notes you'll love…" | Markdown, beauty | Apple award, reviews | Name the format in the headline |
| Raycast | "Your shortcut to everything." | Speed | Crash-free rate, testimonials | Requirements by the button |

Three patterns across them:

- The good ones say what the app does, for whom, in the first line. Ours does the first, not the second.
- File-based apps (TaskPaper, NotePlan) treat "your files" as the headline benefit. We treat it as a footnote.
- Proof is mostly awards, press and numbers, none of which we have yet. A maker's voice and visible release cadence are the honest substitutes.

## What we don't know

- Who actually visits. The site has no analytics by design, so these rankings are judgment, not data.
- Whether visitors arrive knowing what `PLAN.md` is. If most come from Hacker News or the blog, the developer framing is right; from a general Mac audience, the hero needs plainer words.

## Next

Superseded by the decision above. The designer mocks the chosen suggestions as a variant of `docs/design/mocks/site-v2-readme.html`, so the current page and the proposal sit side by side.
