"""Help docs to site pages, for tools/help-pages: docs/help/<topic>.md becomes
<out>/<topic>/index.html, and index.md becomes <out>/index.html, each in the
template with its title, description and links filled in. A doc may start with
front matter (`---`, `description: …`, `---`) to write its own description."""

import html
import re
import sys
from pathlib import Path

import markdown

SITE = "Space Command"
# Search engines show about this many characters of a description.
DESCRIPTION_LENGTH = 155


def url(topic: str) -> str:
    """The page's path on the site."""
    return "/help/" if topic == "index" else f"/help/{topic}/"


def rewrite_links(body: str) -> str:
    """setup.md → /help/setup/, keys.md#panel → /help/keys/#panel, index.md → /help/.
    Only links to a bare .md name are rewritten; anything with a scheme or a
    folder in it is left alone."""
    def replace(match: re.Match) -> str:
        topic, anchor = match.group(2), match.group(3) or ""
        return f'{match.group(1)}"{url(topic)}{anchor}"'
    return re.sub(r'(href=)"([A-Za-z0-9_-]+)\.md(#[^"]*)?"', replace, body)


# The app's chip colours by tag role (TagChip.colours in App/Sources/ItemRow.swift).
TAG_ROLES = {"p0": "p0", "p1": "p1", "p2": "p2", "p3": "p3", "p4": "p4",
             "idea": "idea", "ideas": "idea", "ideation": "idea",
             "snooze": "snooze", "snoozed": "snooze", "future": "snooze"}


def tag_chips(body: str) -> str:
    """`#p0` in prose becomes a chip drawn as the app draws it. Code blocks
    keep their tags as written, since they show a file's text."""
    def replace(match: re.Match) -> str:
        tag = match.group(1)
        return f'<span class="tag {TAG_ROLES.get(tag.lower(), "category")}">#{tag}</span>'
    body = re.sub(r"(?<!<pre>)<code>#([A-Za-z][\w-]*)</code>", replace, body)
    # A version, such as `0.58.2`, is a chip in mono.
    body = re.sub(r"(?<!<pre>)<code>(\d+\.\d+\.\d+)</code>", r'<span class="tag version">\1</span>', body)
    # An @handle is a chip too, Dim on Overlay; @today and friends are dates, not people.
    return re.sub(r"(?<!<pre>)<code>(@(?!today|tomorrow|yesterday)[A-Za-z][\w.-]*)</code>",
                  r'<span class="tag category">\1</span>', body)


# The menu bar mark, drawn from favicon.svg's paths in the text colour, as the menu bar draws it.
MARK = ('<span class="mark" role="img" aria-label="␣⌘"><svg viewBox="7 18 49 28" aria-hidden="true">'
        '<g fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round">'
        '<path d="M9.5 36.5v6.5h13v-6.5" stroke-width="3.6"/>'
        '<path transform="translate(27 17) scale(1.25)" stroke-width="2.6" d="M18 3a3 3 0 0 0-3 3v12a3 3 0 0 0 3 3 '
        '3 3 0 0 0 3-3 3 3 0 0 0-3-3H6a3 3 0 0 0-3 3 3 3 0 0 0 3 3 3 3 0 0 0 3-3V6a3 3 0 0 0-3-3 3 3 0 0 0-3 3 '
        '3 3 0 0 0 3 3h12a3 3 0 0 0 3-3 3 3 0 0 0-3-3z"/></g></svg></span>')
# The panel header's badge: the app icon itself.
BADGE = '<img class="badge-inline" src="/favicon.svg" alt="␣⌘">'


def marks(body: str) -> str:
    """␣⌘ in prose is drawn as it looks: the badge in the panel's header, the bare mark in the menu bar.
    The other icons get the mark's pill, so every control the pages point at looks alike."""
    # Code keeps them as text, so a ␣⌘ line copied from a page still reads as one.
    parts = re.split(r"(<pre>.*?</pre>|<code>.*?</code>)", body, flags=re.S)
    for i in range(0, len(parts), 2):
        # The mark first, then the badge: the badge's alt text is ␣⌘ too, and mustn't be drawn over.
        part = re.sub("␣⌘(?! badge)", lambda m: MARK, parts[i]).replace("␣⌘ badge", BADGE + " badge")
        # The app's other icons the pages name (+, −, ⋮, ⓘ, →) sit on the same pill.
        part = re.sub(r"<strong>([+−])</strong>", r'<span class="mark glyph">\1</span>', part)
        parts[i] = re.sub(r"[⋮ⓘ→]", lambda m: f'<span class="mark glyph">{m.group(0)}</span>', part)
    return "".join(parts)


def step_boxes(body: str) -> str:
    """Each numbered list of steps, with its "To …:" line, goes in a box, so the steps
    stand apart from the prose around them."""
    return re.sub(r"(?:<p>(To [^<]*:)</p>\s*)?(<ol>.*?</ol>)",
                  lambda m: '<div class="steps">' + (f'<p class="steps-for">{m.group(1)}</p>' if m.group(1) else "")
                  + m.group(2) + "</div>", body, flags=re.S)


def shots(body: str, docs: Path, source: str) -> str:
    """![Alt text](shot:focus "Caption") becomes a figure of the panel, from tools/screenshots.sh help:
    shots/focus-light.png, swapped for focus-dark.png when the page is dark, with the title as its
    caption. A shot not drawn yet is named, as a missing link is."""
    def replace(match: re.Match) -> str:
        alt, name, caption = html.unescape(match.group(1)), match.group(2), match.group(3)
        for theme in ("light", "dark"):
            if not (docs / "shots" / f"{name}-{theme}.png").exists():
                print(f"warning: {source} shows {name}-{theme}.png, which isn't in {docs}/shots yet.", file=sys.stderr)
        alt = html.escape(alt, quote=True)
        return ('<figure class="shot">'
                + "".join(f'<img class="{theme}" src="/help/shots/{name}-{theme}.png" alt="{alt}" loading="lazy">'
                          for theme in ("light", "dark"))
                + (f"<figcaption>{caption}</figcaption>" if caption else "")
                + "</figure>")
    return re.sub(r'<p><img alt="([^"]*)" src="shot:([A-Za-z0-9_-]+)"(?: title="([^"]*)")? ?/?></p>', replace, body)


def plain(fragment: str) -> str:
    """Text without tags or entities, on one line."""
    text = html.unescape(re.sub(r"<[^>]+>", "", fragment))
    return re.sub(r"\s+", " ", text).strip()


def front_matter(text: str) -> tuple[dict[str, str], str]:
    """A doc's optional front matter, `key: value` lines between `---` lines at the
    top, and the doc without it. Only `description` is read today."""
    match = re.match(r"---\n(.*?)\n---\n", text, re.S)
    if not match:
        return {}, text
    fields = {}
    for line in match.group(1).splitlines():
        key, sep, value = line.partition(":")
        if sep:
            fields[key.strip()] = value.strip().strip('"')
    return fields, text[match.end():]


def description(body: str, written: str = "") -> str:
    """The doc's own description when it has one; otherwise its first paragraph's
    first sentence, cut at a word near the limit only when that's still too long."""
    if written:
        return written
    match = re.search(r"<p>(.*?)</p>", body, re.S)
    text = plain(match.group(1)) if match else ""
    text = re.split(r"(?<=[.!?])\s+(?=[A-Z“\"‘(])", text, maxsplit=1)[0]
    if len(text) <= DESCRIPTION_LENGTH:
        return text
    cut = text[:DESCRIPTION_LENGTH].rsplit(" ", 1)[0].rstrip(",;:")
    return cut + "…"


def contents(index: Path) -> list[tuple[str, list[tuple[str, str]]]]:
    """The index's sections and the docs each links, in its order: the sidebar's groups."""
    groups: list[tuple[str, list[tuple[str, str]]]] = []
    for line in index.read_text(encoding="utf-8").splitlines():
        if line.startswith("## "):
            groups.append((line[3:].strip(), []))
        elif groups and (link := re.match(r"- \[([^\]]+)\]\(([A-Za-z0-9_-]+)\.md\)", line)):
            groups[-1][1].append((link.group(2), link.group(1)))
    return [group for group in groups if group[1]]


def sidebar(groups: list[tuple[str, list[tuple[str, str]]]], topic: str) -> str:
    """Every help page, grouped as the index groups them, with this page marked."""
    def item(target: str, name: str) -> str:
        current = ' aria-current="page"' if target == topic else ""
        return f'<li><a href="{url(target)}"{current}>{html.escape(name)}</a></li>'
    lines = ['  <nav class="help-nav" aria-label="Help pages">',
             f'    <ul class="help-home">{item("index", "Help")}</ul>']
    for heading, links in groups:
        lines.append(f'    <p>{html.escape(heading)}</p>')
        lines.append('    <ul>' + "".join(item(target, name) for target, name in links) + '</ul>')
    lines.append('  </nav>')
    return "\n".join(lines)


def page(source: Path, template: str, has_index: bool, groups: list) -> tuple[str, str]:
    topic = source.stem
    converter = markdown.Markdown(extensions=["tables", "fenced_code", "sane_lists", "toc"],
                                  extension_configs={"toc": {"permalink": False}})
    meta, text = front_matter(source.read_text(encoding="utf-8"))
    body = step_boxes(marks(tag_chips(rewrite_links(converter.convert(text)))))
    body = shots(body, source.parent, source.name)
    heading = re.search(r"<h1[^>]*>(.*?)</h1>", body, re.S)
    name = plain(heading.group(1)) if heading else topic.replace("-", " ").capitalize()
    title = f"{SITE} help" if topic == "index" else f"{name} · {SITE} help"
    crumb = '    <p class="crumb"><a href="/help/">Help</a></p>' if has_index and topic != "index" else ""
    filled = (template
              .replace("{{title}}", html.escape(title))
              .replace("{{description}}", html.escape(description(body, meta.get("description", "")), quote=True))
              .replace("{{path}}", url(topic))
              .replace("{{crumb}}", crumb)
              .replace("{{nav}}", sidebar(groups, topic) if groups else "")
              # As converted: indenting it would add spaces inside <pre>.
              .replace("{{body}}", body))
    return topic, filled


def version_ids(body: str) -> str:
    """Each release's heading, "0.88.3 — 2026-10-21", gets the id 0-88-3, so a link can point at one release."""
    return re.sub(r'<h2(?: id="[^"]*")?>(\d+)\.(\d+)\.(\d+)',
                  lambda m: f'<h2 id="{m.group(1)}-{m.group(2)}-{m.group(3)}">{m.group(1)}.{m.group(2)}.{m.group(3)}',
                  body)


def changelog(source: Path, template: str, out: Path) -> None:
    """CHANGELOG.md as <out>/index.html, the site's /changelog/, in the help pages' look without their sidebar.
    Its links aren't help links, so they're left as written, and it has no steps to box."""
    converter = markdown.Markdown(extensions=["tables", "fenced_code", "sane_lists"])
    body = version_ids(marks(tag_chips(converter.convert(source.read_text(encoding="utf-8")))))
    filled = (template
              .replace('<div class="help-layout">', '<div class="changelog">')
              .replace("{{title}}", html.escape(f"Changelog · {SITE}"))
              .replace("{{description}}", html.escape(description(body), quote=True))
              .replace("{{path}}", "/changelog/")
              .replace("{{crumb}}", "")
              .replace("{{nav}}", "")
              .replace("{{body}}", body))
    out.mkdir(parents=True, exist_ok=True)
    (out / "index.html").write_text(filled, encoding="utf-8")
    releases = len(re.findall(r'<h2 id="\d+-\d+-\d+"', body))
    print(f"Wrote the changelog, {releases} releases, to {out}.")


def main() -> None:
    if sys.argv[1] == "--changelog":
        source, template_path, out = Path(sys.argv[2]), Path(sys.argv[3]), Path(sys.argv[4])
        return changelog(source, template_path.read_text(encoding="utf-8"), out)
    docs, template_path, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    template = template_path.read_text(encoding="utf-8")
    sources = sorted(docs.glob("*.md"))
    if not sources:
        sys.exit(f"error: no Markdown files in {docs}.")
    has_index = (docs / "index.md").exists()
    topics = {source.stem for source in sources}
    groups = contents(docs / "index.md") if has_index else []
    for source in sources:
        # A link to a doc not written yet still converts, but is named here.
        for missing in sorted(set(re.findall(r"\]\(([A-Za-z0-9_-]+)\.md(?:#[^)]*)?\)", source.read_text(encoding="utf-8"))) - topics):
            print(f"warning: {source.name} links {missing}.md, which isn't in {docs} yet.", file=sys.stderr)
        topic, filled = page(source, template, has_index, groups)
        target = out / "index.html" if topic == "index" else out / topic / "index.html"
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(filled, encoding="utf-8")
    print(f"Wrote {len(sources)} help page{'s' if len(sources) != 1 else ''} to {out}"
          + ("." if has_index else ", with no index yet."))


if __name__ == "__main__":
    main()
