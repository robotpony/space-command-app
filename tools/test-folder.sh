#!/usr/bin/env bash
# Rebuilds the playtest folder, ~/projects/test, from scratch: every case as
# first written, with checks, ticks, follows and ignores back to off. The old
# folder goes to the Trash, so nothing is lost. Entries for test/ in
# ~/projects/.spacecommand.toml (follow, ignore, promote) are taken out too.
# App-side state (Not Now answers, hidden checks, the last file used) isn't in
# files: Settings › Advanced › Hidden and Reset Panel State cover those.
#
# Usage: tools/test-folder.sh [folder]   (default ~/projects/test)
set -euo pipefail

T="${1:-$HOME/projects/test}"
ROOT="$(dirname "$T")"
MARK="# Space Command playtest cases"

if [[ -e "$T" ]]; then
  if ! head -1 "$T/README.md" 2>/dev/null | grep -qx "$MARK"; then
    echo "error: $T exists but isn't the playtest folder (no '$MARK' README); leaving it alone." >&2
    exit 1
  fi
  stamp="$(date +%Y%m%d-%H%M%S)"
  mv "$T" "$HOME/.Trash/test-$stamp"
  echo "Moved the old folder to the Trash as test-$stamp."
fi
mkdir -p "$T"

# wrapped-lines (0.174.0): an indented line carries a task on, its tags included; a flush one never does.
mkdir -p "$T/wrapped-lines"
cat > "$T/wrapped-lines/notes.md" <<'EOF'
# Wrapped lines

### Chapter 3 #todo

- [ ] Finish the chapter on
  sourdough starters #focus
- [ ] Retest the rye starter
- [ ] Write the sidebar
on dead starters

#todo Buy rye flour
#todo Order a new
  proofing basket #p1
#todo Email the editor

- ~~Fix the oven timer
  bug~~ #todo
- ~~Fix the scale~~
  readout #todo
EOF

# links-and-images: tags in alt text and link targets aren't items; a link's text is.
mkdir -p "$T/links-and-images"
cat > "$T/links-and-images/notes.md" <<'EOF'
# Links and images

![The card, with Later and Select a #todo.](card.png "Once a day.")
See [the guide](guide.md "Focus #todo") for more.
[Read the #todo guide](guide.md) is a task, from its link text.
EOF

# Commits use a fixed name, so the cases don't depend on the user's git config.
export GIT_AUTHOR_NAME="Playtest" GIT_AUTHOR_EMAIL="playtest@example.org"
export GIT_COMMITTER_NAME="Playtest" GIT_COMMITTER_EMAIL="playtest@example.org"

# test-project: a PLAN.md and nothing else, plus a symlinked folder.
mkdir -p "$T/test-project"
cat > "$T/test-project/PLAN.md" <<'EOF'
# Test plan

This is a testing folder.

## Tests to run each build #todo

- [ ] Check this off!
- [ ] Review the linked subfolder
- [ ] Done
EOF
[[ -d "$HOME/writing/warped-claude" ]] && ln -s "$HOME/writing/warped-claude/" "$T/test-project/warped-claude"

# chapters: three numbered chapters, no PLAN.md.
mkdir -p "$T/chapters"
printf '# Opening\n\nA first chapter.\n' > "$T/chapters/01 Opening.md"
printf '# Middle\n\nA second chapter.\n' > "$T/chapters/02 Middle.md"
printf '# Ending\n\nA third chapter.\n' > "$T/chapters/03 Ending.md"

# repo-with-docs-site: a repo with a Hugo site in docs/.
R="$T/repo-with-docs-site"
mkdir -p "$R/docs/content/posts"
printf '# Repo with a docs site\n\n- [ ] Test the nested site #sctest\n' > "$R/README.md"
printf 'baseURL = "https://example.org/"\ntitle = "Docs"\n' > "$R/docs/hugo.toml"
printf -- '---\ntitle: "A draft post"\ndate: 2026-10-18\ndraft: true\n---\n\nTest post.\n' > "$R/docs/content/posts/a-draft-post.md"
git -C "$R" init -q

# site-with-theme: a Hugo site whose theme holds an exampleSite and a test
# site, beside a real microsite in docs/.
R="$T/site-with-theme"
mkdir -p "$R/content/posts" "$R/docs/content" "$R/themes/fish/exampleSite/content" "$R/themes/fish/tests/sites/x/content"
printf '# Site with a theme\n\n- [ ] Check the fixture sites #sctest\n' > "$R/README.md"
printf 'baseURL = "https://example.org/"\ntitle = "Site"\ntheme = "fish"\n' > "$R/hugo.toml"
printf 'title = "Docs"\n' > "$R/docs/hugo.toml"
printf 'title = "Example"\ntheme = "fish"\n' > "$R/themes/fish/exampleSite/hugo.toml"
printf 'title = "X"\n' > "$R/themes/fish/tests/sites/x/hugo.toml"
printf -- '---\ntitle: "A post"\ndate: 2026-10-18\n---\n\nA post.\n' > "$R/content/posts/a-post.md"
printf -- '---\ntitle: "A docs page"\ndate: 2026-10-18\n---\n\nDocs.\n' > "$R/docs/content/a-docs-page.md"
printf -- '---\ntitle: "An example post"\ndate: 2026-10-18\n---\n\nExample.\n' > "$R/themes/fish/exampleSite/content/an-example-post.md"
git -C "$R" init -q

# repo-with-plan: phases, a README reviewed long ago with commits since, no LICENSE.
R="$T/repo-with-plan"
mkdir -p "$R"
cat > "$R/README.md" <<'EOF'
---
reviewed: 2026-08-01
---

# Repo with a plan

A playtest case for health rows and plan phases.
EOF
cat > "$R/PLAN.md" <<'EOF'
# Plan

## Phase 1: Sketch

- [x] Rough out the idea
- [x] Pick a name

## Phase 2: Build

- [x] Make the first pass
- [ ] Wire up the second pass
- [ ] Check it against the sketch

## Phase 3: Ship

- [ ] Write the notes
- [ ] Tell someone
EOF
git -C "$R" init -q
git -C "$R" add README.md PLAN.md
git -C "$R" commit -q -m "Start the plan"
for i in 1 2 3; do
  echo "Change $i" >> "$R/notes.txt"
  git -C "$R" add notes.txt
  git -C "$R" commit -q -m "Change $i"
done

# hugo-site: a site with a published post and a draft using its own note key.
S="$T/hugo-site"
mkdir -p "$S/content/posts"
printf 'baseURL = "https://example.org/"\ntitle = "Test site"\n' > "$S/hugo.toml"
printf -- '---\ntitle: "A post in progress"\ndate: 2026-10-18\ndraft: true\nstatus: Needs photos\n---\n\nDraft body.\n' > "$S/content/posts/in-progress.md"
printf -- '---\ntitle: "A published post"\ndate: 2026-10-01\n---\n\nPublished body.\n' > "$S/content/posts/published.md"
printf '# To do\n\n- [ ] Write the next post #todo\n' > "$S/TODO.md"
# View on Site: two built pages (one under its slug), and a post never built.
printf -- '---\ntitle: "A renamed post"\ndate: 2026-09-20\nslug: a-new-name\n---\n\nRenamed body.\n' > "$S/content/posts/renamed.md"
printf -- '---\ntitle: "A post not built yet"\ndate: 2026-09-10\n---\n\nUnbuilt body.\n' > "$S/content/posts/unbuilt.md"
for page in posts/published posts/a-new-name; do
  mkdir -p "$S/public/$page"
  printf '<!doctype html><title>%s</title>\n' "$page" > "$S/public/$page/index.html"
done

# live-drafts: two drafts, one built in public/ (a live draft), one not (0.117.0).
S="$T/live-drafts"
mkdir -p "$S/content/recipes" "$S/public/recipes/test-kitchen-stew"
printf 'baseURL = "https://example.org/"\ntitle = "Live drafts"\n' > "$S/hugo.toml"
printf -- '---\ntitle: "Test kitchen stew"\ndate: 2026-10-24\ndraft: true\n---\n\nBuilt as a draft.\n' > "$S/content/recipes/test-kitchen-stew.md"
printf -- '---\ntitle: "Unbuilt soup"\ndate: 2026-10-22\ndraft: true\n---\n\nNot built.\n' > "$S/content/recipes/unbuilt-soup.md"
printf '<!doctype html><title>Test kitchen stew</title>\n' > "$S/public/recipes/test-kitchen-stew/index.html"

# save-to-post: a Hugo site whose posts are page bundles with their
# images beside them, a bundle draft and a single-file draft, for Save to
# Post and Make It a Folder Post (0.157.0, T200–T204).
S="$T/save-to-post"
mkdir -p "$S/content/posts/first-loaf" "$S/content/posts/rye-week" "$S/content/posts/sidebars-revisited"
printf 'baseURL = "https://example.org/"\ntitle = "Save to Post"\n' > "$S/hugo.toml"
printf -- '---\ntitle: "First loaf"\ndate: 2026-09-01\n---\n\n![The crumb](first-loaf-1.png)\n' > "$S/content/posts/first-loaf/index.md"
printf -- '---\ntitle: "Rye week"\ndate: 2026-09-20\n---\n\n![Rye](rye-week-1.png)\n' > "$S/content/posts/rye-week/index.md"
printf -- '---\ntitle: "On notebooks"\ndate: 2026-11-01\ndraft: true\n---\n\nA single-file draft.\n' > "$S/content/posts/on-notebooks.md"
# Edited last, so it leads Save to Post's drafts.
sleep 1
printf -- '---\ntitle: "Sidebars, revisited"\ndate: 2026-11-05\ndraft: true\n---\n\nA bundle draft.\n' > "$S/content/posts/sidebars-revisited/index.md"
# jekyll-site and hexo-site: a Jekyll and a Hexo site, each a git repo as
# real ones are, for Posts' Publish, Unpublish, New post, Live and Preview
# (0.158.0, T206–T210). Their tools aren't needed until ▶.
S="$T/jekyll-site"
mkdir -p "$S/_posts" "$S/food/_posts" "$S/_drafts" "$S/_site/2026/10/01"
printf 'title: Jekyll test\nurl: "https://jekyll.example"\nbaseurl: ""\n' > "$S/_config.yml"
printf 'source "https://rubygems.org"\ngem "jekyll", "~> 4.3"\n' > "$S/Gemfile"
printf -- '---\nlayout: post\ntitle: "First loaf"\ndate: 2026-10-01\n---\n\n![The crumb](/assets/images/first-loaf/crumb.png)\n' > "$S/_posts/2026-10-01-first-loaf.md"
printf -- '---\nlayout: post\ntitle: "Rye week"\n---\n\nDated by its name.\n' > "$S/_posts/2026-10-20-rye-week.md"
printf -- '---\nlayout: post\ntitle: "Held back"\npublished: false\n---\n\nIn _posts, kept off the site.\n' > "$S/_posts/2026-11-01-held-back.md"
printf -- '---\nlayout: post\ntitle: "Soup"\n---\n\nIn the food category.\n' > "$S/food/_posts/2026-09-01-soup.md"
printf -- '---\nlayout: post\ntitle: "Notes"\n---\nNo date in its name, so not a post.\n' > "$S/_posts/notes.md"
printf -- '---\nlayout: post\ntitle: "Sidebars, revisited"\nworking_on: the second half\n---\n\nA draft.\n' > "$S/_drafts/sidebars-revisited.md"
printf '<!doctype html><title>First loaf</title>\n' > "$S/_site/2026/10/01/first-loaf.html"
printf '_site/\n' > "$S/.gitignore"
git -C "$S" init -q

S="$T/hexo-site"
mkdir -p "$S/source/_posts/first-loaf" "$S/source/_drafts/stew-night" "$S/source/about" "$S/scaffolds" "$S/public/2026/10/01/first-loaf"
printf 'title: Hexo test\nurl: https://hexo.example/blog\nnew_post_name: :title.md\npost_asset_folder: true\npermalink: :year/:month/:day/:title/\n' > "$S/_config.yml"
printf '{\n  "name": "hexo-test",\n  "hexo": { "version": "7.3.0" },\n  "dependencies": { "hexo": "^7.3.0", "hexo-server": "^3.0.0" }\n}\n' > "$S/package.json"
printf -- '---\ntitle: {{ title }}\nscaffolded: yes\ntags:\n---\n' > "$S/scaffolds/draft.md"
printf -- '---\ntitle: First loaf\ndate: 2026-10-01 09:00:00\n---\n\n![Crumb](crumb.png)\n' > "$S/source/_posts/first-loaf.md"
printf 'not really a png\n' > "$S/source/_posts/first-loaf/crumb.png"
printf -- '---\ntitle: Stew night\ntags:\n---\n\n![The pot](pot.png)\n' > "$S/source/_drafts/stew-night.md"
printf 'not really a png\n' > "$S/source/_drafts/stew-night/pot.png"
printf -- '---\ntitle: About\ndate: 2026-01-01\n---\nA page, not a post.\n' > "$S/source/about/index.md"
printf '<!doctype html><title>First loaf</title>\n' > "$S/public/2026/10/01/first-loaf/index.html"
printf 'public/\nnode_modules/\n' > "$S/.gitignore"
git -C "$S" init -q

# eleventy-site: an Eleventy site whose content/blog is tagged posts by its
# data file, with a draft: true draft, a permalink: false one, a folder post,
# a built page in _site/, and a second dated folder (notes) to offer;
# eleventy-two has two dated folders and no tagged one, so each is offered
# (0.160.0, T212–T214).
S="$T/eleventy-site"
mkdir -p "$S/_data" "$S/content/blog/rye-week" "$S/content/notes" "$S/_site/blog/first-loaf"
printf 'export default async function (eleventyConfig) {}\n\nexport const config = {\n  dir: { input: "content", data: "../_data" },\n};\n' > "$S/eleventy.config.js"
printf '{\n  "title": "Eleventy test",\n  "url": "https://eleventy.example/"\n}\n' > "$S/_data/metadata.json"
printf '{\n  "devDependencies": { "@11ty/eleventy": "^3.0.0" }\n}\n' > "$S/package.json"
printf 'export default {\n  tags: ["posts"],\n};\n' > "$S/content/blog/blog.11tydata.js"
printf -- '---\ntitle: First loaf\ndate: 2026-10-01\n---\n\nBuilt.\n' > "$S/content/blog/first-loaf.md"
printf -- '---\ntitle: Rye week\ndate: 2026-10-20\n---\n\nA folder post.\n' > "$S/content/blog/rye-week/index.md"
printf -- '---\ntitle: Sidebars, revisited\ndraft: true\nworking_on: the second half\n---\n\nA draft.\n' > "$S/content/blog/sidebars-revisited.md"
printf -- '---\ntitle: Held back\ndate: 2026-11-01\npermalink: false\n---\n\nNot written out.\n' > "$S/content/blog/held-back.md"
for d in 01 02 03; do printf -- '# Note %s\n' "$d" > "$S/content/notes/2026-01-$d-note.md"; done
printf '<!doctype html><title>First loaf</title>\n' > "$S/_site/blog/first-loaf/index.html"
printf '_site/\nnode_modules/\n' > "$S/.gitignore"
git -C "$S" init -q

S="$T/eleventy-two"
mkdir -p "$S/src/news" "$S/src/journal"
printf 'module.exports = function () {\n  return { dir: { input: "src" } };\n};\n' > "$S/.eleventy.js"
for d in 01 02 03; do
  printf -- '---\ntitle: News %s\n---\n' "$d" > "$S/src/news/2026-03-$d-news.md"
  printf -- '---\ntitle: Day %s\n---\n' "$d" > "$S/src/journal/2026-04-$d-day.md"
done
git -C "$S" init -q

# astro-site: an Astro site whose one collection (src/content/blog, from its
# content.config.ts) has an .md post dated "Jul 08 2022", an .mdx post, a
# draft: true draft, and a built page in dist/; astro-two has two
# collections with no draft field, so each is offered and its posts have
# no drafts (0.161.0, T215–T217).
S="$T/astro-site"
mkdir -p "$S/src/content/blog" "$S/src/content/authors" "$S/dist/blog/first-post"
printf "import { defineConfig } from 'astro/config';\n\nexport default defineConfig({\n\tsite: 'https://astro.example',\n});\n" > "$S/astro.config.mjs"
printf "import { defineCollection, z } from 'astro:content';\nimport { glob } from 'astro/loaders';\n\nconst blog = defineCollection({\n\tloader: glob({ base: './src/content/blog', pattern: '**/*.{md,mdx}' }),\n});\n\nexport const collections = { blog };\n" > "$S/src/content.config.ts"
printf -- "---\ntitle: 'First post'\ndescription: 'Lorem ipsum'\npubDate: 'Jul 08 2022'\nheroImage: '../../assets/hero.jpg'\ntags: [bread]\n---\n\nThe first.\n" > "$S/src/content/blog/first-post.md"
printf -- "---\ntitle: 'Using MDX'\ndescription: 'An MDX post'\npubDate: 'Jun 01 2024'\ndraft: false\n---\n\n<Note>An MDX post.</Note>\n" > "$S/src/content/blog/using-mdx.mdx"
printf -- "---\ntitle: 'Sidebars, revisited'\ndescription: ''\npubDate: 'Nov 01 2026'\ndraft: true\nworking_on: the second half\n---\n\nA draft.\n" > "$S/src/content/blog/sidebars-revisited.md"
printf '{ "name": "B" }\n' > "$S/src/content/authors/b.json"
printf '<!doctype html><title>First post</title>\n' > "$S/dist/blog/first-post/index.html"
printf 'dist/\nnode_modules/\n' > "$S/.gitignore"
git -C "$S" init -q

S="$T/astro-two"
mkdir -p "$S/src/content/blog" "$S/src/content/notes"
printf 'import { defineConfig } from "astro/config";\nexport default defineConfig({});\n' > "$S/astro.config.ts"
printf -- '---\ntitle: One\npubDate: 2026-01-01\n---\n' > "$S/src/content/blog/one.md"
printf -- '---\ntitle: Two\npubDate: 2026-01-02\n---\n' > "$S/src/content/notes/two.md"
git -C "$S" init -q

# sites-in-project: a repo holding a Jekyll site (blog/), an Astro site
# (companion/), and a Jekyll site under tests/, a fixture by the default
# Never treat these as sites (0.163.0, T224).
S="$T/sites-in-project"
mkdir -p "$S/blog/_posts" "$S/blog/_drafts" "$S/companion/src/content/blog" "$S/tests/demo/_posts"
printf '# Sites in a project\n\n- [ ] Look at each site on Posts\n' > "$S/TODO.md"
printf 'title: In-project blog\nurl: https://inside.example\n' > "$S/blog/_config.yml"
printf -- '---\ntitle: "Inside, first"\n---\n\nA post.\n' > "$S/blog/_posts/2026-10-02-inside-first.md"
printf -- '---\ntitle: "Inside, draft"\n---\n\nA draft.\n' > "$S/blog/_drafts/inside-draft.md"
printf "import { defineConfig } from 'astro/config';\nexport default defineConfig({ site: 'https://companion.example' });\n" > "$S/companion/astro.config.mjs"
printf -- "---\ntitle: 'Companion note'\npubDate: 'Oct 03 2026'\n---\n\nA note.\n" > "$S/companion/src/content/blog/companion-note.md"
printf 'title: Demo\n' > "$S/tests/demo/_config.yml"
printf -- '---\ntitle: "A fixture post"\n---\n' > "$S/tests/demo/_posts/2026-10-01-fixture.md"
git -C "$S" init -q

# A small PNG at 2× (144 dpi), as a Retina screenshot is, to copy from Finder.
mkdir -p "$T/clipboard"
python3 - "$T/clipboard/retina-shot.png" <<'PY'
import struct, sys, zlib
w, h = 320, 200
rows = b"".join(b"\x00" + bytes(v for x in range(w) for v in (x * 255 // w, y * 255 // h, 160)) for y in range(h))
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
png += chunk(b"pHYs", struct.pack(">IIB", 5669, 5669, 1)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
PY
# Copy for Claude (0.159.0, T211): the same PNG named as macOS names a
# screenshot, with the narrow no-break space before "PM", and a text file.
cp "$T/clipboard/retina-shot.png" "$T/clipboard/Screenshot 2026-11-07 at 2.25.10"$'\u202f'"PM.png"
printf 'Notes for a session.\n' > "$T/clipboard/Meeting notes (draft).txt"

# writing-vault and writing-repo: a vault's notes and a repo's docs on
# Posts (0.133.0).
S="$T/writing-vault"
mkdir -p "$S/.obsidian" "$S/kitchen"
printf '{}\n' > "$S/.obsidian/app.json"
printf -- '---\nworking_on: the rye section\n---\n\n# Chapter 4 · Starters\n\nRye wants more water.\n' > "$S/Chapter 4.md"
printf '# Kitchen log #draft\n\nToday the starter doubled.\n' > "$S/kitchen/Kitchen log.md"
printf '# Hydration table\n\n| Flour | Water |\n' > "$S/Hydration table.md"
printf 'Flour notes, no heading.\n' > "$S/Flour notes.md"
printf -- '- [ ] Bake the test loaf #todo\n' > "$S/TODO.md"
printf '# Old notes\n' > "$S/Old notes.md"
touch -t 202503010000 "$S/Old notes.md"
R="$T/writing-repo"
mkdir -p "$R/docs/design"
printf '# Writing repo\n' > "$R/README.md"
printf '# Guide\n' > "$R/docs/guide.md"
printf '# Panel\n' > "$R/docs/design/panel.md"
printf '# Changes\n' > "$R/CHANGELOG.md"
printf '# Plan\n\n## Phase 1\n\n- [ ] Ship\n' > "$R/PLAN.md"
printf 'Not a doc.\n' > "$R/notes.md"
git -C "$R" init -q

# preview-site: a tiny Hugo site that builds, for Preview (0.91.0). Its
# baseURL has a path, so local addresses carry /blog/; one post has a slug.
S="$T/preview-site"
mkdir -p "$S/content/posts" "$S/layouts"
printf 'baseURL = "https://example.org/blog/"\ntitle = "Preview site"\n' > "$S/hugo.toml"
printf '<!doctype html><title>{{ .Site.Title }}</title><h1>{{ .Site.Title }}</h1>{{ range .Site.RegularPages }}<p><a href="{{ .RelPermalink }}">{{ .Title }}</a></p>{{ end }}\n' > "$S/layouts/home.html"
printf '<!doctype html><title>{{ .Title }}</title><h1>{{ .Title }}</h1>{{ .Content }}\n' > "$S/layouts/single.html"
printf '<!doctype html><title>{{ .Title }}</title><h1>{{ .Title }}</h1>{{ range .Pages }}<p><a href="{{ .RelPermalink }}">{{ .Title }}</a></p>{{ end }}\n' > "$S/layouts/list.html"
printf -- '---\ntitle: "A draft to preview"\ndate: 2026-10-20\ndraft: true\n---\n\nThis draft only shows with hugo server -D.\n' > "$S/content/posts/draft.md"
printf -- '---\ntitle: "A post with a slug"\ndate: 2026-10-01\nslug: renamed\n---\n\nServed at /blog/posts/renamed/.\n' > "$S/content/posts/slugged.md"

# preview-config-site: a Hugo site with a preview-only config in tools/,
# which ▶ offers once (0.144.0); its home page says whether it's layered.
S="$T/preview-config-site"
mkdir -p "$S/content/posts" "$S/layouts" "$S/tools"
printf 'baseURL = "https://example.org/"\ntitle = "Preview config off"\n' > "$S/hugo.toml"
printf '# Preview only: layered on hugo.toml.\ntitle = "Preview config on"\n' > "$S/tools/hugo.preview.toml"
printf '<!doctype html><title>{{ .Site.Title }}</title><h1>{{ .Site.Title }}</h1>\n' > "$S/layouts/home.html"
printf -- '---\ntitle: "A draft with a preview config"\ndate: 2026-10-29\ndraft: true\n---\n\nBody.\n' > "$S/content/posts/draft.md"

# preview-config-waits: its preview config mounts vendor/, not there yet,
# so ▶ doesn't offer it (0.144.0).
S="$T/preview-config-waits"
mkdir -p "$S/content/posts" "$S/layouts"
printf 'baseURL = "https://example.org/"\ntitle = "Waits"\n' > "$S/hugo.toml"
printf '[[module.mounts]]\nsource = "content"\ntarget = "content"\n\n[[module.mounts]]\nsource = "vendor"\ntarget = "static/vendor"\n' > "$S/hugo.preview.toml"
printf '<!doctype html><title>{{ .Site.Title }}</title><h1>{{ .Site.Title }}</h1>\n' > "$S/layouts/home.html"
printf -- '---\ntitle: "A post that waits"\ndate: 2026-10-29\n---\n\nBody.\n' > "$S/content/posts/post.md"

# preview-broken: a Hugo site whose template doesn't parse, so ▶ fails (0.91.0).
S="$T/preview-broken"
mkdir -p "$S/content/posts" "$S/layouts"
printf 'baseURL = "https://example.org/"\ntitle = "Broken site"\n' > "$S/hugo.toml"
printf '<!doctype html>{{ .Title\n' > "$S/layouts/single.html"
printf -- '---\ntitle: "A post on a broken site"\ndate: 2026-10-02\n---\n\nBody.\n' > "$S/content/posts/post.md"

# !!!archived: projects in a folder whose name starts with "!", which an
# ignore entry must escape, for Leave Out and Ignored in (0.95.4).
for P in old-game old-site; do
  mkdir -p "$T/!!!archived/$P"
  printf '# Plan\n\n- [ ] Leave %s out\n' "$P" > "$T/!!!archived/$P/PLAN.md"
done

# grouped: a subfolder holding two projects, which Settings › Folders
# shows as one row with Leave Out All (0.98.0).
for P in first-app second-app; do
  mkdir -p "$T/grouped/$P"
  printf '# Plan\n\n- [ ] Group %s\n' "$P" > "$T/grouped/$P/PLAN.md"
done

# newpost-mixed: New post's sections and habits (0.92.0). posts/ is mostly
# bundles, notes/ single files; notes/ has the newest post, so it leads.
S="$T/newpost-mixed"
mkdir -p "$S/content/posts/stew" "$S/content/posts/bread" "$S/content/notes"
printf 'baseURL = "https://example.org/"\ntitle = "Mixed site"\n' > "$S/hugo.toml"
printf -- '---\ntitle: "Stew"\ndate: 2026-09-01\ntags: [food, winter]\nslug: stew-night\n---\n\nA stew.\n' > "$S/content/posts/stew/index.md"
printf -- '---\ntitle: "Bread"\ndate: 2026-08-01\ncategories:\n  - baking\n---\n\nA loaf.\n' > "$S/content/posts/bread/index.md"
printf -- '---\ntitle: "A single post"\ndate: 2026-07-01\n---\n\nOne file.\n' > "$S/content/posts/single.md"
printf -- '---\ntitle: "A quick note"\ndate: 2026-10-10\n---\n\nShort.\n' > "$S/content/notes/quick.md"
printf -- '---\ntitle: "Already here"\ndate: 2026-06-01\n---\n\nTaken.\n' > "$S/content/notes/already-here.md"

# newpost-toml: a site whose posts use TOML front-matter, with no archetype (0.92.0).
S="$T/newpost-toml"
mkdir -p "$S/content/posts"
printf 'baseURL = "https://example.org/"\ntitle = "TOML site"\n' > "$S/hugo.toml"
printf -- "+++\ntitle = 'A TOML post'\ndate = 2026-10-01\n+++\n\nBody.\n" > "$S/content/posts/toml-post.md"

# newpost-archetype: an archetype with template actions, a plain field and body text (0.92.0).
S="$T/newpost-archetype"
mkdir -p "$S/content/posts" "$S/archetypes"
printf 'baseURL = "https://example.org/"\ntitle = "Archetype site"\n' > "$S/hugo.toml"
printf -- '---\ntitle: "{{ replace .File.ContentBaseName \"-\" \" \" | title }}"\ndate: {{ .Date }}\ndraft: true\nworking_on: Outline it\nsummary: "{{ .Name }}"\n---\n\nStart with the hook.\n\n{{< figure src="cover.jpg" >}}\n' > "$S/archetypes/default.md"
printf -- '---\ntitle: "An earlier post"\ndate: 2026-09-15\n---\n\nBody.\n' > "$S/content/posts/earlier.md"

# newpost-broken: an archetype hugo can't parse, so New post fails with Posts Help · Show Log (0.93.1).
S="$T/newpost-broken"
mkdir -p "$S/content/posts" "$S/archetypes"
printf 'baseURL = "https://example.org/"\ntitle = "Broken archetype"\n' > "$S/hugo.toml"
printf -- '---\ntitle: "{{ .Name }"\ndraft: true\n---\n' > "$S/archetypes/default.md"
printf -- '---\ntitle: "An earlier post"\ndate: 2026-09-15\n---\n\nBody.\n' > "$S/content/posts/earlier.md"

# triage: a #triage heading in IDEAS.md and a session's ␣⌘ Triage copy, sorted
# into PLAN.md's new phase or Future (Phase 24, Triage lists, 0.140.0).
R="$T/triage"
mkdir -p "$R"
cat > "$R/PLAN.md" <<'EOF'
# Plan

## Phase 1 · Build

- [x] Draw the list
- [ ] Sort the list

## Future

- [ ] Someday, a widget
EOF
cat > "$R/IDEAS.md" <<'EOF'
# Ideas

## Requests from the beta #triage

- Settings search finds a pane's notes
- Drag a task between projects
- Colour themes beyond light and dark
EOF
cat > "$R/copy.txt" <<'EOF'
␣⌘ Triage · commander · 2026-10-29 · in triage
# Beta requests
1. Open the project's terminal from its header (the user, twice; recommended: plan)
2. A Today widget for the desktop (needs a widget extension; recommended: later)
3. Show word counts on every draft row (the detail already has them; recommended: drop)
EOF
git -C "$R" init -q
git -C "$R" add PLAN.md IDEAS.md copy.txt
git -C "$R" -c user.name=test -c user.email=test@example.com commit -qm "Triage fixture"

# triage-file: a whole file to sort (its title's #triage takes plain bullets
# and boxes), into a plan whose phases aren't numbered, and a Triage copy
# with no project (questions 33, 34, 39, 47; 0.141.0).
R="$T/triage-file"
mkdir -p "$R"
cat > "$R/PLAN.md" <<'EOF'
# Plan

## Prototype

- [x] Sketch the timer

## Release

- [ ] Ship it

## Future

- [ ] Someday, sounds
EOF
cat > "$R/requests.md" <<'EOF'
# Requests #triage

Gathered from the beta.

- A pause button
  - a note on it, not an item
- [ ] Laps
- Themes
EOF
cat > "$R/copy-unfiled.txt" <<'EOF'
␣⌘ Triage · commander · 2026-10-29
# Unfiled requests
1. A menu bar timer (asked twice; recommended: plan)
2. Sync to the phone (recommended: later)
EOF
git -C "$R" init -q
git -C "$R" add PLAN.md requests.md copy-unfiled.txt
git -C "$R" -c user.name=test -c user.email=test@example.com commit -qm "Triage file fixture"

# focus-simpler: a section that's the focus, with prose and four tasks, for the
# slim card, its detail and Tick All (Phase 24, Focus, simpler, 0.140.0).
R="$T/focus-simpler"
mkdir -p "$R"
cat > "$R/PLAN.md" <<'EOF'
# Plan

## Search at scale #focus

Time it on 4,000 and 100,000 items in Release, typing and deleting alike, against 40–50 ms a keystroke.

- [x] Build the 4,000-item fixture
- [ ] Run the bench on it, typing and deleting
- [ ] Build the 100,000-item fixture
- [ ] Move the list build off the main thread, only if needed

## Later

- [ ] Write it up
EOF
git -C "$R" init -q
git -C "$R" add PLAN.md
git -C "$R" -c user.name=test -c user.email=test@example.com commit -qm "Focus fixture"

# focus-p0s: two projects with #p0s, for Focus on Today's p0 card and the
# menu bar mark's menu (Phase 24, Focus the #p0s, 0.142.0).
for name in kiosk ledger; do
  R="$T/focus-p0s/$name"
  mkdir -p "$R"
  case $name in
    kiosk) printf -- '# Kiosk\n\n- [ ] Fix the card reader timeout #p0\n- [ ] Tidy the logs\n' > "$R/TODO.md"
           # A #p0 test line, left out of the focus (0.144.1).
           printf -- '# Tests\n\n- [ ] T1. The card reader recovers after a timeout #p0\n' > "$R/TESTING.md" ;;
    ledger) printf -- '# Ledger\n\n- [ ] Restore last night'"'"'s backup #p0\n- [ ] Sort the receipts #p2\n' > "$R/TODO.md" ;;
  esac
  git -C "$R" init -q
  git -C "$R" add .
  git -C "$R" -c user.name=test -c user.email=test@example.com commit -qm "Focus the #p0s fixture"
done

# focus-heading: tasks focused by their heading; Snooze puts one aside (0.91.0, 0.91.1).
mkdir -p "$T/focus-heading"
printf '# Log\n\n## Goals #todo #focus\n\n- [ ] Ship the heading test\n- [ ] Then the next goal\n' > "$T/focus-heading/TODO.md"

# project-next: a project's page with more tasks than it lists, and one with none (0.149.0, T183).
R="$T/project-next"
mkdir -p "$R"
cat > "$R/TODO.md" <<'EOF'
# To do

- [ ] First
- [ ] Second
- [ ] Fix the crash #p0
- [ ] Third
- [ ] Fourth
- [ ] Fifth
- [ ] Sixth
- [ ] Set aside #snooze
- [x] Finished
EOF
printf -- '- [ ] T1. Hidden hand test\n' > "$R/TESTING.md"
git -C "$R" init -q
git -C "$R" add TODO.md TESTING.md
git -C "$R" commit -q -m "Start"
R="$T/project-next-empty"
mkdir -p "$R"
printf '# Nothing to do here\n' > "$R/README.md"
git -C "$R" init -q
git -C "$R" add README.md
git -C "$R" commit -q -m "Start"

# test-rounds: a repo with a TESTING.md in each of the three states (0.89.0).
R="$T/test-rounds"
mkdir -p "$R"
cat > "$R/TESTING.md" <<'EOF'
# Hand tests

- [x] T1. Passed already
    Result: Works.
- [ ] T2. Failed with a tag #fail
    Result: Second row shows twice.
- [!] T3. Failed with a [!] box
- [ ] T4. Not run yet
- [ ] T5. Not run either
EOF
printf -- '- [ ] Real work, not a test\n' > "$R/TODO.md"
printf '# Changelog\n\n## 0.90.0 — 2026-10-21\n\n### Added\n\n- New Round.\n' > "$R/CHANGELOG.md"
cat > "$R/BUGS.md" <<'EOF'
# Bugs

## Open

- [ ] **T2 failed: Failed with a tag (0.89.0).** Second row shows twice.

## Fixed
EOF
git -C "$R" init -q
git -C "$R" add TESTING.md TODO.md CHANGELOG.md BUGS.md
git -C "$R" commit -qm "Test rounds case"

# failed-tests: a section of tests that's the focus, with one test left to
# run, so running it ends the focus with failures (0.135.0).
R="$T/failed-tests"
mkdir -p "$R"
cat > "$R/TESTING.md" <<'EOF'
# Hand tests

## Round 3 #focus

- [x] T10. The kiln heats to 1200 °C in an hour
- [ ] T12. Cone 6 glaze matures without crawling #fail
- [!] T15. The vent fan stops when the lid opens
- [ ] T19. Bisque firing log exports as CSV

## Later

- [ ] T20. The lid gasket seals
EOF
printf -- '- [ ] Order more cone 6 clay\n' > "$R/TODO.md"
git -C "$R" init -q
git -C "$R" add TESTING.md TODO.md
git -C "$R" commit -qm "Failed tests case"

# today-filters: lines for Today's Top, New and Stale. TODO.md is dated 45
# days back, so its lines read as stale (0.136.0).
R="$T/today-filters"
mkdir -p "$R"
cat > "$R/TODO.md" <<'EOF'
- [ ] Write the sandbox notes
- [ ] Try a Spotlight importer for tasks #p3
- [ ] Index the glossary #snooze
- [ ] Ship the release notes #p1
EOF
printf -- '- [ ] T1. The export opens #fail\n- [x] T2. The import reads\n' > "$R/TESTING.md"
git -C "$R" init -q
git -C "$R" add TODO.md TESTING.md
git -C "$R" commit -qm "Today filters case"
touch -t "$(date -v-45d +%Y%m%d%H%M)" "$R/TODO.md"

# notes: loose notes that tag other cases, and a fenced example.
mkdir -p "$T/notes"
printf '# Loose notes\n\n- [ ] Follow up on the second pass #repo-with-plan\n' > "$T/notes/loose.md"
printf '# Fenced example\n\nAn example, not a task:\n\n```\n- [ ] Not a real task #todo\n```\n\n- A real tagged line #todo\n' > "$T/notes/fenced.md"

# search: one word in done, snoozed and long rows.
mkdir -p "$T/search"
cat > "$T/search/marmalade.md" <<'EOF'
# Search

- [ ] Make Seville marmalade before the oranges go #todo #p1
- [x] Buy jars for the marmalade #todo
- [ ] Label the marmalade jars #todo #snooze
- [ ] This is a long task that keeps going well past the two lines a folded row shows, and only near its end does it mention marmalade #todo
EOF

# focus-queue: two focus items and two plain tasks.
mkdir -p "$T/focus-queue"
git -C "$T/focus-queue" init -q
printf '# Focus queue\n\n- [ ] Front of the queue #todo #focus #p1\n- [ ] Waiting behind it #todo #focus\n- [ ] Plain task one #todo\n- [ ] Plain task two #todo\n' > "$T/focus-queue/TODO.md"
git -C "$T/focus-queue" add TODO.md
git -C "$T/focus-queue" commit -q -m "Start the queue"

# peek-queue: four focus items in priority order, for ‹ › and Skip (0.118.0).
mkdir -p "$T/peek-queue"
git -C "$T/peek-queue" init -q
printf '# Peek queue\n\n- [ ] First up #todo #focus #p1\n- [ ] Second in line #todo #focus #p2\n- [ ] Third in line #todo #focus #p3\n- [ ] Fourth in line #todo #focus #p4\n- [ ] A plain task #todo\n' > "$T/peek-queue/TODO.md"
git -C "$T/peek-queue" add TODO.md
git -C "$T/peek-queue" commit -q -m "Start the queue"

# long-focus: a focus item far longer than half the panel, for the open card's cap (0.125.1).
mkdir -p "$T/long-focus"
git -C "$T/long-focus" init -q
printf '# Long focus\n\n- [ ] Finish the chapter on sourdough starters, which means rewriting the opening about wild yeast and lactobacilli, checking every hydration figure against the test bakes from September, adding the troubleshooting table for sluggish starters, moving the history aside into a sidebar, cutting the long anecdote about the market baker down to two sentences, redrawing the feeding schedule diagram so it reads at print size, asking the editor whether the rye starter section belongs here or in chapter five, confirming the metric and imperial conversions in every recipe box, writing the closing paragraph that leads into shaping, and finally reading the whole thing aloud once to catch the clumsy sentences before it goes out for review #todo #focus\n- [ ] A plain task #todo\n' > "$T/long-focus/TODO.md"
git -C "$T/long-focus" add TODO.md
git -C "$T/long-focus" commit -q -m "Start"

# bugs-grouped: a BUGS.md whose ## Open groups checkboxes under ###s, read as a list (0.118.1).
mkdir -p "$T/bugs-grouped"
git -C "$T/bugs-grouped" init -q
cat > "$T/bugs-grouped/BUGS.md" <<'EOF'
# Bugs

## Open

### Search

- [ ] Search is slow a keystroke
- [ ] Results flicker while typing

### To fix

- [ ] A zoomed window reads as full screen

## Fixed

- 2026-10-26: the pencil drew too dark
EOF
git -C "$T/bugs-grouped" add BUGS.md
git -C "$T/bugs-grouped" commit -q -m "Start the bugs"

# testing-guide: a TESTING.md that's a guide (cargo commands under ## headings, no boxes or T-numbers),
# beside a TODO.md of tasks: no tests, and one count on its page and in Tasks (0.170.4, T253-T255).
mkdir -p "$T/testing-guide"
git -C "$T/testing-guide" init -q
cat > "$T/testing-guide/TESTING.md" <<'EOF'
# Testing Guide

What you can run today.

## Unit testing with Cargo

```bash
cargo test
```

Over 250 tests run with `cargo test`.

## Console transcripts

Transcripts live in `tests/transcripts/`.

### What a broken world looks like

```bash
thwart validate --world /tmp/empty-world
```

## CI

Every push runs `cargo test`.
EOF
printf '# To do\n\n- [ ] Write the parser\n- [ ] Name the rooms\n- [x] Pick a licence\n' > "$T/testing-guide/TODO.md"
git -C "$T/testing-guide" add .
git -C "$T/testing-guide" commit -q -m "Start"

# snooze-dates: dated snoozes, relative to the reset: one waking tomorrow, in
# five days and in three weeks, one that woke this morning, one spent three
# days ago, bare snoozes, and a heading snoozed for a week. TODO.md is dated
# 45 days back, so its undated snoozes read as long (0.171.0, T259-T262).
R="$T/snooze-dates"
mkdir -p "$R"
git -C "$R" init -q
cat > "$R/TODO.md" <<EOF
# Bakery

- [ ] Send the beta to the bakery group #todo #snooze/$(date -v+1d +%F)
- [ ] Write the press note #todo #p2 #snooze/$(date -v+5d +%F)
- [ ] Ask the mill about winter rye #todo #snooze/$(date -v+21d +%F)
- [ ] Price the starter kits #todo #snooze/$(date +%F)
- [ ] Order flour #todo #snooze/$(date -v-3d +%F)
- [ ] Index the glossary #todo #snooze
- [ ] A chapter on wild yeast water #idea #future
- [ ] Fix the oven timer #todo
- [ ] Label the jars #todo

## Packaging #snooze/$(date -v+7d +%F)

- [ ] Order the boxes #todo
EOF
git -C "$R" add TODO.md
git -C "$R" commit -q -m "Snooze dates case"
touch -t "$(date -v-45d +%Y%m%d%H%M)" "$R/TODO.md"

# editors: one file per editor, for ticking while Obsidian, VS Code or iA Writer has it open (0.118.1, T113).
mkdir -p "$T/editors"
git -C "$T/editors" init -q
for editor in obsidian vscode ia-writer; do
  printf '# Open in %s\n\n- [ ] Tick me while the file is open #todo\n- [ ] Tick me after typing, before saving #todo\n- [ ] Tick me just after saving #todo\n' "$editor" > "$T/editors/$editor.md"
done
git -C "$T/editors" add .
git -C "$T/editors" commit -q -m "Start the editors"

# tasks-list: a section holding only the focus, wiki links, and a row to tick (0.66.0).
mkdir -p "$T/tasks-list/notes" "$T/tasks-list/a" "$T/tasks-list/b"
git -C "$T/tasks-list" init -q
cat > "$T/tasks-list/TODO.md" <<'EOF'
# Tasks list

## Deferred

- [ ] The only item in Deferred #todo #focus

## Now

- [ ] Read [[sc-wiki-note]] before starting #todo
- [ ] Check [[sc-wiki-note#Tools]] and [[sc-wiki-note|the alias]] #todo
- [ ] Two notes share this name: [[sc-twin]] #todo
- [ ] A missing note [[sc-nowhere]] and an embed ![[board.png]] in between #todo
- [ ] Tick me to watch me clear #todo
EOF
printf '# A wiki note\n\n## Tools\n\nOpened from a wiki link in tasks-list.\n' > "$T/tasks-list/notes/sc-wiki-note.md"
printf '# One twin\n' > "$T/tasks-list/a/sc-twin.md"
printf '# The other twin\n' > "$T/tasks-list/b/sc-twin.md"
git -C "$T/tasks-list" add -A
git -C "$T/tasks-list" commit -q -m "Start the list"

# quiet-project: a repo whose last commit and files are 60 days old, so
# Quiet Mode folds it; quiet-but-urgent is as old but holds a #p0 (0.69.0).
OLD_DATE="$(date -v-60d '+%Y-%m-%dT12:00:00')"
OLD_TOUCH="$(date -v-60d '+%Y%m%d1200')"
for Q in quiet-project quiet-but-urgent; do
  mkdir -p "$T/$Q"
  git -C "$T/$Q" init -q
done
printf '# Quiet project\n\n- [ ] Pick this back up someday #todo\n' > "$T/quiet-project/TODO.md"
printf '# Quiet but urgent\n\n- [ ] Renew the certificate #todo #p0\n' > "$T/quiet-but-urgent/TODO.md"
for Q in quiet-project quiet-but-urgent; do
  git -C "$T/$Q" add -A
  GIT_AUTHOR_DATE="$OLD_DATE" GIT_COMMITTER_DATE="$OLD_DATE" git -C "$T/$Q" commit -q -m "Last touched long ago"
  find "$T/$Q" -path "$T/$Q/.git" -prune -o -type f -exec touch -t "$OLD_TOUCH" {} +
done

# obsidian-links: a vault note for spacecommand://reveal and for opening
# through the Obsidian plugin (0.72.0). No plugin is installed here, so
# rows open with obsidian://open until one is copied in.
mkdir -p "$T/obsidian-links/.obsidian"
echo '[]' > "$T/obsidian-links/.obsidian/community-plugins.json"
cat > "$T/obsidian-links/notes.md" <<'EOF'
# Obsidian links

## Kitchen

- [ ] Feed the starter #todo
- [ ] Water the starter #todo

## Garden

- [ ] Water the starter #todo
EOF

# today-by-line: a busy file whose tasks are all old once the app has read
# it; a line added by hand is the only one Today shows (0.71.3).
mkdir -p "$T/today-by-line"
cat > "$T/today-by-line/PLAN.md" <<'EOF'
# Today by line

## Phase 1 · Build

- [ ] Sketch the parser
- [ ] Write the fixtures
- [ ] Wire up the index
- [ ] Draw the list
- [ ] Handle the empty state
EOF

# today-budget: five small repos whose lines are old once the app has read
# them; fill.sh then adds four fresh lines to each, more than Today's budget
# holds (3 a project, 12 in all), plus a #p1 that always shows (0.80.0).
for name in bakery garden kiln loom orchard; do
  mkdir -p "$T/today-budget/$name"
  printf '# %s\n\n- [ ] An old task in %s\n' "$name" "$name" > "$T/today-budget/$name/TODO.md"
  git -C "$T/today-budget/$name" init -q
  git -C "$T/today-budget/$name" add TODO.md
  git -C "$T/today-budget/$name" commit -q -m "Start"
done
cat > "$T/today-budget/fill.sh" <<'EOF'
#!/usr/bin/env bash
# Adds four fresh tasks to each project, a second apart, so the newest are clear.
cd "$(dirname "$0")"
for name in bakery garden kiln loom orchard; do
  for n in 1 2 3 4; do
    printf -- '- [ ] Fresh task %s in %s\n' "$n" "$name" >> "$name/TODO.md"
    sleep 1
  done
done
printf -- '- [ ] Urgent in kiln #p1\n' >> kiln/TODO.md
echo "Added 20 fresh tasks and a #p1."
EOF
chmod +x "$T/today-budget/fill.sh"

# p0-card: an open #p0, one under a #p0 heading, and a snoozed one, for
# Today's p0 card and the menu bar dot's tooltip (0.70.0). Notes, not a
# TODO.md: a task file's headings don't pass their tags to their items.
mkdir -p "$T/p0-card"
cat > "$T/p0-card/notes.md" <<'EOF'
# p0 card

- [ ] Rotate the leaked API key #todo #p0
- [ ] Ship it once the key is rotated #todo #p0 #snooze

### Outage follow-up #todo #p0

- [ ] Write the incident note
EOF

# clipboard: text to copy.
mkdir -p "$T/clipboard"
cat > "$T/clipboard/unwrap.txt" <<'EOF'
A line at the margin.

  An indented paragraph, as Terminal output often is, that runs
  across a few lines and should come out as one line with no
  leading spaces.

    A first-line indent, as in a book, where only the opening line
is pushed in and the rest sit at the margin.
EOF

cat > "$T/clipboard/terminal-list.txt" <<'EOF'
  1. Playtest the focus queue: focus a second item, and try Focus Now,
      Cancel and Focus Next.
  2. Drag the panel to the middle and click the desktop: it stays; drop
      it near an edge and it docks.
     - A nested note under the second item, wrapped once
       onto a second line.
  3. Tick an item that moves.
EOF
cat > "$T/clipboard/links.txt" <<'EOF'
https://example.com/posts/braising?id=7&utm_source=newsletter&utm_medium=email&fbclid=abc123
The notes are at https://example.com/notes and the draft is at https://example.com/draft for now.
EOF
# Blank lines before and after, and trailing spaces on two lines (0.72.1).
printf '\n\n   \nTidy clips are happy clips.   \nThe second line ends in a tab.\t\nThe third is clean.\n\n\n' > "$T/clipboard/untidy.txt"
cat > "$T/clipboard/mid-line.txt" <<'EOF'
the copy starts mid-line, as a terminal selection often does,
  and every line after the first
  sits two spaces in,
    - with a nested item
  that keeps its place.
EOF
# A hard-wrapped Markdown copy started mid-line, for the naming pass (0.79.0).
cat > "$T/clipboard/naming-pass.txt" <<'EOF'
the plan, as the terminal wrapped it, with **bold** marks
  and a list under it:

  - Rebuild the index, then check that the
    health card reads right
  - Ship the "naming pass" -- then wait
    for the playtest
EOF
cat > "$T/clipboard/bold-labels.md" <<'EOF'
# Guide

**Setup**

Install it, then open it.

**Then, carefully.**

A line with **bold** in it.
EOF
# Q&A (0.81.0): a session's question list, marker first, with yes/no, A/B and open questions.
cat > "$T/clipboard/questions.txt" <<'EOF'
␣⌘ Questions · playtest · 2026-10-20

1. Is the trash glyph easy to find on hover (yes/no)?
2. Should Copy Answers stay on the right (A), or move left of Copy (B, recommended)?
3. Fold the answered ones away (A), dim them (B), or leave them as they are (C)?
Still open:
4. What would you call this chip, if not Q&A?
5. Anything else to note?
EOF
# Q&A from a terminal and from another agent (0.84.0): indented and wrapped, then bold labels.
cat > "$T/clipboard/terminal-questions.txt" <<'EOF'
  Questions:

  107. Should implied yes/no and named "X or Y" options both get chips (A), or only
       implied yes/no for now (B)? I recommend A.
  108. Should a numbered statement with no "?" count as a question once the list has
       qualified on its other lines? Yes or no? I recommend yes.
EOF
cat > "$T/clipboard/agent-questions.md" <<'EOF'
## Questions for you (in docs/REVIEW.md)

1. **Hosting:** this repo ignores .cache/ and has the empty robots.txt the old host leaves behind. That suggests the same host as the docs site. Is the site folder ~/sites/lantern-docs?
2. **Default guide:** which one should the home page link and the old PDF URL point to: quick start or full reference?
3. **Facts that disagree between the two guides:** "40 ms median latency" vs "40 s cold start", the plugin's name in version 2.3, and two different support addresses.
4. **Release notes:** show them on the public HTML and Markdown, or keep them to the PDF and EPUB?
5. **Copy fixes:** the quick start source has a stray "(" and several hyphens standing in for dashes. Should I fix them during import?
6. **Cover image:** which photo should the home page use?
EOF
# A Claude Code reply from the terminal (0.85.1): "⏺ " at the margin, the rest indented, long lines wrapped.
cat > "$T/clipboard/claude-reply.txt" <<'EOF'
⏺ Intro sentence here.
  Before I send the stoplights to the coder, I need these three answered:

  14. Should the lights always show (A), or only while the pointer is over the
      header (B)? I recommend A.
  15. Should green float a docked panel and dock a floating one, with ⌥-click for
      full height? Yes or no?
  16. Should the switch be called "Window buttons"? Yes, or suggest a name.
EOF
# Questions the terminal wrapped flush with their numbers (0.118.2), one of
# them wrapped just after its "?" (0.121.2).
cat > "$T/clipboard/wrapped-questions.txt" <<'EOF'
⏺ Done on 15–17, and the agent-map mock is open in Chrome.

  Questions:
  18. Should the map be drawn as A, the grouped list, or B, the boxes and arrows?
  I recommend A: B gets cramped past about a dozen sessions, and there are 15 today.
  19. Should a newer Agents copy replace the saved one, so you only ever keep the
  latest map? (Yes or no.)
  20. Should /agent-map take each session's role from what's already written down (a
  project's `CLAUDE.md` › Sessions, or else its name and folder), or message every
  session to describe itself? I recommend what's written down: messaging 15 sessions
  costs tokens, interrupts them, and is slow.
  Still open:
  21. Is /agent-map the right name for the command? (Yes or no.)
EOF
python3 - "$T/clipboard/long-list.txt" <<'EOF'
import sys
lines = ["Questions from the session, to answer by number:", ""]
for n in range(1, 41):
    lines.append(f"{n}. Question {n}: should the thing in row {n} do what it says, or something else entirely?")
open(sys.argv[1], "w").write("\n".join(lines) + "\n")
EOF

# post-tasks: a draft holding tasks in brackets in its prose, as the user
# writes them, a list at the top, and a plan to make the focus (0.102.0).
S="$T/post-tasks"
mkdir -p "$S/content/posts/stew-night"
printf 'baseURL = "https://example.org/"\ntitle = "Post tasks"\n' > "$S/hugo.toml"
cat > "$S/content/posts/stew-night/index.md" <<'EOF'
---
title: "Stew night"
date: 2026-11-24
draft: true
---

<!--
DRAFT NOTES (delete before publishing)
Keep it short.
-->

Stew is the meal I make when the week has gone sideways (#todo find the old photo).

## Brown the beef

Dry it first, then brown it in batches [#todo GAP: why batches matter, in one line].

## Into the oven

Low and slow, about three hours (#todo check the time in the notebook).

## Serving

Bowls, bread, and nothing fancy.
EOF
printf -- '---\ntitle: "Bread"\ndate: 2026-09-01\n---\n\nBody.\n' > "$S/content/posts/bread.md"
mkdir -p "$S/plan"
printf '# Plan\n\n## Now\n\n- [ ] Write the stew post\n- [ ] Pick a photo\n' > "$S/plan/PLAN.md"

# post-comment-tasks: tasks kept in HTML comments in a post, which read
# without the comment's marks (0.112.4).
S="$T/post-comment-tasks"
mkdir -p "$S/content/posts/soup"
printf 'baseURL = "https://example.org/"\ntitle = "Post comment tasks"\n' > "$S/hugo.toml"
cat > "$S/content/posts/soup/index.md" <<'EOF'
---
title: "Soup"
date: 2026-11-25
draft: true
---

<!-- #todo find the soup photo -->

Leek and potato, the only soup I make without a recipe. <!-- #todo check the stock ratio --> It takes an hour.

<!--
Longer notes for later.
#todo ask about the blender -->

Serve it with bread, and the arrow --> stays in the prose.
EOF

# focus-a-block: a list and a test file whose sections, or the whole
# file, can be the focus from a heading's right-click menu (0.113.0).
B="$T/focus-a-block"
mkdir -p "$B"
git -C "$B" init -q
printf '# TODO\n\n## Before the beta\n\n- [ ] Check the Release build\n- [ ] Write the beta email\n\n## Someday\n\n- [ ] Tray popover\n' > "$B/TODO.md"
printf '# Testing\n\n## Round 2\n\n- [ ] T3. The card shows the block\n- [ ] T4. The last tick ends it\n\n## Round 1\n\n- [x] T1. Old\n- [x] T2. Older\n' > "$B/TESTING.md"
printf '# Notes\n\n### Launch #todo #focus\n\n- [ ] Typed by hand\n- [ ] Second step\n' > "$B/notes.md"
git -C "$B" add .
git -C "$B" commit -q -m "Start the blocks"

# post-edits: a draft that save.sh rewrites in place, as Obsidian saves,
# so its row and expanded intro follow the file (0.102.2).
S="$T/post-edits"
mkdir -p "$S/content/posts"
printf 'baseURL = "https://example.org/"\ntitle = "Post edits"\n' > "$S/hugo.toml"
cat > "$S/content/posts/soup.md" <<'EOF'
---
title: "Soup, first try"
date: 2026-10-01
draft: true
working_on: "Rough outline"
---

The first intro, before the edit.

## Stock

Start with bones (#todo weigh the bones).
EOF
cat > "$S/save.sh" <<'EOF'
#!/bin/bash
# Rewrites soup.md in place (same file, not a new one), as Obsidian saves.
cd "$(dirname "$0")"
cat > content/posts/soup.md <<'POST'
---
title: "Soup, second try"
date: 2026-10-20
draft: true
working_on: "Needs photos"
---

A new intro, after the edit.

## Stock

Start with bones (#todo weigh the bones).

## Simmer

Two hours at least (#todo time the simmer).
POST
EOF
chmod +x "$S/save.sh"

# post-title-focus: a draft whose title carries #focus, which makes the post
# the focus, and one with focus in its tags, which doesn't (0.103.0).
S="$T/post-title-focus"
mkdir -p "$S/content/posts" "$S/layouts"
printf 'baseURL = "https://example.org/"\ntitle = "Title focus"\n' > "$S/hugo.toml"
# Layouts, so Preview on Tasks has pages to open (0.105.0).
printf '<!doctype html><title>{{ .Site.Title }}</title><h1>{{ .Site.Title }}</h1>{{ range .Site.RegularPages }}<p><a href="{{ .RelPermalink }}">{{ .Title }}</a></p>{{ end }}\n' > "$S/layouts/home.html"
printf '<!doctype html><title>{{ .Title }}</title><h1>{{ .Title }}</h1>{{ .Content }}\n' > "$S/layouts/single.html"
printf '<!doctype html><title>{{ .Title }}</title><h1>{{ .Title }}</h1>{{ range .Pages }}<p><a href="{{ .RelPermalink }}">{{ .Title }}</a></p>{{ end }}\n' > "$S/layouts/list.html"
cat > "$S/content/posts/sidebars-revisited.md" <<'EOF'
---
title: "Sidebars, revisited #focus"
date: 2026-10-20
draft: true
---

Every app grows a sidebar (#todo find the old screenshot).

## Why now

The panel finally earns its edge [#todo GAP: one line on the dock].
EOF
cat > "$S/content/posts/tagged.md" <<'EOF'
---
title: "Tagged, not focused"
date: 2026-10-19
draft: true
tags: [focus]
---

Only the title counts (#todo check this stays a plain draft).
EOF

# focus-no-tasks and focus-bare-line: a post's focus lasts until it's
# published or removed (0.107.0, question 42). One draft's title has #focus
# and its only task is done; the other is focused by a bare #focus line,
# with tasks open.
S="$T/focus-no-tasks"
mkdir -p "$S/content/posts"
printf 'baseURL = "https://example.org/"\ntitle = "Focus, no tasks"\n' > "$S/hugo.toml"
cat > "$S/content/posts/manifesto.md" <<'EOF'
---
title: "Manifesto and what I'm still unsure of #focus"
date: 2026-10-21
draft: true
---

- [x] Find the opening quote

The writing is done; it only needs publishing.
EOF
S="$T/focus-bare-line"
mkdir -p "$S/content/posts"
printf 'baseURL = "https://example.org/"\ntitle = "Focus, bare line"\n' > "$S/hugo.toml"
cat > "$S/content/posts/field-notes.md" <<'EOF'
---
title: "Field notes"
date: 2026-10-22
draft: true
---

#focus

- [ ] Add the map
- [ ] Trim the ending
EOF

# focus-a-group: a project to focus as a whole, and a plan whose second
# phase can be the focus beside the current one (0.115.0, questions 76-80).
S="$T/focus-a-group"
mkdir -p "$S"
cat > "$S/TODO.md" <<'EOF'
# To do

- [ ] Ship the beta #p1
- [ ] Write the release note
EOF
cat > "$S/notes.md" <<'EOF'
# Notes

- [ ] Ask about the icon #todo
EOF
cat > "$S/PLAN.md" <<'EOF'
# Plan

## Build

- [x] Sketch it
- [ ] Wire it up

## Beta

- [ ] Notarize
- [ ] The appcast
EOF
git -C "$S" init -q && git -C "$S" add -A && git -C "$S" commit -qm "Start"

# tag-levels: a file's and a heading's tags reach the items under them
# (0.116.0, questions 90-92, 111, 112).
S="$T/tag-levels"
mkdir -p "$S"
cat > "$S/TODO.md" <<'EOF'
# TODO

## Now #p1

- [ ] Ship the beta

## Someday #snooze

- [ ] Tray popover
- [ ] Widgets
EOF
cat > "$S/ideas.md" <<'EOF'
# Ideas #snooze

- [ ] Later #todo
EOF
cat > "$S/notes.md" <<'EOF'
# Notes

#focus-a-group #p2

- Call the bank #todo
- Urgent #todo #p0
EOF
cat > "$S/inbox.md" <<'EOF'
#todo

- [ ] Boxed
- Plain bullet
TODO: call the plumber
- TODO fix the gate

Some prose about TODO lists.
EOF
cat > "$S/groceries.md" <<'EOF'
# Groceries #todo

- [ ] Milk
- Bread
TODO: eggs
#todo call the baker

## Party #todo

- Cake
- [ ] Candles
EOF
# A heading's project tag covers its section (0.120.0, T115).
cat > "$S/sections.md" <<'EOF'
# Sections

## For the group #focus-a-group

- Write the group's docs #todo
- A plain bullet

### Deeper

- Take the screenshots #todo

## Mine

- Tidy my own notes #todo
EOF
git -C "$S" init -q && git -C "$S" add -A && git -C "$S" commit -qm "Start"

# offer-file: a task's focus and a file focused by a bare #focus line in
# one project, so ticking the task offers the file, which reads as its
# card does (0.107.4). A fenced example of that line, as the help page
# has, is never a focus.
mkdir -p "$T/offer-file"
git -C "$T/offer-file" init -q
printf '# Offer\n\n- [ ] Tick me first #todo #focus\n' > "$T/offer-file/TODO.md"
cat > "$T/offer-file/notes.md" <<'EOF'
# Notes

#focus

- [ ] Sort the receipts #todo
- [ ] File the warranty #todo
EOF
cat > "$T/offer-file/example.md" <<'EOF'
# An example, not a focus

```
---
title: "Proofing in the cold"
draft: true
---
#focus

The fridge slows everything down.
```
EOF

# file-focus-ends: a file focused by a bare #focus line with one task
# left, beside a queued task focus (file-focus-next) and alone
# (file-focus-last), so ticking that task moves the card on, or back to
# the ask, with no offer (0.166.9, question 183, T240).
for name in file-focus-next file-focus-last; do
  mkdir -p "$T/$name"
  git -C "$T/$name" init -q
  printf '# Notes\n\n#focus\n\n- [ ] Last task in the file #todo\n' > "$T/$name/notes.md"
done
printf '# Next\n\n- [ ] Up next #todo #focus\n- [ ] A plain task #todo\n' > "$T/file-focus-next/TODO.md"
printf '# Last\n\n- [ ] A plain task #todo\n' > "$T/file-focus-last/TODO.md"

# tags-in-place: tags at the start, middle and end of lines, in brackets
# and backticks, a long row to clamp, and a tagged heading (0.106.0).
mkdir -p "$T/tags-in-place"
git -C "$T/tags-in-place" init -q
cat > "$T/tags-in-place/TODO.md" <<'EOF'
# Tags in place

- [ ] Ship the #docs pass before Friday #todo
- [ ] A long task that runs well past two lines, so the clamp shows where a #design chip in the middle sits once it's cut, and one more #later near the end of it all #todo
- [ ] Written with `#notatag` in backticks #todo

### Tagged heading #todo #writing

- [ ] Under the heading, no tags of its own
- [ ] Under the heading, with its own #p2
EOF
# Tagged lines in prose, read as tasks wherever the tag sits.
cat > "$T/tags-in-place/notes.md" <<'EOF'
# Notes

#todo Start-of-line task, its tag first

It's a .plan file (#todo link history). Around that time I kept a log.

A note with a [#todo GAP: one line here] bracket and #p1 mid-sentence.

Ask about #later, then a comma and a (#p2) in brackets. #todo
EOF

# motion: a project whose TODO.md change.sh edits from outside the app, so
# rows arrive and leave with a file change, and an idea to make a task (0.101.0).
mkdir -p "$T/motion"
cat > "$T/motion/TODO.md" <<'EOF'
# Motion

- [ ] Sand the kitchen shelf #todo
- [ ] Oil the shelf once it's dry #todo
- [ ] Hang the shelf #todo
- A pegboard for the tools #idea
EOF
cat > "$T/motion/change.sh" <<'EOF'
#!/bin/bash
# Takes "Oil the shelf" out and adds two tasks, as an editor saving would.
cd "$(dirname "$0")"
python3 - <<'PY'
lines = open("TODO.md").read().splitlines()
out = []
for line in lines:
    if "Oil the shelf" in line:
        continue
    out.append(line)
    if line.startswith("- [ ] Hang the shelf"):
        out += ["- [ ] Buy wall anchors #todo", "- [ ] Find the stud finder #todo"]
open("TODO.md", "w").write("\n".join(out) + "\n")
PY
EOF
chmod +x "$T/motion/change.sh"

# preview-empty-theme and preview-empty-folder (0.147.0, T178): sites whose
# theme folder is empty and whose home page needs a partial from it, so ▶
# fails. The first's folder is a git submodule, never fetched (its URL goes
# nowhere, and the app never runs the command); the second's is a plain folder.
for name in preview-empty-theme preview-empty-folder; do
  S="$T/$name"
  mkdir -p "$S/config/_default" "$S/content/posts" "$S/layouts" "$S/themes/sc-test-theme"
  printf 'theme = ["sc-test-theme"]\nbaseURL = "https://example.org/"\ntitle = "%s"\n' "$name" > "$S/config/_default/hugo.toml"
  printf '<!doctype html>{{ partial "from-theme.html" . }}\n' > "$S/layouts/home.html"
  printf -- '---\ntitle: "A post"\ndate: 2026-10-20\n---\n\nBody.\n' > "$S/content/posts/a-post.md"
  git -C "$S" init -q
done
printf '[submodule "themes/sc-test-theme"]\n\tpath = themes/sc-test-theme\n\turl = https://example.invalid/sc-test-theme.git\n' > "$T/preview-empty-theme/.gitmodules"

# preview-removed-field and old-hugo-shell.sh (0.148.0, T182): seven pages
# with a front matter field Hugo removed, and a login shell that finds a
# stand-in hugo saying so, since the installed Hugo may not fail on it:
# tools/debug.sh -- --login-shell ~/projects/test/old-hugo-shell.sh
S="$T/preview-removed-field"
mkdir -p "$S/content/posts/more"
printf 'baseURL = "https://example.org/"\ntitle = "Removed field"\n' > "$S/hugo.toml"
for n in one two three four five six; do
  printf -- '---\ntitle: "Page %s"\nkind: page\ndate: 2026-10-20\n---\n\nBody.\n' "$n" > "$S/content/posts/$n.md"
done
printf -- "+++\ntitle = 'Page seven'\nkind = 'page'\ndate = 2026-10-20\n+++\n\nBody.\n" > "$S/content/posts/more/seven.md"
printf -- '---\ntitle: "In its body"\ndate: 2026-10-20\n---\n\nkind: only in the body.\n' > "$S/content/posts/body-only.md"
printf -- '---\ntitle: "In params"\ndate: 2026-10-20\nparams:\n  kind: page\n---\n\nBody.\n' > "$S/content/posts/in-params.md"
git -C "$S" init -q
mkdir -p "$T/old-hugo"
cat > "$T/old-hugo/hugo" <<'EOF'
#!/bin/sh
echo "hugo v0.163.0+extended+withdeploy darwin/arm64 BuildDate=2026-06-08T14:13:03Z VendorInfo=Homebrew"
[ "$1" = version ] && exit 0
echo "ERROR deprecated: kind in front matter was deprecated in Hugo v0.144.0 and subsequently removed." >&2
echo "ERROR error building site: logged 1 error(s)" >&2
exit 1
EOF
chmod +x "$T/old-hugo/hugo"
cat > "$T/old-hugo-shell.sh" <<EOF
#!/bin/sh
echo "$T/old-hugo:/usr/bin:/bin"
echo "$T/old-hugo/hugo"
EOF
chmod +x "$T/old-hugo-shell.sh"

# preview-bad-config (0.147.0, T178): a config Hugo can't read, so ▶ and
# hugo new both fail, though Hugo prints its usage after the error.
S="$T/preview-bad-config"
mkdir -p "$S/content/posts"
printf 'baseURL = "x\n' > "$S/hugo.toml"
printf -- '---\ntitle: "A post"\ndate: 2026-10-20\n---\n\nBody.\n' > "$S/content/posts/a-post.md"

# no-hugo-shell.sh (0.146.2, T177): a login shell without hugo, for Preview's
# log: tools/debug.sh -- --login-shell ~/projects/test/no-hugo-shell.sh
cat > "$T/no-hugo-shell.sh" <<'EOF'
#!/bin/sh
echo "A profile that prints a greeting"
echo "A profile that complains" >&2
echo "/usr/bin:/bin"
EOF
chmod +x "$T/no-hugo-shell.sh"

# squash-phase (0.145.0, T172): a finished phase with an earlier squash
# and nested notes, and one a tick away from done, for Squash Phase.
R="$T/squash-phase"
mkdir -p "$R"
printf '# Squash phase\n\nA playtest case for Squash Phase.\n' > "$R/README.md"
cat > "$R/PLAN.md" <<'EOF'
# Plan

## Phase 1 · Sketch

What we drew first.

- [x] Done (squashed): the first sketches; a name
- [x] Rough out the panel: three tabs, one list
    - [x] Try it on paper
    Notes from the paper pass.
- [x] Pick the colours

## Phase 2 · Build

Built in small steps.

- [x] Make the first pass
- [x] Wire up the second pass: lists and cards
- [x] Check it against the sketch
- [ ] Tidy the last screen

## Phase 3 · Ship

- [ ] Write the notes
- [ ] Tell someone
EOF
git -C "$R" init -q
git -C "$R" add README.md PLAN.md
git -C "$R" commit -q -m "Start the plan"

# edit-card (0.145.0, T173): every in-place write in the one card: Add Task
# with sections, New Round with a pass and a failure, Add as Item and Save
# as Reference from Clipboard. edit-card-no-todo has no TODO.md, for the ask.
R="$T/edit-card"
mkdir -p "$R"
printf '# Edit card\n\nA playtest case for the edit card.\n' > "$R/README.md"
cat > "$R/TODO.md" <<'EOF'
# To do

- [ ] Something at the top

## Errands

- [ ] Buy stamps

## Writing

- [ ] Draft the intro
EOF
cat > "$R/TESTING.md" <<'EOF'
# Hand tests

- [x] T1. The list opens (0.1.0).
    Result: Works.
- [ ] T2. The card closes on Esc (0.1.0). #fail
    Result: Stayed open.
- [ ] T3. The menu lines up (0.1.0).
    Result:
EOF
printf '# Changelog\n\n## 0.2.0 — 2026-10-30\n\n### Added\n\n- The card.\n' > "$R/CHANGELOG.md"
git -C "$R" init -q
git -C "$R" add README.md TODO.md TESTING.md CHANGELOG.md
git -C "$R" commit -q -m "Start"
R="$T/edit-card-no-todo"
mkdir -p "$R"
printf '# No TODO.md here\n\n- [ ] Read this first #todo\n' > "$R/README.md"
git -C "$R" init -q
git -C "$R" add README.md
git -C "$R" commit -q -m "Start"

# blogs: plain Markdown blogs (0.156.0). news/ dates its posts by date:, with
# each kind of draft; journal/ by file name, two in year folders; daily/'s
# names are only dates, so it isn't offered.
B="$T/blogs"
mkdir -p "$B/news" "$B/journal/2025" "$B/journal/2026" "$B/daily"
printf -- '---\ntitle: Why stew\ndate: 2026-10-01\n---\n\nA pot on the stove all afternoon.\n' > "$B/news/why-stew.md"
printf -- '---\ntitle: Links for October\ndate: 2026-10-20\nworking_on: two more to add\n---\n\n- A bread site\n' > "$B/news/links.md"
printf -- '---\ntitle: Upcoming\ndate: 2026-11-01\npublished: false\n---\n\nNot yet.\n' > "$B/news/upcoming.md"
printf -- '# Sketch #draft\n\nIdeas for a post.\n' > "$B/news/sketch.md"
printf -- '---\ntitle: The first post\ndate: 2025-12-24\ndraft: true\n---\n\nHello.\n' > "$B/news/first.md"
printf -- '# News\n\nWhat this folder is.\n' > "$B/news/README.md"
printf -- 'Plain text, no front matter.\n' > "$B/journal/2025/2025-06-01-first-loaf.md"
printf -- '# Rye, again\n\nSecond try.\n' > "$B/journal/2026/2026-02-14-rye-again.md"
printf -- '---\ntitle: Today\n---\n\nToday.\n' > "$B/journal/2026-11-05-today.md"
for d in 01 02 03; do printf -- '- Fed the starter\n' > "$B/daily/2026-11-$d.md"; done

# Preview on every site's group (0.163.4, T229): a site with no posts, one
# to hide on Posts, a repo with one site in docs/ and a repo with two. Each
# has a PLAN.md task, so its group shows on Tasks › All tasks.
tiny_site() {
  mkdir -p "$1/layouts"
  printf 'baseURL = "https://example.org/"\ntitle = "%s"\n' "$2" > "$1/hugo.toml"
  printf '<!doctype html><title>{{ .Site.Title }}</title><h1>{{ .Site.Title }}</h1>{{ range .Site.RegularPages }}<p>{{ .Title }}</p>{{ end }}\n' > "$1/layouts/home.html"
  printf '<!doctype html><title>{{ .Title }}</title><h1>{{ .Title }}</h1>{{ .Content }}\n' > "$1/layouts/single.html"
  printf '<!doctype html><title>{{ .Title }}</title><h1>{{ .Title }}</h1>\n' > "$1/layouts/list.html"
}
tiny_post() {
  mkdir -p "$1/content/posts"
  printf -- '---\ntitle: "A post"\ndate: 2026-11-01\n---\n\nBody.\n' > "$1/content/posts/a-post.md"
}
S="$T/preview-no-posts"
tiny_site "$S" "No posts yet"
printf '# Plan\n\n## Phase 1\n\n- [ ] Pick the theme colours\n' > "$S/PLAN.md"
git -C "$S" init -q
S="$T/preview-hidden"
tiny_site "$S" "Hidden site"
tiny_post "$S"
printf '# Plan\n\n## Phase 1\n\n- [ ] Check the header\n' > "$S/PLAN.md"
git -C "$S" init -q
R="$T/preview-nested-one"
mkdir -p "$R"
printf '# Repo with one docs site\n' > "$R/README.md"
printf '# Plan\n\n## Phase 1\n\n- [ ] Review the docs site\n' > "$R/PLAN.md"
tiny_site "$R/docs" "Nested docs"
tiny_post "$R/docs"
git -C "$R" init -q
R="$T/preview-nested-two"
mkdir -p "$R"
printf '# Repo with two sites\n' > "$R/README.md"
printf '# Plan\n\n## Phase 1\n\n- [ ] Pick which site stays\n' > "$R/PLAN.md"
tiny_site "$R/docs" "Docs one"
tiny_site "$R/site" "Docs two"
tiny_post "$R/docs"
tiny_post "$R/site"
git -C "$R" init -q

cat > "$T/README.md" <<EOF
$MARK

Each folder is one case. Check them after each \`/debug\`. \`/reset-tests\` (tools/test-folder.sh in the Space Command repo) rebuilds this folder as first written; the old one goes to the Trash.

- \`test-project/\`: a \`PLAN.md\` and nothing else, so no project signal. Expect a "Treat as project?" card under Today › Projects (0.54.0). It also holds \`warped-claude/\`, a symlink, for Settings › Folders' Follow (0.51.0).
- \`chapters/\`: three numbered chapters, no \`PLAN.md\`. Expect "chapters looks like a project", for its numbered chapters (0.54.0).
- \`repo-with-docs-site/\`: a git repo with a Hugo site in \`docs/\`. Expect the repo as a project with one \`#sctest\` task. The site isn't a project: with "Treat microsites as projects" off, it gets a suggestion; on, it gets its own scope (0.52.0).
- \`site-with-theme/\` (0.62.0): a Hugo site with a real microsite in \`docs/\`, and a theme, \`themes/fish/\`, holding \`exampleSite/\` and \`tests/sites/x/\`. Turn on Settings › Folders › Treat microsites as projects. Expect \`site-with-theme/docs\` in the Tasks scope menu, indented under site-with-theme, and neither fixture there. Expect both fixtures in Settings › Advanced › Hidden, as "A test site, not a project", and both on Posts › Show Posts as before. Remove \`exampleSite\` from Settings › Folders › Sites not treated like projects: expect it in the scope menu. Add it back afterwards. On Posts, expect the site menu to indent \`site-with-theme/docs\` under site-with-theme too (0.63.0).
- Plain Markdown blogs (0.156.0), in \`blogs/\`: on Posts › All, expect "journal looks like a blog" and "news looks like a blog", and nothing for \`daily/\`. Then follow T193.
- Stop Treating as Project (0.63.0): in Settings › Advanced › Hidden, click Treat as Project on \`site-with-theme/…/exampleSite\`. Expect it in the Tasks scope menu. Press ⌘Z: expect it back in Hidden. Treat it as a project again, then right-click its name in its scope: expect Stop Treating as Project, which puts it back in Hidden. Its ⓘ offers the same under Project. \`test-project/\`'s \`PLAN.md\` card's Treat as Project works the same way: stopping brings the card back.
- \`repo-with-plan/\`: a git repo with no LICENSE, a README reviewed 2026-08-01 and 4 commits since, and a 3-phase \`PLAN.md\` (Sketch done, Build current). Expect the Plan section with "✓ 1 phase done" at its top (Sketch, folded since 0.68.0), then Build with its 2 open tasks under it and Ship dimmed (0.55.0), and the bars lined up (0.57.1). Expect health rows: README drift with Mark Reviewed, and "No LICENSE" with Ignore and Add Task (0.53.0). Expect a "Tagged \`#repo-with-plan\`" section holding the task from \`notes/loose.md\` (0.55.0).
- \`project-next/\` and \`project-next-empty/\` (0.149.0, T183): Today with a project picked, with more tasks than it lists, and with nothing to list. Steps and what to record are in TESTING-STEPS.md › T183. \`git -C ~/projects/test/project-next checkout .\` to start over.
- \`squash-phase/\` (0.145.0, T172): Squash Phase. Steps and what to record are in TESTING-STEPS.md › T172. \`git -C ~/projects/test/squash-phase checkout .\` to start over.
- \`edit-card/\` and \`edit-card-no-todo/\` (0.145.0, T173): the edit card, for Add Task, New post (in \`hugo-site/\`), Add as Item, Save as Reference and New Round. Steps and what to record are in TESTING-STEPS.md › T173. \`git -C ~/projects/test/edit-card checkout .\` to start over.
- \`hugo-site/\`: a Hugo site, with one published post and one draft whose front-matter has \`status: Needs photos\` and no \`working_on\`. In Posts › hugo-site › ⓘ, set Draft note to \`status\`, then press Return. Expect the draft to show "Needs photos" in place of its date (0.56.0). Click "A published post": expect Edit, Preview, then View on site, which opens https://example.org/posts/published/. "A renamed post" opens https://example.org/posts/a-new-name/, from its \`slug:\`. "A post not built yet" has no page in \`public/\`, so it shows Edit and Preview only (0.59.0, 0.91.0).
- \`today-filters/\` (0.136.0, T147): Today's filter bar. Steps and what to record are in TESTING-STEPS.md › T147.
- \`failed-tests/\` (0.135.0, T146): Focus the failed tests. Steps and what to record are in TESTING-STEPS.md › T146. \`git -C ~/projects/test/failed-tests checkout .\` to start over.
- \`writing-vault/\` and \`writing-repo/\` (0.133.0): pick writing-vault, then open Posts. Under Drafts: "Chapter 4 · Starters" with "the rye section" under it, and "Kitchen log" (its \`#draft\` heading). Then the other notes under the year each last changed: "Hydration table" and "Flour notes" (named by its file), and "Old notes" under 2025. TODO.md isn't listed. Click a note: it opens in your editor. Right-click one: Open, Open With, Show in Finder, then Copy. Pick writing-repo: README.md, docs/guide.md and docs/design/panel.md, in code type; CHANGELOG.md, PLAN.md and notes.md aren't listed. Pick All: both show, a vault with up to three notes and More. Click the filter bar's page icon (Docs): only notes and docs that aren't drafts; the ring (Drafts): the vault's drafts beside the sites' drafts. The bar's icons have no names.
- \`live-drafts/\`: a Hugo site with two drafts. On Posts › live-drafts, both are under Drafts. "Test kitchen stew" is built in \`public/\`: expect its ring to hold an Oak half dot in its lower half; "Unbuilt soup" has the plain hollow ring. Click "Test kitchen stew": its date line starts with "live" in Oak ("live · recipes · …"), and the buttons are Focus, Edit, Preview, Publish, as for any draft. Click its title: the detail's card reads "Live draft · …", and State too. With the panel open, delete \`public/recipes/test-kitchen-stew/\`: within a second its ring is plain and "live" is gone. Put it back (⌘Z in Finder): the half dot returns (0.117.0, 0.117.1).
- Group names (0.59.0, 0.170.4): in Tasks › All tasks, hover repo-with-plan's group name. Expect an underline; a click opens repo-with-plan's page on Today. Right-click the group line: expect Go to Project, which does the same, then Squash Done when it has finished rows. In repo-with-plan's own scope, the name isn't a link and Go to Project is gone.
- App mode (0.61.0): with Settings › General › Show in Dock and app switcher on, Space Command is in the Dock and ⌘-Tab. Hide the panel, then ⌘-Tab to Space Command: expect the panel to slide in. Cover it with another app's window, then click the Dock icon: expect it in front. Click into the panel and type in search: expect Space Command's menus in the menu bar (Space Command, Edit, View, Window, Help). Expect ⌘1–⌘3 to switch tabs and ⌥⌘1 and ⌥⌘2 to pick the scope menu's first two options, shown there. Expect the ⋮ and a right-click on the menu bar mark to open their menus and stay open. Press ⌘W: expect the panel to hide and the app you came from to take the keyboard. Turn the setting off: expect the Dock icon to go at once, and the panel to open without taking the menu bar.
- \`search/\` (0.64.0): in Tasks › All tasks, press ⌘F and type \`marmalade\`. Expect all four tasks, the finished one struck through and the snoozed one dimmed, each with "marmalade" marked in Sage, and the long one starting with "…" a few words before its match. Expect no progress line, and "No matching tasks." for \`zzz\`. Then the keyboard: with \`marmalade\` typed, press ↓. Expect the first row selected; press 2 and expect \`#p2\` on it, not a "2" in the field. Click another row, then press F: expect it to become the focus. Press Esc: expect the field to take the keyboard, with the query kept. Press Esc again: expect search to close. Open it again, click a row, then press ⌘F: expect the field back. Press 2 again on the first task to put back \`#p1\`.
- \`focus-queue/\` (0.65.0): in its scope, expect the card on "Front of the queue" with "1 of 2". Click "Plain task one", then Focus: expect Focus Now · Cancel · Focus Next under it and no explainer. Press Return: expect "1 of 3", the card unchanged, and only that line gaining \`#focus\`. Press ⌘Z: expect "1 of 2" again. Click "Plain task two", Focus, then Focus Now: expect it on the card, and tick it off: expect the offer to name "Front of the queue". Press F on a row and then Esc: expect the choice to go with nothing written. Afterwards, \`git -C ~/projects/test/focus-queue diff\` should show only \`#focus\` added, never removed.
- \`bugs-grouped/\` (0.118.1): BUGS.md groups its open bugs under "### Search" and "### To fix". Its scope lists three open bugs, one per checkbox, under Search and To fix, and the Fixed line as done. Tick "Search is slow a keystroke": only its box changes, and the Search section stays under Open. Right-click the Search heading › Focus Section: "### Search \`#focus\`", in place. \`git -C ~/projects/test/bugs-grouped diff\` shows only those two lines.
- \`snooze-dates/\` (0.171.0, T259–T262): dated snoozes, written relative to the reset: tomorrow, in five days, in three weeks, this morning (woken), three days ago (spent), two with no date, and a Packaging heading snoozed for a week. Steps in TESTING-STEPS.md › T259–T262.
- \`testing-guide/\` (0.170.4, T253–T255): its TESTING.md is a guide, cargo commands under \`##\` headings. Show › Tests lists nothing for it. Its page on Today and its Tasks view both count 2 open tasks. Steps in TESTING-STEPS.md › T253–T255.
- \`editors/\` (0.118.1, T113): obsidian.md, vscode.md and ia-writer.md, three tasks each, for ticking in the panel while that editor has the file open. Steps and what to record are in TESTING-STEPS.md › T113.
- Copy (0.126.0): in \`focus-heading/\`, right-click "Ship the heading test" and pick Copy (after Open, Open With and Show in Finder): the Clipboard tab files a copy under focus-heading reading "Ship the heading test", with no box or tags. Right-click the Goals heading and pick Copy: "Goals", a blank line, then "- Ship the heading test" and "- Then the next goal". Right-click the project's name: Copy gives its name and its open items. Right-click the focus card: Copy is there too.
- \`long-focus/\` (0.125.1): in its scope, the card shows two lines and "…". Click it: it opens, stops at about half the panel's height, and the text fades at its foot. The border, the box and the source line under the text all show. Scroll over the card: its text scrolls, not the list, and the fade goes at the end. Click again or press Esc: it folds back to two lines.
- \`peek-queue/\` (0.118.0): in its scope, the card reads "First up" with ‹ 1 of 4 ›, ‹ faint. Press ›: "Second in line", "2 of 4", a dashed edge, no glow, Dim text, and its row tinted in the list, with Skip · Focus Now at the card's foot. ⌥→ goes on to 3; ⌥← back; Esc returns to "First up". Peek at 2 and click Skip: the card is back on "First up", and stepping shows the order First, Third, Fourth, Second, with "Skipped today" beside FOCUS on Second's card. Peek at Fourth, click Focus Now: it's the front, "First up" right behind it. Right-click the card: Skip leads the menu. Close the panel while peeking and reopen: back at the front. Peek at 3 and tick its box: it's done in TODO.md, no offer appears, and the card stays at 3. \`git -C ~/projects/test/peek-queue diff\` shows only that tick.
- Completion pause (0.65.3): in focus-queue's scope, tick the card's box. Expect the card to show it finished (box filled, struck through) for about half a second, then fade, and the item to fade in as a struck-through row in the list while the card offers the next focus. In \`repo-with-plan/\`, tick a row: it stays in place, struck through, with no fade, since it doesn't move. Press ⌘Z after the first tick: expect the row to show open again for a moment, then fade out and back onto the card. With Reduce Motion on (System Settings › Accessibility › Display), expect the same pause and fades.
- Queued focus rows (0.65.1): in Tasks › Today, expect "Front of the queue" on the card (or another project's focus) and "Waiting behind it" as a row in focus-queue's group, with its \`#focus\` chip, though its file is older than two days. Only the item on the card is left out of the list.
- Dragging the panel (0.65.1): drag the panel by its header into the middle of the screen and let go. Expect it to stay there, at its size. Click Finder, then another app, then the desktop: expect it not to move. Drag it to within about 40 pt of the left edge and let go: expect it to snap there and dock, full height. Drag it to the middle again, then hide it (⌘W) and show it: expect it docked to the left edge. Drag it back near the right edge to dock it where it was.
- \`tasks-list/\` (0.66.0, 0.67.0): in its scope, expect the card on "The only item in Deferred", and the same item as a row under "Deferred", first in the list, with its \`#focus\` chip. Tick the row: expect the card to pause, show it finished, and offer the next focus once, as ticking the card does. Wiki links: "Read sc-wiki-note before starting", with sc-wiki-note underlined like a Markdown link; clicking it opens \`notes/sc-wiki-note.md\` in your Markdown editor. "Check sc-wiki-note › Tools and the alias" has two links. "sc-twin" and "sc-nowhere" show without brackets, as plain text, and a click on them acts as a click on the row. The embed is gone, with one space where it was. Afterwards, \`git -C ~/projects/test/tasks-list diff\` should show only the lines you ticked.
- Focus card header (0.66.0): in tasks-list's scope, click "FOCUS" on the card: expect it to unfold and show where the item lives, as a click on its text does; click again to fold. The box still ticks it. Try it as a first click with another app in front, in menu bar mode and in app mode. After finishing a focus, a click anywhere on the offer card but its two buttons unfolds it.
- Squash done items (0.66.0, renamed in 0.110.1, moved in 0.114.0): Settings › General › Squash › Squash done items is After 5 minutes, the default. In tasks-list's scope, tick "Tick me to watch me clear": expect it to stay struck through for about five minutes, with the panel open, then fade out. ⌘F finds it afterwards.
- \`notes/\`: loose notes that tag other cases, and \`fenced.md\`, whose only checkbox is in a fence.
- \`clipboard/unwrap.txt\`: copy the whole file, then pick Reflow in the Clipboard tab. Expect three paragraphs, each on one line, none starting with spaces (0.56.1).
- Clipboard, squashing (0.114.0): set Settings › General › Squash › Squash clipboard copies to After 5 minutes. Copy three lines of any file, one at a time, then all of \`clipboard/questions.txt\`, and open the first line's tile. Wait five minutes with the panel open: the second and third lines go; the opened tile, the questions (unanswered) and the newest copy stay. Close the opened tile: within a second it goes too. Then ⋮ › Squash Clipboard Copies: the list empties, and ⌘V still pastes the last copy. ⌘Z brings the list back, and it stays until the panel closes. Set Squash clipboard copies back to The next day.
- Clipboard, trash (0.81.0): copy anything, then hover its tile on the Clipboard tab: a trash glyph shows at its top right, and goes when the pointer leaves. Open the tile: it stays. Click it: the copy goes at once. ⌘Z brings it back. Right-click › Remove still works.
- Clipboard, Q&A (0.81.0): copy all of \`clipboard/questions.txt\` and open its tile. Q&A is on: the marker line is the caption, "Still open:" a quiet heading, and the other chips are gone. 1 has Yes · No, 2 has A · B with B already picked, its Sage outline kept (the recommendation, 0.81.2), 3 has A · B · C, and 4 and 5 have only a field. Copy Answers is on, for 2's default. Pick Yes on 1, leave 2 alone, type "maybe Q&A is fine" in 4's field, then Copy Answers: it reads Copied, and no new tile appears. Paste in a note: "1. yes", "2. B", "4. maybe Q&A is fine". Click B on 2 to clear it: it drops from what Copy Answers writes. Click the Q&A chip: the usual chips and preview come back; on again, the answers are still there. Switch tabs and back, and close and reopen the panel: still there. Copy \`clipboard/long-list.txt\`: its tile offers Q&A, off.
- Clipboard, questions dot (0.83.0): with the panel on Tasks, copy all of \`clipboard/questions.txt\`. The Clipboard tab's icon gets a small Terracotta dot, and on that tab the copy's line reads "just now", the dot, then "Questions". Open the tile: both dots go. Copy \`clipboard/long-list.txt\` (numbered questions, no marker): no dot. Copy questions.txt again with Quiet Mode on: no dots; turn Quiet Mode off and they're back until you open it.
- Clipboard, Q&A note (0.83.0, 0.83.2): on questions.txt's tile, each question with chips ends its line with a pencil (0.83.2); 4 and 5 have the Answer field alone. Click 1's pencil: a Note field opens beside the chips, with the keyboard. Type "soon" and press Return: it folds back to a filled pencil, whose tooltip reads "soon". Narrow the panel and open it again: the field drops below the chips when they leave little room.
- Clipboard, Q&A from elsewhere (0.84.0): copy all of \`clipboard/terminal-questions.txt\` and open its tile. It offers Q&A (off): turn it on. 107 has A · B with A picked, 108 Yes · No with Yes picked, each question in one piece though its lines wrapped. Copy all of \`clipboard/agent-questions.md\`, open it and turn Q&A on: "Questions for you (in docs/REVIEW.md)" heads the card with no number signs, the labels read without asterisks, 1 and 5 have Yes · No, 2 has "Technical leadership" · "Engineering management", and 3, 4 and 6 have only an Answer field. Pick Technical leadership and Copy Answers: it reads "2. Technical leadership".
- Clipboard, a Claude Code reply (0.85.1): copy all of \`clipboard/claude-reply.txt\` and open its tile, then turn Q&A on. Expect "Intro sentence here." and "Before I send…" as headings, the tile starting at "Before I send" so the intro shows once, 14 with A · B (A picked), and 15 and 16 with Yes · No. Then copy a real reply with numbered questions from a Claude Code session in the terminal: it reads the same way.
- Clipboard, wrapped questions (0.121.2): copy all of \`clipboard/wrapped-questions.txt\` and turn Q&A on. 18, 19, 20 and 21 each read whole: 18 ends "…and there are 15 today." with A · B (A picked), 19 ends "(Yes or no.)", and 20 ends "…and is slow.". "Still open:" is the only heading under the questions.
- Clipboard, long copies (0.67.0): copy all of \`clipboard/long-list.txt\` and open it on the Clipboard tab. The row shows two lines; the opened preview shows all 40 questions, scrolling in its own box past about half the panel's height. A click on it shows the original, scrolling the same way. Plain copies show in SF Mono, in the row and the preview; copy a paragraph from a web page and expect it in the body font while it's shown rich.
- Clipboard, the tab's note (0.67.0, reworded 0.68.1): under the list, expect "Text copied to the clipboard shows here while the panel is open." With no copies (⋮ › Squash Clipboard Copies, or a fresh launch), the empty state reads "Text copied to the clipboard shows here, on any tab, while the panel is open." In a project scope with no copies: "…while this project is in view shows here. Copies made while the panel is closed aren't kept."
- Clipboard, a terminal list (0.67.0): copy \`clipboard/terminal-list.txt\`. Expect Reflow suggested, and the result: three numbered items, each on one line, at the margin (Reflow takes out the indent they share), the nested note joined and still nested under item 2. Unindent is offered beside it.
- Clipboard, Unindent (0.67.0): copy \`clipboard/mid-line.txt\`. Expect Reflow and "Unindent ↳" both on. Turn Reflow off to see Unindent alone: every line at the margin but the nested item, still two in. Click Unindent: "Flush", the nested item at the margin too. Click: "Unindent", which takes out nothing here, since the first line is at the margin. Click: off.
- Clipboard names and the Format chip (0.79.0): copy all of \`clipboard/naming-pass.txt\` (select it in an editor, so the indent comes with it) and open it on the Clipboard tab. Expect "Hard-wrapped Markdown", and one line of chips: Reflow and Flush on (with Settings › Clipboard › Unindent starts at on Flush, its default), then Markdown and Smart Quotes, with no Plain or Slack chips of their own and nothing on a second line. The preview: the two lines of text joined into one, a blank line, then the two items, each on one line. Click Flush: it reads "Unindent", then "Unindent ↳" (the first line stays, the lines after it lose their two spaces), then it turns off. Click Markdown: it turns on and shows ▾. Click it again: a menu with Markdown, Plain and Slack (Markdown checked), then Markdown Style with Standard checked, Bold headings, Stars and Plain links, then Off. Pick Slack: the chip reads "Slack ▾", and its menu has no styles. Pick Off: the chip reads "Markdown" again, off. Turn on Markdown and pick Stars: the items start with \`*\`; copy another Markdown file and open its menu: Stars is still checked. Settings › Clipboard reads Reflow ("Joins hard-wrapped lines and spaces the blocks between them.") and Smart Quotes, and Unindent starts at offers Unindent, Unindent ↳ and Flush. The Services menu (select text in TextEdit, then TextEdit › Services) lists "Space Command: Reflow" and "Space Command: Smart Quotes".
- Clipboard, bold labels (0.67.0): copy \`clipboard/bold-labels.md\`, open it, and click Markdown. Expect "**Setup**" to become "## Setup" (one below "# Guide"), and "**Then, carefully.**" and the inline bold to stay. Pick Bold headings from the Markdown chip's menu: "**Setup**" stays. Plain links: "Setup" as a plain line.
- Settings › Clipboard (0.67.0): a switch per chip, with the shortcut recorder beside those that have one, and Save references to. Turn Smart Quotes off: expect its chip gone from every copy, and the Services menu item still there. The Markdown chip's menu lists Standard, Bold headings, Stars and Plain links (0.155.0). Settings › Shortcuts keeps only the panel's hotkey. Turn everything back on afterwards.
- Clipboard, Unindent by default (0.68.0): copy all of \`clipboard/terminal-list.txt\`, indented two spaces throughout. Expect Reflow and Unindent both already on, and the result at the margin. Turn off Settings › Clipboard › Unindent by default and copy them again: Unindent offered, off. Turn it back on. Unindent is in the Services menu and has a shortcut slot in Settings › Clipboard.
- Search on Tasks (0.68.0): in \`repo-with-plan/\`'s scope, press ⌘F and type "build". Expect the focus card (if any) and the matching rows only: the health card and other cards are gone while there's a query, and back when it's cleared.
- Show submenus (0.68.0): open the Tasks scope menu: after the scopes, Show › Tasks and Ideas · Tasks · Ideas, one checked. Pick Ideas: the title reads "… · Ideas". Click the Tasks tab again: Tasks and Ideas. On Posts, Show › Drafts and Published · Drafts · Published. Click the Posts tab again: "All sites · Drafts", hugo-site's card holds only "A post in progress"; again: "· Published", its three published posts; again: back to both. A site with no drafts says "No drafts." rather than dropping out.
- Scope follows the tab (0.68.0): on Tasks, pick hugo-site. Switch to Posts: expect hugo-site's posts. Switch to Clipboard: expect the hugo-site scope. Back to Tasks: hugo-site. Now pick \`repo-with-plan\` and switch to Posts: no site, so All sites. Pick Today on Tasks, switch to Posts and back: Today again (an All goes to the tab's All, keeping Today or All tasks as it was).
- Finished phases fold (0.68.0): in \`repo-with-plan/\`'s scope, click "✓ 1 phase done": Sketch appears under it, full bar; click again to fold. Leave it open, switch to Today and back: still open (kept per project). With Settings › General › Squash › Squash done items at After 5 minutes, the default, tick both of Build's tasks: Build stays in its place with a full bar, Ship becomes the current phase, and after about five minutes Build joins the fold, "✓ 2 phases done". Then \`git -C ~/projects/test/repo-with-plan checkout PLAN.md\` to untick.
- About (0.68.2): open About from the header badge. Its blurb is left-aligned, sharing the Recently added card's left edge. Click Website: the browser opens and About stays open behind it; click back to About and click Changelog: it opens too. Esc closes About. Open it again and click outside it, without a link first: it closes, as before.
- Health card bars (0.68.2): in \`repo-with-plan/\`'s scope, the health card's recency row ("Active …") ends in eight Moss bars, the same as its row on Today › Projects.
- Quiet Mode (0.69.0): turn it on from the ⋮ (Quiet Mode, checked), or the mark's right-click menu, or Settings › General. The Tasks scope menu ends its project list with "Quiet (N) ▸", holding \`quiet-project\`; \`quiet-but-urgent\` stays in the list (its \`#p0\` keeps it out), and so does a quiet project while it's the scope in view. Today › Projects ends with "Quiet (N)", which opens in place to list it. All tasks ends with a "Quiet (N)" line, its group hidden until it's opened. Today is unchanged. ⌘F on All tasks finds "someday" anyway. The menu bar mark's \`#p0\` dot hides while it's on, and comes back when it's off. Settings › Shortcuts has a Quiet Mode slot. Turn it off afterwards: everything is back as it was.
- Reduce Motion (0.69.0, the app's own switch gone in 0.155.0): System Settings › Accessibility › Display › Reduce motion, on. Hide and show the panel: it fades in place instead of sliding. The year row's jumps on Posts don't scroll smoothly. Turn it off afterwards.
- A Claude Code copy (0.70.1): in a terminal, select one of Claude Code's replies that has a bold phrase and a numbered list wrapped across lines, and copy it. On the Clipboard tab, expect "Hard-wrapped rich text", with Reflow, Unindent ↳ and Markdown already on. Open it: each item is one line, still numbered, with no two-space indent, and a bold phrase reads **like this**, not **like** **this**.
- Obsidian links (0.72.0): in Terminal, run \`open "spacecommand://reveal?path=$HOME/projects/test/obsidian-links/notes.md&line=1&text=Feed%20the%20starter"\`. Expect the panel on obsidian-links' scope with "Feed the starter" selected (its Sage ring), though the link said line 1. Then \`…&line=10&text=Water%20the%20starter&heading=Kitchen\`: line 10 matches, and the given line wins over the heading, so expect Garden's "Water the starter". Then \`…&line=8&text=Water%20the%20starter&heading=Garden\`: lines 6 and 10 are equally near, so the heading picks Garden's; with \`heading=Kitchen\`, Kitchen's. Open a row from obsidian-links: with Settings › Open In › "Vault Markdown opens in Obsidian" on, Obsidian opens the note (no plugin here). If you have the plugin, copy its folder to \`obsidian-links/.obsidian/plugins/warped-todo/\`, put \`["warped-todo"]\` in \`community-plugins.json\`, and open the row again: Obsidian lands on its line and flashes it.
- Wrapped lines (0.174.0): follow T283 on \`wrapped-lines/notes.md\`, the help's example (Markdown for Space Command › Wrapped lines).
- Links and images (0.75.0): in Tasks › All tasks, \`links-and-images/notes.md\` gives one task, "Read the \`#todo\` guide", not the image's alt text or the link's title.
- Any phase opens in place (0.74.0): in \`repo-with-plan/\`'s scope, hover the Ship phase's line: expect it brighter, with no +. Click it: Ship's tasks list under it, and hovering the line shows a + at its end. Click the +: Add Task opens reading "to PLAN.md › Phase 3: Ship". Press Esc. Click the Build phase's line: its tasks fold, and its + is gone. Switch to Today and back: Build still folded, Ship still open (kept per project). Click both again to put them back.
- Triage lists (0.140.0): in Tasks, \`triage\`'s scope lists "Requests from the beta" with an Oak \`#triage\` chip, and each line has Plan · Later · Drop under it, no box. Pick Plan on "Settings search finds a pane's notes": PLAN.md gains "## Phase 2 · Requests from the beta" after Phase 1, with \`- [ ] Settings search finds a pane's notes\`, and IDEAS.md's line ends "→ Phase 2"; the row folds to a Faint line ending "Phase 2". ⌘Z takes back both files. Plan it again, then Plan "Drag a task between projects": it joins Phase 2. Click its folded line and pick Later: it moves under Future, its record reads "→ Future", and Phase 2 keeps only the first. Drop "Colour themes…": the line is struck through, PLAN.md untouched. Then open \`triage/copy.txt\`, select all and copy: on Clipboard, a tile titled "Beta requests" reading "Triage · from commander · 3 to sort", with the dot. Open it: "3 to sort" with a bar, each item with its reason, Plan outlined in Sage on item 1 but not picked. Plan item 1: PLAN.md gains "## Phase 3 · Beta requests". Later item 2 and Drop item 3: "All sorted", and the foot reads "2 written to PLAN.md". Copy Summary copies "1. Plan", "2. Later" and "3. Drop". \`git -C ~/projects/test/triage checkout .\` to start over.
- A file to triage (0.141.0): in \`triage-file\`'s scope, \`requests.md\`'s three lines ("A pause button", "Laps", "Themes") have Plan · Later · Drop; the note and the prose don't. Plan "A pause button": PLAN.md gains "## Requests" (no "Phase 1 ·") after Release, before Future, and the line ends "→ Requests". Plan "Laps": it joins. ⋮ › Squash Done: the notice reads "Squashed 2 sorted lines". Copy \`copy-unfiled.txt\` with no scope: open it, the foot reads "Not filed under a project yet, for Plan and Later:" with File Under…. Pick triage-file, then Plan item 1: PLAN.md gains "## Unfiled requests". Then remove an old copy and ⌘Z twice: the first ⌘Z brings back the copy, the second takes back the Plan. \`git -C ~/projects/test/triage-file checkout .\` to start over.
- Focus, simpler (0.140.0): in \`focus-simpler\`'s scope, the focus card reads "Search at scale" with "Time it on 4,000…" under it, cut to two lines, and a Stack box on the left (a second box behind it). No folder icon, no count line, no ▶. Click the card: the header reads "focus-simpler · Focus" with ‹; the card in full, then "PLAN.md · 1 of 4 done" with a bar (click it: Project, File with Show in Finder, Tasks, Since), then the section's tasks, then Remove Focus. Click the title: PLAN.md opens at the heading. Click the Stack box: "Tick 3 open tasks and end the focus?" with Cancel · Tick All. Tick All: all three are ticked, the heading's \`#focus\` goes, the detail goes back, and the card offers what's next. One ⌘Z puts everything back. In the detail, a click on the header's title goes back too. A single task's card opens the same detail, its section around it with its own line outlined.
- Focus the \`#p0\`s (0.142.0): \`focus-p0s/\`'s kiosk and ledger each have a \`#p0\`. On Tasks › Today, right-click the P0 card's label: Focus. With a focus on the card already, Focus Now · Cancel · Focus Next shows under the label. The card reads "N \`#p0\` tasks" with the Terracotta chip, and Next under it; it has no box. Click it: "Today · Focus" (or "All · Focus" from Today › Projects), with Tasks and Since, then the \`#p0\`s by project, each with its box, then Remove Focus. Lower one to \`#p1\`: it leaves; add a \`#p0\`: it joins. Tick the last: the card offers what's next. The menu bar mark's right-click menu leads with Focus the \`#p0\`s while the dot shows, and Remove Focus once it's set. Kiosk's TESTING.md \`#p0\` isn't counted: not in the focus, the P0 card or the menu bar dot (0.144.2). Lowering or snoozing the last \`#p0\` ends the focus as a tick does (0.144.1).
- Today's budget (0.80.0): open the panel and wait a moment so \`today-budget/\`'s five projects are read, then run \`~/projects/test/today-budget/fill.sh\` (about 20 s). In Tasks › Today, expect at most 3 fresh rows from each of bakery, garden, kiln, loom and orchard and 12 in all, kiln's "Urgent in kiln" on top of its share. A project with more ends with "N more": click it, its rest lists in place and it reads "Fewer". The projects with no room end the list as "N more in K projects", their names under it; click it to list them. Switch to All tasks and back: both are folded again. Tick two rows in one project: they stay, struck through, and the progress line counts only what's on screen. ⋮ › Squash Done in Today: the next rows arrive in their place with a Sage tint that fades. ⌘Z brings the squashed ones back. One squash is enough (0.110.1): in an editor, tick "Fresh task 1 in bakery" (held back under bakery's "N more"), then ⋮ › Squash Done in Today: no finished row arrives in the freed slots, and a second squash is greyed out.
- Today by line (0.71.3): after rebuilding this folder, open the panel and wait a moment so \`today-by-line/PLAN.md\` is read. In Tasks › Today, expect none of its five tasks. Then add a line to it in your editor, \`- [ ] Added just now\`, under Phase 1, and save. Expect Today to show only "Added just now" from today-by-line, not the other five, though the file changed. Edit "Draw the list" to "Draw the list again": it shows too, as a changed line. Both still show tomorrow, and drop out the day after.
- Reflow spaces its blocks (0.73.2): copy one of Claude Code's replies that has a list and a code block run together, or all of \`clipboard/terminal-list.txt\`. With Reflow on, the preview has one blank line between the paragraph, the list and the code block; the list's items stay together, and the code's lines are untouched. A heading keeps its own line. Copy a diagram drawn with dashes and pipes: Verbatim is on, and turning on Reflow adds no blank lines.
- Keep copies while the panel is closed (0.73.0): Settings › Clipboard, turn it on. Without Allow in Paste from Other Apps, its footnote says it needs Allow, with Open System Settings; the Clipboard tab still says copies show only while the panel is open. With Allow: hide the panel, copy two lines of \`clipboard/links.txt\` one after the other, then open the panel: both are on the Clipboard tab, and its line under the list says "with the panel open or closed". Turn it off: with Allow, the line points to the switch instead.
- Latest copy in Today (0.73.0): copy something, then open Tasks › Today: a line under the focus card shows its first line and age. Click it: the Clipboard tab opens with that copy open. Turn on Quiet Mode: the line goes. Settings › General › Projects › Latest copy, off: it goes too.
- Unindent starts at Flush (0.73.0): copy \`clipboard/mid-line.txt\`: Unindent is on and reads "Flush", every line at the margin. Click it: Unindent, the shared indent, then Unindent ↳. Settings › Clipboard › Unindent starts at: pick Unindent, copy it again, and it starts at Unindent ↳ (a copy started mid-line).
- Adding a folder opens it (0.73.0): in Settings › Folders, add \`~/projects/test/repo-with-plan\` on its own (remove it after): once it's scanned, the panel shows Tasks on repo-with-plan. Adding a folder that holds several projects opens Today. On a "Treat as project?" card, Treat as Project opens that project.
- Unindent tidies the ends (0.72.1): open \`clipboard/untidy.txt\` in an editor, select all and copy (the blank lines and trailing spaces come with it). Expect Unindent already on, with "Spaces at the ends". Open it: the preview starts at "Tidy clips are happy clips." and ends at "The third is clean.", with no blank lines around it and no trailing spaces (Copy, then paste into a new file, to see). Turn on Verbatim: Unindent goes off, and the fenced block keeps the spaces.
- Copied links (0.71.0): copy the first line of \`clipboard/links.txt\` (the URL only). The row shows \`https://example.com/posts/braising?id=7\`, with "example.com · Link with tracking" under it. Open it: Clean Link is on, and the buttons read Save as Reference · Add as Item · Copy · Open, with Open in Sage. Click Clean Link: the row and preview show the whole URL; click it again. Click Open: the browser opens the cleaned link. Copy the second line: open it, and both links in the preview are Sage; click one and the browser opens it, and the preview doesn't switch to the original. Click the preview away from a link: it switches as before. Copy a path, like \`~/projects/test/README.md\`: Open opens it in your Markdown editor. Settings › Clipboard › Clean Link takes out: add \`id\`, copy the first line again, and expect the bare \`https://example.com/posts/braising\`; then Restore Defaults.
- The p0 card (0.70.0): in Tasks › Today, under the focus card and progress line, a Terracotta card headed "P0" lists "Rotate the leaked API key" and "Write the incident note" (its heading's \`#p0\` counts), each with "p0-card · notes.md:<line>" under it (the folder's name stands in when it isn't a project); the snoozed one isn't there. Both also stay in their group. Hover the menu bar mark: the tooltip reads "N \`#p0\` tasks", counting every open \`#p0\` in your folders. Tick "Rotate the leaked API key" on the card: it leaves the card and is ticked in its group too; ⌘Z brings it back. Turn off Settings › General › Show a dot in the menu bar for \`#p0\` tasks: the dot and its tooltip go, the card stays. Turn it back on. Quiet Mode hides the dot but not the card.
- Add as Item (0.58.1): copy a line, then on the Clipboard tab in repo-with-plan's scope, pick Add as Item. Expect its PLAN.md near the top of the file list, after the last file used. Adding to \`notes/fenced.md\` should write a tagged bullet, not a checkbox. A copy with blank lines holding spaces should join with single spaces.
- Leave Out, fast (0.95.4): add \`~/projects/test\` as a folder of its own in Settings › Folders and select it. Click Leave Out on \`!!!archived/old-game/\`: the row goes at once, and "Ignored in" shows \`\\!!!archived/old-game/\` with "Updating…" under it for a moment. The panel drops the project. Select the entry and click −: the project's back within a second. Click + under Ignored in and pick \`!!!archived\`: both projects go. Take it out again with −, then remove the folder.
- Grouped projects (0.98.0): in Settings › Folders with \`~/projects\` selected, \`test/grouped/\` is one Sage row with 2, ›, and Leave Out All, holding \`first-app/\` and \`second-app/\`.
- Preview (0.91.0): needs \`hugo\` (\`brew install hugo\`). On Posts, \`preview-site\`'s header has a ▶ at its right. Click it: the dot pulses quickly beside "starting", then \`● :1313\` in Sage with a slow pulse and ■. Click \`:1313\`: the browser opens http://localhost:1313/blog/. Right-click it: Show Log opens \`~/Library/Logs/Space Command/Preview preview-site.log\` in Console. Click "A draft to preview": Edit · Preview · Publish. Preview opens http://localhost:1313/blog/posts/draft/. "A post with a slug" shows Edit · Preview, and Preview opens …/blog/posts/renamed/. Click ■: ▶ again, and the page stops loading. Click Preview with it stopped: it starts, then opens the post. With the system's Reduce motion on, the dot is still. Quit with it running: \`pgrep -fl "hugo server"\` shows nothing. Start it again, then right-click the site's name › Hide Posts: the server stops (pgrep again); Show Posts brings the site back stopped.
- Preview failures (0.147.0): \`preview-broken\`'s ▶ ends with the ▶ back and its error on one Dim line under the header, ending in Details. Details has Add as Task, Show Log and Posts Help. Settings › Hugo Sites › Preview, set the command to \`hugo server --nope\` and press Return: \`preview-site\`'s ▶ fails with "Unknown flag: --nope", and its Details has Preview Settings…, which opens Settings › Hugo Sites. Set it back to \`hugo server -D\` (or clear it). Click ▶ again: the error goes. Run two sites at once: each shows its own port (1313, then another).
- Preview config (0.144.0): \`preview-config-site\`'s ▶ asks "Preview with tools/hugo.preview.toml?" once; Use It sets its own command in Settings › Hugo Sites and the home page reads "Preview config on". \`preview-config-waits\` doesn't ask: the \`vendor/\` its config mounts isn't there. Both: T166.
- New post (0.92.0, 0.102.3): on Posts, \`newpost-mixed\`'s header has + right of ▶. Click it: a row opens at the top of Drafts with the system's rounded field focused, a "notes ▾" chip at its right end (notes has the newest post), and \`content/notes/untitled.md\` under it in Faint mono. There are no buttons. Type "Crème Brûlée, Again!": the path under the field reads \`content/notes/creme-brulee-again.md\` as you type. Click the chip: notes ✓, posts, a rule, then Folder and Single file ✓. Pick posts: the chip reads "posts ▾" and the path \`content/posts/creme-brulee-again/index.md\`, and the cursor is back in the field. Open the chip and pick Single file: \`content/posts/creme-brulee-again.md\`. Press Esc: the row closes. Open it again, pick notes, and type "Already here": the field's ring turns Amber and the line under it reads "\`content/notes/already-here.md\` already exists." in Amber; Return does nothing. Type "A new note" and press Return: \`content/notes/a-new-note.md\` is made with \`title: "A new note"\`, today's date and \`draft: true\`; it shows at the top of Drafts, expanded, and opens in your editor. ⌘Z: the file is gone. Make a post in posts with Folder: ⌘Z takes its folder too. In the site's own scope, open its details under the header and click Site settings…: Settings › Hugo Sites opens at \`newpost-mixed\`, New posts reads Match each section with "Single files, except posts/ (folders)" under it; pick Single files, and posts' new posts start as single files.
- New post without hugo, and its archetype (0.92.0): \`brew unlink hugo\` first, then \`brew link hugo\` after. In \`newpost-toml\`, make "A second post": its front-matter is TOML (\`+++\`, \`title = "A second post"\`). In \`newpost-archetype\`, make "From the archetype": it has \`working_on: Outline it\` and "Start with the hook." but no \`summary\` or figure, which have \`{{\`. With hugo linked again, make another in \`newpost-archetype\`: hugo's archetype fills \`summary\` and the figure, and the title is as typed.
- A failed New post (0.93.1): in \`newpost-broken\`, the header reads ▶ then + at its right end. Click +, type "Will not work" and press Return: under the field, in place of the path, in Dim, hugo's "failed to parse archetype template" error, then Posts Help · Show Log. Show Log opens \`Preview newpost-broken.log\` in Console, headed \`hugo new content posts/will-not-work.md\`. Posts Help opens the help. Settings › Hugo Sites › Preview's command doesn't affect New post, so Preview Settings… shows only when hugo itself can't run.
- The post's ⓘ (0.92.0): in \`newpost-mixed\`, click "Stew": an ⓘ sits beside Open. Click it: File \`newpost-mixed/content/posts/stew/index.md\` (click it to show in Finder), Tags "food, winter", Slug "stew-night". "Bread" shows Categories "baking". No raw YAML.
- Focus from a heading (0.91.0, 0.91.1): in \`focus-heading/\`'s scope, the focus card holds "Ship the heading test". Right-click it: Snooze sits where Remove Focus would be, and there's no second Snooze lower down. Pick it: the line gains \`#snooze\`, the heading is unchanged, and "Then the next goal" takes the focus. ⌘Z puts it back. Select "Ship the heading test" and press F: snoozed again. Search for it and pick Unsnooze: it's the focus again.
- Test boxes (0.89.0, 0.90.0): in \`test-rounds/\`'s scope, pick Show › Tests. Under "Hand tests", a bar and "1 passed · 2 failed · 2 to run"; T2 and T3 show a Terracotta box with ×, and no \`#fail\` chip. Click T4's box: ticked (pass), and the file reads \`- [x] T4. Not run yet\`. Click again: failed, \`- [ ] T4. Not run yet #fail\`. Again: passed, \`- [x] T4. Not run yet\`, \`#fail\` gone. ⌥-click T5: failed in one go; ⌥-click again: cleared, \`- [ ] T5. Not run either\`. Click T3's box: passed, \`- [x] T3. Failed with a [!] box\`. ⌘Z after each puts the line back. Show › Tasks shows only "Real work, not a test". \`git -C ~/projects/test/test-rounds checkout TESTING.md\` to start over.
- New Round (0.90.0): in \`test-rounds/\`'s scope with Show › Tests, hover "Hand tests": ↺ shows before →. Click it (or right-click the heading › New Round…): a New round box opens with "For version 0.90.0 from CHANGELOG.md", Clear Result lines ticked, and "Log failures in BUGS.md:" with T2 greyed "already there" and T3 ticked. Click New Round: TESTING.md gets \`- <today> · 1 passed, 2 failed (T2, T3), 2 not run · new round for 0.90.0\` under its title, T1 unticked, T2 and T3 still failed, and every Result line emptied; BUGS.md gets \`- [ ] **T3 failed: Failed with a [!] box.**\` under T2's entry. ⌘Z puts both files back. Run every test (pass or fail each), and the tally line offers "New Round…" itself. \`git -C ~/projects/test/test-rounds checkout .\` to start over.
- Motion (0.101.0): in \`motion/\`'s scope, run \`~/projects/test/motion/change.sh\` in Terminal: "Oil the shelf once it's dry" fades out and the rows close up, then "Buy wall anchors" and "Find the stud finder" open in from no height under "Hang the shelf". Pick Show › All from the title's menu, click "A pegboard for the tools", then Make a Task: its Sage ring turns into a box. Turn on the system's Reduce motion (System Settings › Accessibility › Display), run /reset-tests and the script again: the row still fades out, but the rows jump closed and the new ones appear in place with a Sage tint that fades.
- Tasks in a post (0.102.0): on Posts, in \`post-tasks\`, "Stew night" shows "☐ 3" beside its title. Click it: "Tasks · 3 open" with + at its right, then "find the old photo" (Top of the post · line 12), "GAP: why batches matter, in one line" (Brown the beef · line 16) and "check the time in the notebook" (Into the oven · line 20), their boxes in line with the post's ring. Click a task's words: the post opens at that line. Click +: type "Pick a bowl", click the "Top ▾" chip and pick Serving, press Return: the task is written at the end of Serving and the row closes. Click + again, type "One", press ⌘Return, type "Two", press Return: both go at the top, after the draft notes. Press Esc in an open row: nothing is written. Click Publish: "6 tasks still open in this post." with Cancel and Publish Anyway; Cancel. Click Focus (or press F, or right-click › Focus): \`#focus\` goes on its own line after the front matter, Focus reads Focused, a "focus" chip shows on the row, and the focus card reads "Stew night", "post-tasks · 6 open tasks", "Next: One". Tick all six: the last tick also takes the \`#focus\` line out, and ⌘Z puts both back. Then on Tasks, in \`post-tasks\`'s scope, put a \`#focus\` line in \`plan/PLAN.md\` by hand: the card shows "PLAN.md" with its 2 open tasks. A heading's \`#focus\` (\`focus-heading/\`) still focuses its section's items.
- Post edits (0.102.2): on Posts, in \`post-edits\`, "Soup, first try" reads "Rough outline" under its title and "☐ 1". Click it: the intro reads "The first intro, before the edit." Leave it open and run \`~/projects/test/post-edits/save.sh\` in Terminal: the title becomes "Soup, second try", the note "Needs photos", the intro "A new intro, after the edit.", and its tasks read "Tasks · 2 open" with "time the simmer" added. Click it closed: "☐ 2". Edit the file in Obsidian (or your editor) and save: the row and the open intro follow each save.
- Title focus (0.103.0): in \`post-title-focus\`'s scope on Tasks, the focus card reads "Sidebars, revisited" (no \`#focus\`), "post-title-focus · 2 open tasks", "Next: find the old screenshot". On Posts, the draft's row reads "Sidebars, revisited" with the "focus" chip, and "Tagged, not focused" has none. Search Posts for \`focus\`: "Sidebars, revisited" isn't matched by its tag. Click + on the site and type "Sidebars, revisited": the clash shows. Tick both of the post's tasks: the title keeps \`#focus\` and the card stays, reading "post-title-focus · no open tasks" with no "Next:" (0.107.0); ⌘Z twice. Right-click the card › Remove Focus takes it out of the title (\`"Sidebars, revisited"\`, quotes kept); ⌘Z. Expand the draft and click Publish: "2 tasks still open in this post. Its title has \`#focus\`." with Publish As Is, Cancel and Publish and End Focus (0.107.0); Cancel. On "Tagged, not focused", Publish reads "1 task still open in this post." as before; Cancel.
- An offer says where it's from (0.107.4): on Tasks, in \`offer-file\`'s scope, the card reads "Tick me first". Tick it: the offer reads "notes.md", "offer-file · 2 open tasks" and "Next: Sort the receipts", with Not Now and Make It the Focus, never a lone \`#focus\` chip. Click Make It the Focus: nothing is written (the file is the focus already), and the card shows notes.md. \`example.md\`'s fenced \`#focus\` is never offered or on a card. ⌘Z the tick. Then in \`focus-queue\`'s scope, tick "Front of the queue": the offer reads "Waiting behind it" with only "TODO.md:4" under it (0.107.5; on Today the same offer reads "focus-queue · TODO.md:4"), and its \`#todo\` and \`#focus\` chips a space apart, never touching; click that line: TODO.md opens at line 4. Not Now, then ⌘Z the tick.
- A file's focus moves on (0.166.9): on Tasks, in \`file-focus-next\`'s scope, tick "Last task in the file" in notes.md's group. The \`#focus\` line goes from notes.md, and the card shows "Up next", with no offer (no Not Now or Make It the Focus). In \`file-focus-last\`'s scope, tick the same task: the card goes back to "What is your focus today?". ⌘Z each tick.
- A post's focus card (0.107.3): on Tasks, in \`post-title-focus\`'s scope, the focus card ("Sidebars, revisited") has no ▶. Click the card anywhere but "Next:": Posts opens on the post's detail, its header reading "post-title-focus Post". The detail's own focus card has no ▶ either; a click there folds and unfolds it. Click ‹: back to the site. On Tasks, click "Next: find the old screenshot": the post opens in your editor at that line, and the panel stays on Tasks. In \`focus-queue\`'s scope a task's card still folds and unfolds on a click.
- Focus a block (0.113.0): in \`focus-a-block\`'s scope, the card shows "Launch", "focus-a-block · notes.md · 2 open tasks" and "Next: Typed by hand", with no box. Right-click "Before the beta": Focus Section and Focus File lead the menu. Pick Focus Section: Focus Now · Cancel · Focus Next shows under the heading; pick Focus Now: the card shows "Before the beta", and the heading line in TODO.md gains \`#focus\`. Tick both its tasks: the second tick takes the \`#focus\` off the heading, and one ⌘Z brings both back. Under Show › Tests, right-click "Round 2" and pick Focus File: nothing is written (since 0.115.0), and passing or failing both tests ends it. Right-click a focused heading: it reads Remove Focus (or Remove Focus from File).
- Focus a group (0.115.0): on Today, right-click \`focus-a-group\`'s group line › Focus Project: the card shows a folder, "focus-a-group", "6 open tasks in 3 files" and "Next: Ship the beta \`#p1\`", and nothing in the folder changes. It survives a relaunch and Settings › Advanced › Reset; the group line then reads Remove Focus, and ⌘Z undoes either. In its plan, right-click "Beta" › Focus Phase › Focus Now: the phase opens beside "Build" with a \`#focus\` chip, and PLAN.md's heading gains \`#focus\`; ticking both its tasks takes the tag off, and one ⌘Z brings both back. Right-click "notes.md" › Focus File: nothing is written, and ticking its task ends it.
- Heading project tags (0.120.0, T115): \`tag-levels/sections.md\`'s "## For the group \`#focus-a-group\`" covers its section. In \`focus-a-group\`'s scope, "Write the group's docs" lists under "For the group · tag-levels" and "Take the screenshots" under "Deeper · tag-levels" (0.121.1); "Tidy my own notes" and the plain bullet don't. On All tasks they show under \`focus-a-group\` too, and they stay in \`tag-levels\`' scope.
- Tag levels (0.116.0): on All tasks, \`tag-levels/notes.md\`'s tasks also show under \`focus-a-group\` (its bare tag line), "Urgent" (its own \`#p0\`) ahead of "Call the bank" (the file's \`#p2\`, ranked, with no chip). In \`tag-levels\`' scope, Faint lines under the list read "Someday is snoozed · 2 tasks" and "ideas.md is snoozed · 1 task". In \`inbox.md\`, a bare \`#todo\` makes "Boxed" and both TODO lines tasks, never the plain bullet or the prose; ticking "TODO: call the plumber" strikes it through, and ⌘Z takes the strike off. In \`groceries.md\`, the title's \`#todo\` covers the file: "Milk", "TODO: eggs" and "\`#todo\` call the baker" are tasks, "Bread" isn't, and the \`## Party #todo\` section still lists both its lines; ticking the baker line writes \`#todone\`, no strike.
- Tasks in HTML comments (0.112.4): on Posts, in \`post-comment-tasks\`, click "Soup": its three tasks, "find the soup photo", "check the stock ratio" and "ask about the blender", show without \`<!--\` or \`-->\` around them. On Tasks, in its scope, the same three rows have no comment marks either. The arrow in the last line of the post is prose, not a task. Tick "find the soup photo": its whole comment line goes from the post. Tick "check the stock ratio": only the comment goes, and the sentence reads "…without a recipe. It takes an hour." Tick "ask about the blender": its line goes, and the comment keeps "Longer notes for later." Press ⌘Z three times: the post is as it was (0.112.6).
- Post detail (0.104.0): on Posts, in \`post-tasks\`, click "Stew night", then its title ("Stew night →"): the header reads ‹ Stew night, and the scope menu lists it under post-tasks. The card reads "Draft · Nov 24th · 0 of 3 done" with an empty bar and nothing at its right, no ⓘ, and ▶ sits at the right of its title line (0.107.2); click the line: State, Tasks, Words and File rows, no Preview row. Click ▶ (needs \`hugo\`): the card stays as it was, the deck pulses "starting", then shows \`● :1313\` and ■; click \`:1313\`: the browser opens http://localhost:1313/posts/stew-night/; click ■, and the card still doesn't fold. In \`newpost-mixed\`, open "Stew"'s detail and unfold its card: Tags "food, winter" and Slug "stew-night" rows sit after Words, as Post Info has them. The tasks card lists "Top of the post", "Brown the beef" and "Into the oven", one task each, with "line N" under each. Click → on "Into the oven": the post opens at that heading. Tick "find the old photo": the card reads "1 of 3 done" and its bar moves. Press ⌘F and type \`batches\`: only that task stays. Press F: Focus reads Focused. Click Publish: the open-tasks warning; Cancel. Click ‹: back to post-tasks, and the post is gone from the scope menu. Press ⌘Z twice to put back the focus and the tick.
- A post's focus ends on publish (0.107.0): in \`focus-no-tasks\`'s scope on Tasks, the focus card reads "Manifesto and what I'm still unsure of", "focus-no-tasks · no open tasks", and no "Next:". On Posts, the draft's Focus reads "Focused". Click Publish: "Its title has \`#focus\`." with Publish As Is, Cancel and Publish and End Focus. Click Publish and End Focus: the post is published and its title has no \`#focus\`; one ⌘Z brings back both \`draft: true\` and the tag. Publish again and click Publish As Is: the post is published with \`#focus\` still in its title, and the focus card is gone; the published row has no Focus in its right-click menu. Unpublish it: the card is back. In \`focus-bare-line\`'s scope, the card reads "focus-bare-line · 2 open tasks" with "Next: Add the map". Tick both tasks: the \`#focus\` line stays and the card reads "no open tasks". Click Publish on the draft: "This post is the focus." Right-click the folded row › Publish: it opens and asks the same. Cancel.
- Preview on Tasks (0.105.0): needs \`hugo\`. On Tasks, in \`post-title-focus\`'s scope, the health card has a Preview row ("Preview", with \`hugo server -D -F\` under it) and ▶ at its right. The focus card ("Sidebars, revisited") has no deck, since it's a post (0.107.3). Click ▶ on the health card: it pulses "starting", then shows \`● :1313\` and ■. Click its \`:1313\`: http://localhost:1313/. Switch to All tasks: \`post-title-focus\`'s group header shows the same running deck; \`motion\`'s shows none. Click ■ there: every deck goes back to ▶, and the group's deck goes away. On Posts, right-click the site › Hide Posts: the decks leave Tasks too; Show Posts brings them back. In \`preview-broken\`'s scope on Tasks, ▶ on its Preview row fails with its template error and Posts Help · Show Log under the row.
- Tags in place (0.106.0): in \`tags-in-place/\`'s scope on Tasks, every row reads as its line is written, each tag a chip where it sits: "Ship the [docs] pass before Friday [todo]", "[todo] Start-of-line task, its tag first", "It's a .plan file ([todo] link history). Around that time I kept a log." with a hair of space (about 2.5 pt) between "(" and the chip, and "A note with a [[todo] GAP: one line here] bracket and [p1] mid-sentence." with the same between "[" and [todo]; "Ask about [later], then a comma and a ([p2]) in brackets. [todo]" keeps that space before the comma and on both sides of [p2], and none at a line's start or end, nor between [later] and the words around it beyond their own space (0.106.1). The long row is cut to two lines with its [design] chip in place and "…" at the cut; click it: [later] and [todo] show at the end. "\`#notatag\`" shows as code, not a chip. Under "Tagged heading", neither row shows [todo] or [writing] (the heading's tags); one shows its own [p2] in place. The three prose lines are under notes.md. Press ⌘F and type \`design\`: the long row leads with "…" a few words before "design", and no chip from before the cut shows. Focus the first row: the focus card shows "Ship the [docs] pass before Friday [todo] [focus]".
- Copies go to the place in view (0.108.0): with the panel open, on Tasks in \`hugo-site\`'s scope, copy a line of text from any app: on Clipboard, it's under hugo-site, not only All copies. On Posts in \`post-tasks\`, copy again: it's under post-tasks. Open "Stew night"'s detail and copy: post-tasks again. On Today, All tasks or All sites, a copy is only in All copies. In \`repo-with-docs-site\`'s Posts scope, turn on its Docs site, open Docs and copy: the Clipboard scope menu lists Docs after the projects, and the copy is there. Close the panel and copy again: it's only in All copies (0.109.1).

App-side state isn't reset here: bring back Not Now answers and hidden checks in Settings › Advanced › Hidden, and the last file used with Settings › Advanced › Reset Panel State.
- Jekyll and Hexo (0.158.0): \`jekyll-site\` has posts (one in a category folder, one held back with \`published: false\`), a draft with a note, and a built page in \`_site/\`; \`hexo-site\` keeps each post's images in an asset folder beside it and has a draft scaffold. Steps are in TESTING-STEPS.md's T206–T210.
- Real starters (0.163.0): \`jekyll-real\`, \`hexo-real\`, \`eleventy-real\` and \`astro-real\` are each tool's own starter blog, copied from the cache \`tools/test-starters.sh\` makes (\`/test-starters\`; \`refresh\` makes them again). One whose tool wasn't installed when the cache was made is missing. Steps are in TESTING-STEPS.md's T225.
- Sites in a project (0.163.0): \`sites-in-project\` is a repo with a Jekyll site in \`blog/\`, an Astro site in \`companion/\`, and a test site in \`tests/demo/\`. Steps are in TESTING-STEPS.md's T224.
- Preview on every site's group (0.163.4): \`preview-no-posts\` is a Hugo site with no posts, \`preview-hidden\` one to hide on Posts, \`preview-nested-one\` a repo with one site in \`docs/\`, and \`preview-nested-two\` a repo with two. Steps are in TESTING-STEPS.md's T229.
- Astro (0.161.0): \`astro-site\` has one collection with an MDX post, a draft and a built page; \`astro-two\` has two collections without drafts. Steps are in TESTING-STEPS.md's T215–T217.
- Eleventy (0.160.0): \`eleventy-site\`'s \`content/blog\` is tagged posts, with two kinds of draft, a folder post and a built page; \`eleventy-two\` has two dated folders to offer. Steps are in TESTING-STEPS.md's T212–T214.
- Copy for Claude (0.159.0): \`clipboard/\` has a screenshot named as macOS names one and \`Meeting notes (draft).txt\`, to copy in Finder. Steps are in TESTING-STEPS.md's T211.
- Images and Save to Post (0.157.0): \`save-to-post\` is a site of page bundles with a bundle draft and a single-file draft; \`clipboard/retina-shot.png\` is a 2× PNG to copy from Finder or open and copy. Steps are in TESTING-STEPS.md's T200–T204.
- What Hugo removed (0.148.0): \`preview-removed-field\` has seven pages with \`kind\`, and \`old-hugo-shell.sh\` finds a stand-in \`hugo\` that says it was removed. Steps are in TESTING-STEPS.md's T182.
- Preview's error popover (0.147.0): \`preview-empty-theme\` and \`preview-empty-folder\` have empty theme folders, and \`preview-bad-config\`'s config can't be read. Steps are in TESTING-STEPS.md's T178.
- Preview's log (0.146.2): \`no-hugo-shell.sh\` is a login shell without \`hugo\`, for \`tools/debug.sh -- --login-shell ~/projects/test/no-hugo-shell.sh\`. Steps are in TESTING-STEPS.md's T177; the sites are \`preview-site\` and \`preview-broken\`.
EOF

# Take test/ entries out of the root's own config, if it has any.
CONFIG="$ROOT/.spacecommand.toml"
if [[ -f "$CONFIG" ]] && grep -q '"test/' "$CONFIG"; then
  cp "$CONFIG" "$CONFIG.bak"
  python3 - "$CONFIG" <<'EOF'
import re, sys
path = sys.argv[1]
text = open(path).read()
text = re.sub(r'"test/[^"]*"\s*,?[ \t]*\n?', '', text)
text = re.sub(r',(\s*)\]', r'\1]', text)
open(path, "w").write(text)
EOF
  echo "Took the test/ entries out of $CONFIG (the old copy is $CONFIG.bak):"
  diff "$CONFIG.bak" "$CONFIG" || true
fi

# Real starter blogs, from the cache tools/test-starters.sh makes (T225).
"$(dirname "$0")/test-starters.sh" copy "$T"

echo "Rebuilt $T:"
ls -1 "$T"
