#!/usr/bin/env python3
"""Rebuild the one-page site's partials and CSS from the designer's README mock.

  tools/site-v2-sync.py            write site/layouts/_partials/home/*.html and site/assets/css/home.css
  tools/site-v2-sync.py --check    exit 1 if they're out of step with the mock (nothing written)

While docs/design/mocks/site-v2-readme.html is still changing, the mock is the source:
each <section id> becomes one partial, the release values and shots become Hugo calls,
and its <style> (minus the tokens and the mock-only theme switch) becomes home.css,
scoped to body.home. Once the mock settles, the partials become the source and this
script is retired.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOCK = ROOT / "docs/design/mocks/site-v2-readme.html"
PARTIALS = ROOT / "site/layouts/_partials/home"
CSS = ROOT / "site/assets/css/home.css"
LAYOUT = ROOT / "site/layouts/home.html"

CSS_HEAD = """/* The one-page home (docs/design/site.md › Decided: README), made by tools/site-v2-sync.py
   from the website designer's docs/design/mocks/site-v2-readme.html; edit the mock, not this.
   Scoped to body.home, so help, the changelog and privacy keep the theme's frame. The palette
   is tokens.css; the bright swatches are the mock's. */
body.home {
  --b-sage:#1398b9; --b-amber:#f5ae2e; --b-terracotta:#ff645a; --b-moss:#85c54c; --moss:#5c9a2a;
  --shadow:0 18px 44px rgba(80,60,30,.16);
}
@media (prefers-color-scheme: dark) { body.home { --moss:#85c54c; --shadow:0 18px 44px rgba(0,0,0,.5); } }

/* The theme's frame, fitted to the column: no sticky header, the footer centred under it. */
body.home .wrap { max-width:none; padding:0; }
body.home main { max-width:760px; margin:0 auto; padding:0 20px; }
body.home .stripe.thin { display:none; }
body.home footer { width:min(760px, 100% - 40px); max-width:none; margin:80px auto 0; padding:24px 0 48px; border-top:1px solid var(--rule); justify-content:center; gap:6px 22px; font-size:14px; }
body.home footer span:last-child { margin-left:0; }
/* Class names the theme also styles, for the help pages, reset before the mock's own rules. */
body.home .steps { background:none; border:0; border-radius:0; padding:0; }
body.home ul.rows li + li { margin-top:0; }
body.home img.mark { background:none; padding:0; border-radius:0; vertical-align:baseline; }
/* The help's .shot and pre: the hero's leader lines are measured on the mock, so its captions and file panes must lay out
   exactly as there (a 1 px pre border rewraps a line and moves an arrow's end). */
body.home .shot img { max-width:none; margin:0; border-radius:0; }
body.home .shot figcaption { margin:0; max-width:none; text-align:inherit; font-size:inherit; color:inherit; }
body.home .file pre { border:0; border-radius:0; background:none; overflow-x:visible; }
"""

BUTTON = re.compile(r'<a class="(btn primary[^"]*)" href="[^"]+">(.*?)</a>', re.S)
# One light and dark shot: <picture><source data-dark srcset="shots/<name>-dark.png" …><img … alt="…"></picture>.
PICTURE = re.compile(r'(?s)<picture><source[^>]*srcset="shots/([a-z]+)-dark\.png"[^>]*>.*?alt="([^"]*)"></picture>')
SUM = re.compile(r'(?s)(?:[ \t]*<!--[^>]*-->\n)?([ \t]*)<p class="sum">SHA-256 <code data-release="sha256">[^<]*</code></p>')


def partial(html: str, sid: str) -> str:
    def button(m):
        return '{{ partial "download-button.html" (dict "class" "%s" "label" "%s") }}' % (
            m.group(1), re.sub(r"<svg.*?</svg>", "", m.group(2), flags=re.S).strip())
    html = BUTTON.sub(button, html)
    html = re.sub(r'<span data-release="version">[^<]*</span>',
                  '<span>{{ partial "release.html" (dict "part" "version") }}</span>', html)
    html = re.sub(r'<span data-release="size">[^<]*</span>',
                  '<span>{{ partial "release.html" (dict "part" "size") }}</span>', html)
    html = re.sub(r'<span data-release="line">[^<]*</span>',
                  '<span>{{ partial "release.html" (dict "part" "version") }} · {{ partial "release.html" (dict "part" "size") }}</span>', html)
    html = SUM.sub(lambda m: (f'{m.group(1)}{{{{- with site.Data.release.sha256 }}}}\n'
                              f'{m.group(1)}<p class="sum">SHA-256 <code>{{{{ . }}}}</code></p>\n'
                              f'{m.group(1)}{{{{- end }}}}'), html)
    html = re.sub(r"[ \t]*<!--.*?-->\n?", "", html, flags=re.S)
    html = html.replace('src="favicon.svg"', 'src="/favicon.svg"')

    # Each picture becomes the shot partial. Only the hero's first loads eagerly (it's the
    # page's largest paint); every other shot, the hero's crossfade included, loads lazily.
    first = [sid == "hero"]

    def shot(m):
        eager = "true" if first[0] else "false"
        first[0] = False
        alt = m.group(2).replace('"', '\\"')
        return f'{{{{ partial "shot.html" (dict "name" "{m.group(1)}" "alt" "{alt}" "eager" {eager}) }}}}'
    html = PICTURE.sub(shot, html)
    left = [w for w in ("data-release", "shots/") if w in html]
    if left:
        sys.exit(f"error: #{sid} still has {', '.join(left)} after conversion; teach this script the new markup.")
    return html.strip("\n") + "\n"


def scope_one(s: str) -> str:
    """One selector, scoped to the home page: body becomes body.home, and html or :root
    (such as html { scroll-behavior:smooth }) becomes html:has(body.home)."""
    if s == "body":
        return "body.home"
    m = re.match(r"(html|:root)(?![\w-])(.*)", s, re.S)
    if m:
        return "html:has(body.home)" + m.group(2)
    return "body.home " + s.replace("footer.col", "footer")


def scope(text: str) -> str:
    rule = re.compile(r"(@keyframes[^{]*\{(?:[^{}]*\{[^{}]*\})*[^{}]*\})|([^{}@][^{}]*?)\{([^{}]*)\}|(@media[^{]*)\{((?:[^{}]*\{[^{}]*\})*[^{}]*)\}", re.S)
    out, pos = "", 0
    for m in rule.finditer(text):
        out += text[pos:m.start()]
        if m.group(1):
            out += m.group(1)  # keyframes are global and their steps aren't selectors
        elif m.group(4):
            out += m.group(4) + "{" + scope(m.group(5)) + "}"
        else:
            lead = re.match(r"\s*((?:/\*.*?\*/\s*)*)", m.group(2), re.S).group(0)
            sel = m.group(2)[len(lead):]
            parts = [s.strip() for s in sel.split(",")]
            sel = ", ".join(scope_one(s) for s in parts)
            out += lead + sel + " {" + m.group(3) + "}"
        pos = m.end()
    return out + text[pos:]


def build() -> dict[Path, str]:
    mock = MOCK.read_text()
    files = {}
    ids = []
    for html, sid in re.findall(r'(?s)(  <section[^>]*id="([a-z]+)".*?</section>)', mock):
        ids.append(sid)
        files[PARTIALS / f"{sid}.html"] = partial(html, sid)
    # A section whose id isn't plain lowercase letters (or that has none) would be skipped silently.
    if len(ids) != len(re.findall(r"(?m)^  <section\b", mock)):
        sys.exit("error: every top-level <section> needs an id of lowercase letters only (no hyphens or digits).")
    css = re.search(r"(?s)<style>(.*?)</style>", mock).group(1).split("/* Mock-only")[0]
    css = re.sub(r"(?s)^.*?\n\* \{ box-sizing:border-box; \}\n", "", css)
    files[CSS] = CSS_HEAD + scope(css).rstrip() + "\n"
    files[LAYOUT] = ('{{- /* The one-page site, one partial per section in the mock\'s order (tools/site-v2-sync.py). */ -}}\n'
                     '{{ define "head" }}\n<style>\n{{ (resources.Get "css/home.css").Content | safeCSS }}\n</style>\n{{ end }}\n'
                     '{{ define "header" }}<div class="stripe" aria-hidden="true"></div>{{ end }}\n'
                     '{{ define "main" }}\n<main class="col">\n'
                     f'{{{{ range slice {" ".join(chr(34) + i + chr(34) for i in ids)} }}}}\n'
                     '{{ partial (printf "home/%s.html" .) $ }}\n{{ end }}\n</main>\n{{ end }}\n')
    return files


def main() -> None:
    files = build()
    stale = [p for p in PARTIALS.glob("*.html") if p not in files]
    changed = [p for p, text in files.items() if not p.exists() or p.read_text() != text]
    if "--check" in sys.argv:
        for p in changed + stale:
            print(f"out of step: {p.relative_to(ROOT)}")
        sys.exit(1 if changed or stale else 0)
    for p in changed:
        p.write_text(files[p])
        print(f"wrote {p.relative_to(ROOT)}")
    for p in stale:
        p.unlink()
        print(f"removed {p.relative_to(ROOT)}")
    if not changed and not stale:
        print("in step with the mock")


if __name__ == "__main__":
    main()
