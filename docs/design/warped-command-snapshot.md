# warped-command scan snapshot

**Retired (2026-10-19).** warped-command is deprecated, so there's nothing left to diff against, and `tools/snapshot-diff.py` is gone. Core's parsers were checked this way while they were built; this page stays as history. `sc-snapshot` stays as a developer tool for reading what the scanner sees (the demo world is checked with it).

For checking Space Command's parsers against warped-command on the same folders. warped-command 0.55.0 adds the Obsidian command **Export scan snapshot**, which writes `warped-command-snapshot.json` at the vault root. It re-runs the vault scan, the Projects repo scan and the Hugo posts scan, and doesn't write project notes.

Space Command emits the same shape from its Core parsers, and the two are diffed. The snapshot is a second opinion, not the truth: warped-command can be wrong too. Each disagreement gets checked against the file itself, and whichever side misread it gets fixed (or the case becomes a fixture). If the snapshots stop being useful, drop this approach.

## Known problems in the data

- `section` is `null` for 196 of 314 `headerChild` rows across the first two vaults (`~/writing/me`, `~/writing/not-a-chef`), even straight under a tagged `###`. Trailing spaces on the heading don't explain it. Ignore `section` in the diff until it's fixed.
- Neither vault has a Projects base folder, so `projects` and `taskFiles` are empty in their exports. The repo side needs a warped export from a vault whose base folder is `~/projects`.

## Shape (schema 1)

Keys are sorted, indent is 2 spaces, there's a trailing newline, and missing values are `null`.

- **Top level:** `schema`, `version`, `generatedAt`, `items`, `taskFiles`, `projects`, `hugo`.
- **`items[]`:**
  - `root`: `"vault"` or `"projects"`.
  - `file`: relative to the vault for vault items, or to the Projects base folder for repo files (`app/BUGS.md`).
  - `line`: 1-based.
  - `text`: the trimmed raw line for vault items; the parser's text summary for structured items.
  - `kind`: `todo`, `idea`, `principle` or `bug`. `#todone` is kind `todo` with status `done`.
  - `status`: `open` or `done`.
  - `tags`: as written, sorted by code point.
  - `priority`: the highest of `p0`–`p4` present, or `null`.
  - `today`, `focus`, `snoozed` (`#future`, `#snooze`, `#snoozed`).
  - `section`: for a `headerChild`, the parent heading's label; for other vault items, the nearest heading or bold label; always `null` for structured items.
  - `source`: `taggedHeading` (the tagged `###` line itself), `headerChild` (a checkbox under it), `taggedLine`, or `structuredFile`.
  - `shape`: `checkbox`, `plainBullet`, `headerStandalone` or `headerNested` for structured items, otherwise `null`.
  - Sorted by root, file, line, kind, then text, all by code point.
- **`taskFiles.plans[]`:** `project`, `done`, `total`, and `phases[]` of `{name, done, total}` in file order. A phase is a `##` (or top-level `###`) section with at least one checkbox.
- **`taskFiles.structured[]`:** `project`, `file`, `shape` (`flatList` or `headerReport`), `itemCount`.
- **`projects[]`:** `name`, `path` (relative to the base folder), `title`, `stack` (sorted), `branch`, `remote`, `tag` (`#name`), `noteFile`, and `linkedItems[]` of `{file, line}`: vault items whose project tag matches, ignoring case.
- **`hugo`:** `contentDir` (relative to the vault, or `null` if the vault isn't a Hugo site) and `posts[]` of `{file, section, title, date, draft, summary}`. `title` falls back to the filename, `date` is `date` then `lastmod`, and `summary` is `description` or `summary`, then the body's opening paragraph.

## Expected differences

From warped-command's side:

- A vault item appears once for each cache it's in. Dedupe before diffing.
- A tagged heading and its children are separate rows.
- Ideas and principles are always `open`.
- `section` is always `null` for structured items.

From Space Command's design ([`architecture.md`](../architecture.md)):

- Snooze is independent of priority: a snoozed `#p1` stays `p1`, where `#future` replaced the priority in warped-command.
- Space Command scans several roots, not one vault plus one Projects folder, so `root` and `file` need mapping to a root-relative path.
- `stack` is always `[]` and `noteFile` is always `null`: both are warped-only concepts.
- Repos are found at any depth. warped stops at depth 3 and skips `archive`, `dist` and `build`.
- A vault item links to a repo when its tag's slug names exactly one repo. warped compares `#name` ignoring case.
- A repo nested inside another project (`sites/w42/themes/w42`) is a project in warped, and only a "Treat as project?" suggestion in Space Command.

## Running the comparison

```sh
swift run sc-snapshot ~/writing/me --projects ~/projects > /tmp/sc.json
tools/snapshot-diff.py ~/writing/me/warped-command-snapshot.json /tmp/sc.json
```

`sc-snapshot` walks a folder's Markdown with Core's parsers and prints this shape. With `--projects`, it also scans a projects folder with the Index's project detection. The diff matches rows by root, file and line, ignores `section` and `text`, and groups the disagreements with examples. It also compares projects (branch, remote, tag, `linkedItems`), task files (shape, `itemCount`) and plans.

The projects side keeps to warped-command's scope so the diff stays fair: git repos only, and only the task files at each repo's top level. `PLAN.md` feeds `plans`, not item rows.

## Findings (2026-10-16, Core 0.1.0)

`~/writing/me`: 388 of warped's 391 rows land on the same lines, with no kind, status, tag or priority disagreements on them. `~/writing/not-a-chef`: 51 of 52. One misread was ours, and it's fixed:

- **Fixed in Core:** an `IDEAS.md` with checkboxes under a `### History essays #ideas` heading was read as a header report, so the whole file became one item. A task file now reads as a header report only when it has `###` headings and either a status section (`## Open`) or no top-level bullets. Kept as a fixture.

The rest are differences by design, so they stay:

- **Finished tagged headings stay as items.** warped dropped a tagged heading once its children were all done or snoozed; Core keeps it, done when all its items are. 35 rows in `me`.
- **Bold sub-headings aren't items.** warped made `**Rename bugs** #p0` inside a tagged section a task of its own; Core doesn't.
- **Nested plain bullets are notes.** Under a tagged heading, a plain bullet nested under a child isn't a child. One with its own `#todone` is still read, as a tagged line.
- **Task files apply in vaults too.** `PLAN.md` and `IDEAS.md` read by their shape wherever they are, where warped read vault copies only for tags (90 `PLAN.md` rows in `not-a-chef`).
- **Done ideas are read.** A checked `#idea` is a done idea; warped stopped tracking it.
- **A checked `#todo` line is done**, without writing `#todone` the way warped's scan did.

## Findings (2026-10-16, Index 0.2.0)

Space Command's side on `~/projects`: 36 repos (every `.git` on disk, including the nested `sites/w42/themes/w42`), 7 task files, 3 plans and 89 repo rows. The first scan took 2.6 s. The vault side is unchanged: 388 of warped's 391 rows on the same lines. The repo-side diff waits for a warped export with `~/projects` as its base folder.

Index 0.2.1: nested repos are suggested rather than detected, so it's 35 git repos (`sites/w42/themes/w42` is suggested). Task files, plans and repo rows are unchanged.

Index 0.2.3: anything nested in another project, repo or Hugo site, is suggested. `~/projects` has 35 projects (35 repos, of which `sites/w42` is also a Hugo site) and 2 nested suggestions (`sites/w42/themes/w42`, `utilities/scorekeep/site`). Before this, `scorekeep/site` was a Hugo-only project, so the real total was 36. The snapshot lists git repos only, as warped does, so its counts are unchanged (35, 7, 3, 89). `sc-snapshot --projects` prints this summary to stderr.
