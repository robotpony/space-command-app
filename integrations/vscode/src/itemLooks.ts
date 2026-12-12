import { headingLevel } from "../../shared/src/blocks";
import { nonBodyLines } from "../../shared/src/landing";
import { lineContext } from "../../shared/src/lineOps";
import { findTags, isFocused, isTriageItem, readsAsDone, snoozeTagHolds, tagRole, triageRecord } from "../../shared/src/tags";

/**
 * How Space Command's items look in the editor, pure: each tag as a chip
 * in its role's colour (the app's TagChip.colours), a done line dimmed and
 * struck (a sorted triage line too), and a gutter mark for a focus or `#p0`. Reading only. Fenced
 * code and front matter are never items, so they get none of it.
 */

/** A chip's look, by role: TagChip.colours. Every tag on a done line is `done`. */
export type ChipLook = "p0" | "p1" | "p2" | "p3" | "p4" | "idea" | "triage" | "fail" | "snooze" | "plain" | "done";

export interface Span {
  line: number;
  from: number;
  to: number;
}

export interface Looks {
  chips: (Span & { look: ChipLook })[];
  /** A done item's text, after its list marker and box. */
  done: Span[];
  gutter: { line: number; mark: "focus" | "p0" }[];
}

const LIST_START = /^\s*(?:[-*+]|\d+[.)])\s+(?:\[.\]\s+)?/;

/**
 * A tag's chip look by its role. A dated snooze whose day has come (at
 * `now`) is a record, drawn plain, not as a snooze.
 */
export function chipLook(name: string, now: Date = new Date()): ChipLook {
  switch (tagRole(name)) {
    case "priority": return name.slice(1) as ChipLook;
    case "idea": return "idea";
    case "triage": return "triage";
    case "fail": return "fail";
    case "snooze": return snoozeTagHolds(name, now) ? "snooze" : "plain";
    default: return "plain";
  }
}

/**
 * Done, as Space Command reads it: a struck line, a checked box or a done
 * tag, or a triage line carrying its record (` → Phase 25`, ` → Future`).
 * `path` is the file's, since a task file doesn't read `#triage`.
 */
export function readsAsDoneIn(lines: string[], line: number, path?: string): boolean {
  const text = lines[line];
  if (readsAsDone(text)) return true;
  return triageRecord(text) !== null && isTriageItem(text, lineContext(lines, line, path));
}

export function lineLooks(lines: string[], path?: string, now: Date = new Date()): Looks {
  const skip = nonBodyLines(lines);
  const looks: Looks = { chips: [], done: [], gutter: [] };
  for (let line = 0; line < lines.length; line++) {
    if (skip[line]) continue;
    const text = lines[line];
    const tags = findTags(text);
    const listStart = text.match(LIST_START);
    const done = !headingLevel(text) && (listStart !== null || tags.length > 0) && readsAsDoneIn(lines, line, path);
    for (const { name, from, to } of tags) looks.chips.push({ line, from, to, look: done ? "done" : chipLook(name, now) });
    if (done) {
      const from = listStart ? listStart[0].length : text.length - text.trimStart().length;
      if (from < text.length) looks.done.push({ line, from, to: text.length });
      continue;
    }
    if (isFocused(text)) looks.gutter.push({ line, mark: "focus" });
    else if (tags.some((t) => t.name === "#p0")) looks.gutter.push({ line, mark: "p0" });
  }
  return looks;
}
