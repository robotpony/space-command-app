/**
 * Tags at the block and file levels, as Space Command 0.116.0 reads them
 * (TagLevels.swift and TaggedLinesParser.swift; CLAUDE.md › Tag system):
 *
 * - File level: the first `#` title heading's tags and the tags on a bare
 *   tag line (nothing but tags, at the margin, not a list item). A project
 *   tag there puts every item under that project; `#p0`–`#p4` and
 *   `#snooze` cover every item without its own.
 * - Block level: `#p0`–`#p4` and `#snooze` on any later heading cover its
 *   section, subsections included, the nearest heading winning.
 * - A bare `#todo`, `#idea`, `#principle` or `#triage` line, or one on the
 *   first `#` title, gives the file a kind: every checkbox line and every
 *   line marked TODO is then an item of that kind, never prose, and never a
 *   plain bullet except an outer one in a `#triage` file (question 34). The
 *   title then opens no section and isn't an item; a later heading's kind
 *   tag is still a block's (question 110).
 * - `#focus` and kind tags aren't handed down.
 *
 * Pure: `string[]` lines, 0-based line numbers. Reading never writes.
 */

import { headingLevel, listIndent } from "./blocks";
import { nonBodyLines } from "./landing";
import {
  boxState,
  DONE_TAGS,
  findTags,
  hasAnyTag,
  isTodoMarked,
  ItemKind,
  lineContent,
  lineTags,
  ownKind,
  TagRole,
  taggedHeadingKind,
  tagRole,
} from "./tags";

/** The first `#` heading outside code and front matter: the note's title, or -1. */
export function titleLine(lines: string[], skip = nonBodyLines(lines)): number {
  for (let i = 0; i < lines.length; i++) if (!skip[i] && headingLevel(lines[i]) === 1) return i;
  return -1;
}

/**
 * Kind of the section the heading at `headingLine` opens, or null: its
 * kind tag, unless it's the title, whose kind tag is the file's.
 */
export function sectionKind(lines: string[], headingLine: number): ItemKind | null {
  const kind = taggedHeadingKind(lines[headingLine] ?? "");
  return kind && headingLine !== titleLine(lines) ? kind : null;
}

/** A line of nothing but tags, at the margin: `#scorekeep #p1` (TagLevels.isBare). */
export function isBareTagLine(line: string): boolean {
  if (!line.startsWith("#") || headingLevel(line) || listIndent(line) >= 0) return false;
  const tags = findTags(line);
  if (tags.length === 0) return false;
  let rest = line;
  for (const tag of [...tags].reverse()) rest = rest.slice(0, tag.from) + rest.slice(tag.to);
  return rest.trim() === "";
}

function isFileLevel(role: TagRole): boolean {
  return role === "priority" || role === "snooze" || role === "category";
}

function isBlockLevel(role: TagRole): boolean {
  return role === "priority" || role === "snooze";
}

/** Whether `have` already settles what `tag` says: any priority for a priority, a snooze for a snooze, the same project tag. */
function covers(have: readonly string[], tag: string): boolean {
  const role = tagRole(tag);
  return have.some((h) => {
    const r = tagRole(h);
    if (role === "priority" || role === "snooze") return r === role;
    return role === "category" && h === tag;
  });
}

/** The kind the title or a bare kind-tag line gives the file, the first of them, or null (TaggedLinesParser's fileKind). */
export function fileKind(lines: string[], skip = nonBodyLines(lines)): ItemKind | null {
  const title = titleLine(lines, skip);
  for (let i = 0; i < lines.length; i++) {
    if (skip[i] || (i !== title && !isBareTagLine(lines[i]))) continue;
    const kind = ownKind(lines[i]) ?? (hasAnyTag(lines[i], DONE_TAGS) ? "task" : null);
    if (kind) return kind;
  }
  return null;
}

/**
 * True for a line the file's kind makes an item: a checkbox line or a line
 * marked TODO, with text. A `#triage` file's outer plain bullets count too:
 * it's the one kind whose file level takes them (the user, 2026-10-29,
 * question 34); a nested one is a note on its item (kindFromFile).
 */
export function isFileKindLine(line: string, kind: ItemKind | null = null): boolean {
  if (headingLevel(line)) return false;
  const bullet = kind === "triage" && listIndent(line) === 0;
  if (boxState(line) === null && !isTodoMarked(line) && !bullet) return false;
  const words = lineContent(line).split(/\s+/).filter((w) => w !== "");
  const tags = new Set(lineTags(line));
  return words.some((w) => !tags.has(w.toLowerCase()));
}

/** What each line takes from the levels above it (TagLevels). */
export class TagLevels {
  /** The file's own: from its title heading and bare tag lines. */
  readonly file: string[] = [];
  /** Headings below the title that carry a priority or a snooze. */
  private blocks: { line: number; level: number; end: number; tags: string[] }[] = [];

  constructor(lines: string[], skip = nonBodyLines(lines)) {
    let title = false;
    const open: { line: number; level: number; tags: string[] }[] = [];
    const close = (level: number, at: number) => {
      while (open.length > 0 && open[open.length - 1].level >= level) {
        const last = open.pop()!;
        if (last.tags.length > 0) this.blocks.push({ ...last, end: at });
      }
    };
    for (let i = 0; i < lines.length; i++) {
      if (skip[i]) continue;
      const level = headingLevel(lines[i]);
      if (level) {
        close(level, i);
        const tags = lineTags(lines[i]);
        if (level === 1 && !title) {
          title = true;
          this.file.push(...tags.filter((t) => isFileLevel(tagRole(t))));
          continue;
        }
        open.push({ line: i, level, tags: tags.filter((t) => isBlockLevel(tagRole(t))) });
      } else if (isBareTagLine(lines[i])) {
        this.file.push(...lineTags(lines[i]).filter((t) => isFileLevel(tagRole(t))));
      }
    }
    close(1, lines.length);
  }

  /** The tags `line` (its text `text`) takes from above, nearest first, leaving out a role it has already. */
  inherited(line: number, text: string): string[] {
    const enclosing = this.blocks
      .filter((b) => b.line < line && line < b.end)
      .sort((a, b) => b.level - a.level);
    const have = lineTags(text);
    const added: string[] = [];
    for (const tag of [...enclosing.flatMap((b) => b.tags), ...this.file]) {
      if (covers(have, tag)) continue;
      have.push(tag);
      added.push(tag);
    }
    return added;
  }

  /** The line's own tags plus what it inherits. */
  tags(line: number, text: string): string[] {
    return [...lineTags(text), ...this.inherited(line, text)];
  }
}
