# Site

The teaser site at space-command.ca and its privacy page. Part of the [design log](README.md).

- **Teaser site** at space-command.ca: one page in the app's palette, following the system theme. The value prop, a panel, six features, and the promise. No cookies, tracking, or mailing list; launch news goes to the blog. A thin stripe across the top, after the warpedvisions.org header: Moss, Amber, Clay and Terracotta blocks mirrored at each end of a long Sage bar, always in the palette's bright tones (lifted slightly toward the page in light mode). Colour is decoration only here and across the top of the About window (16 px thick there, 2026-10-16); Leaf stays out of it. Other colour on the site follows the roles: each feature's icon in its role colour (Sage for connecting and ideas, Moss for plans, Leaf for focus, Oak for posts, Amber for the clipboard), the features on a faint Sage band, the promise dots in Oak, Moss and Sage, and a thinner stripe above the footer.
- **The site's panel follows the three tabs (2026-10-17).** Its header matches the app's: Tasks, Posts and Clipboard at 24×28 with no divider, and the ⋮ 4 pt closer, overhanging the content edge. It cycles Today (tasks and an idea's Sage ring together), All projects (the board's rows with their phase or "Active…", "Quiet since…"), a project's scope (its raised health and plan card above its items), then Posts and Clipboard. Sections end with a → instead of a file path, and the progress line is gone, as in the app. The Ideas feature card now reads "Ideas beside the work", and the plans card mentions a project's plan progress.
- **Real screenshots replace the HTML panel (2026-10-17, live as deploy-2026-10-17-3).** The panel becomes real PNGs of the app cycling the same five modes: Tasks › Today, Tasks › All projects, Tasks › sourdough-book, Posts › All sites, and Clipboard. The crossfade, the pause on hover or focus, Reduce Motion and per-view alt text stay; each `.view` becomes a `<picture>` with a `prefers-color-scheme` source, so the shots follow the page's theme, light or dark, as the page does (decided). The shots cycle on their own, and the tabs in them stay clickable too, over an invisible hit area per tab, so a visitor can jump to a mode (decided). `--snapshot` draws the panel's rounded corners and hairline on a transparent ground, so the site's CSS adds only the shadow.
  - **A demo world of real files, not a fake data path.** `tools/demo-world.sh` builds it into `.build/demo-world/` from templates in `marketing/demo-world/`, with the mock's cast: sourdough-book (chapters, a `#focus` line, `#idea` lines, `PLAN.md` at Drafting · 6 of 9), starter-timer (a git repo, `PLAN.md` Release at 5 of 7, `BUGS.md` with a `#p0`), kitchen-notes, crumb-notes.blog (a Hugo site with posts, recipes and notes sections, one draft) and dotfiles (a quiet repo). It's invented content that tells the app's story, never the user's real folders, and it replaces the old `--sample` data for this job. It's generated rather than checked in, because nested git repos can't live in ours and "Active today" or "3 days ago" are relative to now: the script sets commit dates and mtimes from the run time, and "Quiet since Aug 3rd" stays fixed.
  - **The demo world, as built (2026-10-17).** Templates live in `marketing/demo-world/world/`, each ending in `.tmpl`, and the script strips the suffix. Without it, a scan of `~/projects` would find this repo's demo `#focus` and `#p1` in the user's own Today, and the demo's `PLAN.md` or `hugo.toml` would prompt "Treat as project?". `marketing/demo-world/manifest` sets every file's mtime and each repo's commit days relative to the run. That decides what's in Today (only `ideas.md` is under 2 days old, plus the `#focus`, `#p1` and `#p0` items) and the board's order (the 4-week activity). dotfiles' last commit is 75 days back, so "Quiet since" shows a different date each day; that's accepted. starter-timer's Amber dot is README drift (reviewed 60 days back). Every repo has a LICENSE and `CHANGELOG.md`, so no missing-setup flag shows. Checked with `sc-snapshot`: 5 projects, no suggestions, Drafting 4 of 9 (6 of 9 since the 520 trim), Release 5 of 7. Two gaps against the mock are accepted. Today lists both ideas, not one, since `ideas.md` changed today. The struck-through done item doesn't show, because an item already done at the first scan never appears, so the shot goes without it.
  - **Shooting.** `tools/screenshots.sh` runs the Debug app once per mode and theme with `--store <tmp> --reset-all --grant <demo world> --tab … --scope …` (plus `--show-posts` and `--dark`), writing `docs/design/mocks/shots/<mode>-<light|dark>.png` at 2x. It never touches real folders or settings. `tools/deploy.sh` stages `shots/` with the page.
  - **Built modes first.** A mode is shot only once its view is built as the mock shows it; the rest keep their HTML views until they land. As of 0.33.0 that's every mode but Clipboard, which waits for Phase 13 and then a clipboard fixture flag. The board's phase line reads as the app writes it ("4. Translation · 0 of 3"), not the mock's "4 of 9". Every shot shares one height, set by a Debug `--panel-size` flag, and the demo world carries a `#focus` so no daily prompt appears.
  - **As built (2026-10-17, 6b7bed1; not deployed yet).** Today, All projects, sourdough-book and Posts are PNGs from the demo world, each a `<picture>` with a dark source, crossfading as before with the pause on hover or focus and Reduce Motion. Invisible 24×28 buttons sit over the tabs each shot draws, placed in container units so they scale with the panel on a phone. Clicking the open tab steps through its views (Tasks: Today, All projects, sourdough-book), like the app's second click. The shots use `--panel-size 380x660`, so Today and Posts carry less empty panel; Clipboard keeps its HTML view at the same size until its shot is taken. `deploy.sh` stages `shots/*.png` as `shots/`: eight PNGs, about 1 MB, or about 530 KB for one theme, not squeezed yet. The first shots led to demo-world fixes: every repo gained a `CLAUDE.md` (the "No CLAUDE" flag showed), kitchen-notes and crumb-notes.blog gained a README, and sourdough-book's plan dropped its Editing phase to fit. Today's shot has no idea ring, unlike the mock, since Today showed no ideas (asked of the coder).
  - **All five shots (2026-10-17; not deployed yet).** Clipboard is a shot too, from `marketing/demo-world/clipboard.json` through `--clipboard-fixture`: the mock's four copies, the newest open showing Unwrap. The HTML Clipboard panel, its CSS and the unused `--app` font token are gone. Every shot passes `--light` or `--dark`, so none depends on the system's mode. Today shows an idea with its ring, "A troubleshooting chart for flat loaves", tagged `#p1` because ideas already there at the first scan never count as new. Ten PNGs, about 1.3 MB; a visit loads one theme's five.
  - **Before deploying (2026-10-17).** Held by the user. Retake every shot once the panel's new type scale lands and the user has tested it (`docs/design/README.md` › One type scale), since the sizes change. The panel also reads 3–4 cm too tall for its area on the page, about 110–150 px at 380 px wide, so the shots get a shorter `--panel-size` (around 380x520). The bottom fade covers anything cut off, and the larger type means each view should be checked to see that its story still fits.
  - **Prepared for the retake (2026-10-17).** `tools/screenshots.sh` now uses `--panel-size 380x520`; the committed shots and the page stay at 660 until the retake, when the page's aspect ratio and image heights switch with the new PNGs. To fit 520, sourdough-book lost "Photograph a new starter" and Chapters 6 and 7 are done, so it reads Drafting · 6 of 9 with three open chapters: focus, health and plan, the `#p1` task, the chapters, and the idea at the fade's edge. With the larger type the idea may slip under the fade, which is accepted since Today shows one. Today, All projects and Posts fit with room to spare; Clipboard's last row will slip under the fade once its spacing opens up.
  - **Retaken (2026-10-17; not deployed yet).** All five shots are retaken from 0.36.3, with the type scale and Clipboard's roomier spacing, at 380×520. The page's panel is `aspect-ratio: 380/520` with matching image heights, and sits in proportion beside the hero text. Every view tells its story above the bottom fade; sourdough-book's idea and Clipboard's fourth copy sit under it, reading as more below.
  - **Live (2026-10-17, deploy-2026-10-17-3).** Checked live: the page serves the shots and Today renders. The shots are images, so their relative dates are fixed when they're taken. Retake them with `tools/screenshots.sh` whenever the app's look changes, and before a deploy that carries new shots. Also retake when the year turns: Posts shows an absolute date ("Sep 14th, 2026") that would date the shot.
  - **A working header (2026-10-17, the user's choice; live as deploy-2026-10-17-4).** The ⋮ opens a macOS-style menu lined up with its right edge: Hide Panel ⌘W, About Space Command, Settings… ⌘, (greyed), Quit ⌘Q (greyed). Hide Panel fades the panel, leaving the ␣⌘ in its place, and a click brings it back; About scrolls to "What it does". The scope name and ▾ open the open tab's scope menu, listing only views with shots, with a checkmark on the current one (Tasks: Today, All projects, sourdough-book; Posts: All sites; Clipboard: All copies); picking one shows it and stops the cycle. The ␣⌘ badge is About, scrolling to the features, as in the app. No hover states, as in the app. Menus close on Escape or a click outside, ↑ and ↓ move through them, and the cycle pauses while one is open. Posts and Clipboard are retaken (draft rings and "Published"; "All copies ▾" with Save as Reference on the open copy), and the alt text is updated.
  - The demo world supersedes `--sample`, which can retire once it lands. Retired in 0.36.1.

## Copy style (2026-10-18, a start; adjust as we learn)

For the teaser site, the About window, social images and any other marketing copy. Blog posts follow the user's blog-writing rules instead; these borrow from them.

- **Set expectations, don't widen the net.** Space Command is a tool for people who work in Markdown and plain text, with tools like Obsidian, Hugo, VS Code and Git. It isn't another to-do app, and the copy says who it's for plainly, so the wrong visitor leaves early rather than disappointed.
- **Third person, as "the app" or "Space Command".** Not "it" as the subject of a sentence, and not the maker's "I" (the blog carries that voice), except where a person answers: Contact and support copy speak as "I". The reader is "you".
- **Feature headings are noun phrases, in sentence case** ("Projects, found", "One thing first", "Copies, cleaned up"). The H1 and the promise are full sentences.
- **Vary list lengths.** Two to four items; don't stack lists of three. A real list of files or tools stays as long as it is.
- **Specific over general.** Name the files and tags (`PLAN.md`, `#focus`, `~/projects`) rather than describing them. No superlatives ("powerful", "seamless"), no jargon, and no "not X, but Y" setups.
- **Say each promise once,** except a deliberate echo: "Nothing leaves your Mac" sits in both the lede and the promise for now (under review).
- **Claims match the app at launch.** The site is a teaser until then, so planned features may appear, on the privacy page too (the blog card's preview, "starting a post"); at launch, the copy describes only what's built.
- **The privacy page lists the integrations' files (2026-11-04, content session, 045d126c; wording approved for deploy, the user, 2026-11-05).** "What the app stores" adds `writes.jsonl` (which files and lines the app changed, for a week, no file contents), `focus.json` (the focus's title, project, file and line) and `answers/` (written only by Send to Session, kept until the session reads them, or for a week). It also says a session given answers works under Claude Code's own terms.
- **Line measure:** 8–12 words a line for headings, cards and the hero, 12–14 for longer prose (see [Principles](README.md)).
- **Canadian spelling** (colour, -ize), curly quotes and apostrophes, and few dashes.
- **Oxford comma** in every list of three or more ("analytics, ads, or crash reporting"). No comma before a closing "too" ("Any copy can become a task too."), unless the pause is wanted for emphasis. When unsure about a punctuation or usage call, ask.
- **About follows the site.** A teaser copy change gets a matching About window change.

## Hugo conversion (the user, 2026-11-03)

Converting space-command.ca to Hugo (`PLAN.md` › Phase 23).

- **Decided (the user):** a new shared theme, rather than local layouts or w42's theme. The first pass is the same site on a new build: pages and URLs match today's, shown by diffing the old and new builds. Redesign and the launch site come later, on Hugo.
- **Theme, decided (the user, 2026-11-03):** it's called hugo-warped-product. It's built in this repo at `site/themes/hugo-warped-product/` as a plain folder until the old and new builds match, then split into its own repo with its history. There's no GitHub repo yet. Plan for Scorekeep as the other site using it.
- **Theme's boundary, decided (the user, 2026-11-03):** the theme covers shapes, font sizing and spacing, and a muted palette. Each site picks its own fonts and provides its swatches as a full colour palette.
- **Scorekeep's requirements, from its content session (2026-11-03):** what it would need from the theme; the decisions below say what's taken up and when.
  - Any layout can be overridden outright, with low-specificity CSS and no imposed rounded cards or landing template. Its home page (a pile of paper score sheets, plus a games ledger) needs its own layout, beyond tokens.
  - An optional changelog layout that adds no nav item on its own; Scorekeep plans no pricing or changelog.
  - Head blocks a site can fill: font preloads, two theme-color values, og:image alt text.
  - Header nav and footer links from site config, and "Built in Canada 🇨🇦" beside the copyright in the theme on every site (confirmed by the user, 2026-11-03).
  - A docs layout: a sidebar from a contents file (`## ` groups, `- [Name](page.md): blurb` lines), an "On this page" rail (sticky on desktop, collapsed on phones), and a slot above the content.
  - Layouts can't assume file-backed pages or front matter beyond title and params, since game pages come from a content adapter.
  - Render hooks can be overridden, as Scorekeep's fence hooks stay in its site, with a stated way to compose the theme with hugo-warped so their pins can't diverge unnoticed.
  - It works under `relativeURLs = true`, with light and dark through `prefers-color-scheme` alone and no toggle.
  - Shapes are tokens a site can set (Scorekeep wants hairline rules and flat paper, not rounded cards or shadows), and type sizes are named tokens a site can remap. Scorekeep's design has the final say on its look.
- **Decided (the user, 2026-11-03):**
  - The 4 differing files count as a match, so the builds match. The theme moves to its own repo after the first Hugo deploy, not before.
  - A site may replace any theme layout outright, but ideally its layout builds on the theme's base.
  - Scorekeep goes on the theme, and that's work in progress.
  - "Built in Canada 🇨🇦" goes beside the copyright on every site, in the theme.
  - The rail, the slot, the nav config and the head blocks wait until Scorekeep adopts the theme, which will be shortly, with first-pass layouts leaving room for them. Shapes and type sizes become tokens early, before more of `frame.css` depends on fixed values.
- **Built (content session, ba6939e7, 2026-11-03), first deployed as deploy-2026-11-05:** the site lives in `site/`, since the repo root is the Swift package, and mounts `docs/help/`, `CHANGELOG.md` and `docs/design/mocks/`, so those sources keep their paths. `tools/check-hugo.sh` and `site/.hugo-version` run before every build. The clean-worktree deploy, the lock, the tags and the host-file exclusions stay, and `/preview`, `/deploy` and `/publish` keep their names. `/preview` is now `hugo server` on 1314 (1320 since 2026-11-04, to clear w42) with live reload; `tools/deploy.sh build` still stages the exact site.
  - The theme is at `site/themes/hugo-warped-product/`, with a muted default palette. Space Command replaces that with `site/assets/css/tokens.css`. The theme's `frame.css` still sets corner radii and most type sizes directly, not as tokens.
  - The teaser, privacy, 404 and download are still whole HTML files (pricing and find-my-key came down 2026-12-08) mounted as they are, so they don't use the theme yet.
  - Tokens and footer (5d09b46f, deployed 2026-11-05): shapes and type sizes are named tokens in the theme's `assets/css/scale.css`, not its `tokens.css`, because a site replaces `tokens.css` whole. `scale.css` loads first, so a site's `tokens.css` can remap any of them. The content session reports `frame.css` matches the old CSS once they're resolved, apart from an explicit 1rem body size.
  - "Built in Canada 🇨🇦" is in the theme, beside the site's `params.copyright`, and on the whole-file pages too. `baseof.html` has empty `head` and `footer` blocks beside `main`, so a site's own layouts can build on it. The rail, the slot and the nav config aren't built.
  - The first deploy ran as deploy-2026-11-05, so the repo split can go ahead (`PLAN.md` › Phase 23). Deferred (the user, 2026-11-18): the theme stays in `site/themes/` until a second brochure site wants to share its features. Before it, `tools/config.toml` was missing from this checkout, so it was copied from `tools/config.toml.example`, which already holds the host and path (2026-11-03). The content session's dry run reached the host at that path. It reports the only deletion listed is `version.txt`, which a real deploy writes before it syncs, and that the host's own files and the release files aren't touched.
- **Decided (the user, 2026-11-03):** at the repo split, the stripe's colour values and the `.soon`, `.tag` and `.mark` styles move from the theme to Space Command's site, since they fall outside the boundary. They're defined in CSS that future mocks can share as well.
  - **Planned by the content session, not built:** `docs/design/mocks/site-parts.css`, separate from `sketch.css`, so the 56 mocks that load `sketch.css` don't change. A mock links it relatively, which loads at both the mocks preview and `/mocks/`. `site/hugo.toml` mounts the same file into `assets/css/` and the layouts inline it, so site pages link nothing under the noindexed `/mocks/`.
  - `.tag` and `.mark` become `.web-tag` and `.web-mark`, so a mock can load both stylesheets. `.soon` and the stripe's colours keep their names unless they turn out to clash with `sketch.css`.
  - Old against new: 192 of 196 files match after normalizing whitespace, entity spellings and `?v=` stamps, with the same URLs in the sitemap. The content session reports the other 4 (changelog, clipboard, posts, tasks) as fixes: nested lists now render as lists, and two post shots now draw as figures.

## Name check

keeping "Space Command" (decided 2026-10-17). A cursory search found no live project or mark it would disrupt: the namesakes are US Space Command, a Python satellite tool (`space-command` on PyPI) and old games; a "SpaceCommand" desktop manager has no repo or download behind it; the one USPTO "SPACE COMMAND" record (Zenith, Reg. No. 1337635, likely the TV remote) was cancelled in 2006. The direct search of USPTO (tmsearch.uspto.gov) and CIPO for live "space command" marks in classes 9 and 42, left for before 1.0 or an App Store listing, is done, and the name is clear (the user, recorded 2026-11-19).

## A campier site, on one page (the user, 2026-12-08)

**Decision (the user):** the site leans into a campier, more playful look, after [HappyHQ](https://happyhq.com/) and [Powerplant](https://usepowerplant.com/), and the main site shrinks to one page (two at most) plus help. Plan and mocks come first; nothing ships until the user picks a direction. The website designer makes the mocks, the website dev owns the build and deploy, and the commander records decisions here.

### What the references do (read 2026-12-08, from their HTML and CSS)

| | HappyHQ | Powerplant |
|---|---|---|
| Palette | Pink `#eeb5f0`, plum `#562c5a`, deep teal `#032b3b`, coral `#f95f7c`, on white | Warm paper `#f2eee7` / `#ede5d7`, orange `#ffa600` / `#d87423`, macOS stoplights |
| Type | Coiny (rounded display, used sparingly) over Nunito | Stack Sans Headline and Notch |
| Shapes | 10 px and pill radii; elements tilted 6° and −4° | One `--radius` everywhere, pills, 1 px lines; chunky buttons with a `0 4px 0` shadow that press down |
| Devices | A paper-and-sticky-note collage that falls into place (`paper-fall`, `paper-drift`), pop-up notifications, a mascot, sentence headings with periods | The product rebuilt as HTML vignettes (a chat thread, a PR card, a receipt), numbered steps ending in "Profit", tilted cards, dry jokes in the copy |
| Pages | One long home page; about, blog, docs, legal | One long home page; pricing, docs, blog, legal |

What's worth taking: the product told as playful HTML objects rather than only screenshots; a few tilted, sticker-like elements; chunky buttons; oversized friendly headings; copy that's allowed a joke. What to leave: mascots and stock illustration (we'd have to commission them), web fonts from Google (the privacy page promises no third-party requests), and motion that ignores Reduce Motion.

### What we already have to play with

- **The palette** (`site/assets/css/tokens.css`, from the app): warm paper `#f6f1ea` and `#fffdf9`, Sage `#1398b9`, Terracotta `#ff645a`, Clay `#d0633d`, Amber `#f5ae2e`, and the greens Leaf, Moss and Oak, with a dark set. It's already as bright as either reference, and closest to Powerplant's warm paper.
- **Shapes from the app:** the ␣⌘ badge, the panel's rounded window, tag chips, the idea ring, priority dots, checkboxes that tick and strike, phase progress bars, the stripe of colour blocks.
- **The subject itself:** plain-text files. `TODO.md`, `PLAN.md` and a note with tags are the paper-and-sticky-note collage HappyHQ draws, and they're real. Tags (`#todo`, `#focus`, `#idea`, `#p0`) make natural stickers.
- **Real shots** from the demo world (`tools/screenshots.sh`), light and dark, and the `<picture>` crossfade the teaser already has.

### Site map: one page plus help

| Today | Proposed |
|---|---|
| `/` teaser | `/`: the whole site. Hero with the download button, what it does, how it works, the integrations, the promise, a short FAQ, and the footer. |
| `/download/` | A section of `/` (`/#download`): the button, system requirements and the checksum. `/download/` redirects there (301), as `/beta/` and `/pricing/` already do. |
| `/privacy.html` | Stays its own page. A privacy policy needs a stable URL, and the app and the help link it. This is the "or two". |
| `/help/`, `/changelog/` | Unchanged, restyled to match. |

The `#download` section starts from the designer's `mocks/site-download.html` (2da1960d), made as a page before the one-page plan: one button with the version, size and macOS 26 under it, four first steps ending at the setup help, the three integrations as rows to their help pages, and GitHub as links. Open: whether the integrations' rows stay on the page or move into the help.

### Three directions for the mocks

Each is a full-length mock of `/` in light and dark, using only the palette above and self-hosted fonts.

1. **Paper desk** (after HappyHQ). The hero is a desk of real-looking Markdown files, `TODO.md`, `PLAN.md`, a recipe note, tilted and overlapping, with tag stickers on them. On scroll (or at once with Reduce Motion) they slide into the panel and become rows. A rounded display face for the headings.
2. **Stickers and buttons** (after Powerplant). Warm paper ground, chunky outlined buttons that press down, tags as tilted stickers beside each feature, and the product told in HTML vignettes: a "Done today" receipt of ticked tasks, a phase bar filling, a clipboard copy being cleaned up. Real shots in a window frame with stoplights.
3. **Wild card: mission control.** "Space Command" taken literally: a retro control panel where projects are stations and tasks are blinking lights, in the same palette. Probably too far; included so we know where the edge is.

### Steps

1. The designer mocks the three directions as `docs/design/mocks/site-v2-*.html`, the hero plus one feature section each first, then the full page for the one the user picks.
2. The website dev reviews them for the build: the Hugo layout split (the teaser is a hand-written HTML file mounted as `index.html` today), font hosting, image weight, motion and Reduce Motion, light and dark, and the redirects.
3. The user picks a direction; the commander records it here.
4. The designer finishes the full mock; the website dev builds it in `site/` and the theme, and deploys.
5. The content session restyles nothing, but checks the help still reads well in the new theme.

### Constraints

No cookies, tracking or third-party requests (the privacy page). Light and dark, following the system. Reduce Motion respected. Real screenshots stay the proof of the product; vignettes add to them, never replace them. Canadian spelling, and the copy style above.
