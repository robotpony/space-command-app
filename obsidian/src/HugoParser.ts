/**
 * Pure, string-in parsing for title-based wiki links in a Hugo vault (see
 * HugoTitleLinks.ts): which config files mark the vault root as a Hugo
 * site, the one config key needed (`contentDir`), and the link-title
 * normalization rule.
 *
 * No `fs` here — so `hugoParser.test.ts` can exercise everything directly.
 * There is no YAML/TOML parser dependency in this plugin; these are
 * hand-rolled regex extractors, not general parsers.
 */

export interface ParsedHugoConfig {
  contentDir: string;
}

const DEFAULT_CONTENT_DIR = "content";

/**
 * Vault-relative config paths that mark the vault root as a Hugo site, in
 * priority order: modern Hugo (v0.109+) prefers `hugo.*` over the older
 * `config.*` naming, and hugo.toml before hugo.yaml/yml mirrors what
 * `hugo new site` scaffolds by default. The newer `config/_default/`
 * layout is checked only after every root-level name.
 */
export const HUGO_CONFIG_CANDIDATES: readonly string[] = (() => {
  const names = ["hugo.toml", "hugo.yaml", "hugo.yml", "config.toml", "config.yaml", "config.yml"];
  return [...names, ...names.map((name) => `config/_default/${name}`)];
})();

/**
 * Extracts `contentDir` from a Hugo site config file's raw text — TOML
 * (`contentDir = "..."`) or YAML (`contentDir: ...`), whichever the file
 * turns out to be; tries both patterns rather than requiring the caller to
 * know the dialect up front. Defaults to Hugo's own default, `"content"`,
 * when the key isn't set (the common case — most sites never override it).
 */
export function parseHugoConfig(content: string): ParsedHugoConfig {
  const tomlMatch = content.match(/^\s*contentDir\s*=\s*["']([^"']+)["']/m);
  if (tomlMatch) return { contentDir: tomlMatch[1] };

  const yamlMatch = content.match(/^\s*contentDir\s*:\s*["']?([^"'\r\n]+?)["']?\s*$/m);
  if (yamlMatch) return { contentDir: yamlMatch[1].trim() };

  return { contentDir: DEFAULT_CONTENT_DIR };
}

/**
 * A config's `contentDir` as a vault-relative prefix ("" for the vault
 * root, no leading `./` or trailing slash), or null when it points outside
 * the vault (absolute, or climbing out with `..`).
 */
export function vaultContentPrefix(contentDir: string): string | null {
  if (contentDir.startsWith("/") || /^[A-Za-z]:[\\/]/.test(contentDir)) return null;
  const parts: string[] = [];
  for (const part of contentDir.split(/[\\/]+/)) {
    if (!part || part === ".") continue;
    if (part === "..") {
      if (parts.length === 0) return null;
      parts.pop();
    } else {
      parts.push(part);
    }
  }
  return parts.join("/");
}

/**
 * Normalizes a wiki-link target or page title for title-based link matching
 * (see HugoTitleLinks.ts). Mirrors the site-side rule in a Hugo wiki-link
 * render hook (Fugu's `_markup/render-link.html`): lowercase, collapse any
 * run of non-`[a-z0-9]` characters to one space, trim — so a link that
 * resolves on the site resolves in Obsidian too. Keep the two in step.
 */
export function normalizeLinkTitle(text: string): string {
  return text.toLowerCase().replace(/[^a-z0-9]+/g, " ").trim();
}

/** True for a root-relative site path (`/blog/a-post/`), not a protocol-relative URL (`//host/…`). */
export function isSitePath(linkpath: string): boolean {
  return linkpath.startsWith("/") && !linkpath.startsWith("//");
}

/**
 * A site path in one comparable form: no query or fragment, %-escapes
 * decoded, lowercase, spaces as hyphens (as Hugo urlizes paths), single
 * slashes, a leading slash, and a trailing one unless the last segment has
 * an extension (`/index.xml`).
 */
export function normalizeSitePath(path: string): string {
  let p = path.split(/[?#]/)[0];
  try {
    p = decodeURIComponent(p);
  } catch {
    // A stray % stays as written.
  }
  p = ("/" + p.toLowerCase().replace(/\s+/g, "-")).replace(/\/{2,}/g, "/");
  const last = p.slice(p.lastIndexOf("/") + 1);
  return last === "" || last.includes(".") ? p : p + "/";
}

/** The front-matter keys that move a page's URL. */
export interface PageUrlFrontmatter {
  url?: unknown;
  slug?: unknown;
}

/**
 * The site path Hugo builds for a content page, from its path under the
 * content dir, with Hugo's default URL rules (no `[permalinks]` config):
 * front-matter `url` wins outright; a section's `_index.md` is its folder;
 * a leaf bundle's `index.md` is its folder's path with the folder name, and
 * any other page its folder's path with its file name, either replaced by
 * front-matter `slug`. Null for a non-Markdown file.
 */
export function hugoPageUrl(contentPath: string, frontmatter: PageUrlFrontmatter = {}): string | null {
  if (!contentPath.endsWith(".md")) return null;
  if (typeof frontmatter.url === "string" && frontmatter.url.trim()) return normalizeSitePath(frontmatter.url.trim());
  const dirs = contentPath.split("/");
  const file = dirs.pop() as string;
  if (file === "_index.md") return normalizeSitePath(dirs.join("/") + "/");
  const name = file === "index.md" ? dirs.pop() : file.slice(0, -3);
  if (name === undefined) return "/";
  const slug = typeof frontmatter.slug === "string" && frontmatter.slug.trim() ? frontmatter.slug.trim() : name;
  return normalizeSitePath([...dirs, slug].join("/") + "/");
}

/** A page's root-relative `aliases` (Hugo's redirect URLs), normalized; relative ones are skipped. */
export function hugoPageAliases(aliases: unknown): string[] {
  const list = Array.isArray(aliases) ? aliases : typeof aliases === "string" ? [aliases] : [];
  return list.filter((a): a is string => typeof a === "string" && isSitePath(a.trim())).map((a) => normalizeSitePath(a.trim()));
}
