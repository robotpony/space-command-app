import { fencedLines } from "../../shared/src/blocks";
import { lineContext } from "../../shared/src/lineOps";
import { boxState, syncCheckboxToggle } from "../../shared/src/tags";

/**
 * Clicking a box, pure. A click lands the cursor at a column; one inside a
 * line's `[ ]` (between the brackets) flips the box, and the tag write
 * that follows a toggle (tags.ts's syncCheckboxToggle: `#todo` ↔
 * `#todone`, nothing under a tagged heading) goes in with it, as the
 * plugin's checkbox sync does. A box in a code fence is code, never an
 * item: clicking it does nothing.
 */

const BOX = /^(\s*(?:[-*+]|\d+[.)])\s+)\[([ xX])\]/;

/** Columns of a line's box: `open` is the `[`, `close` just after the `]`; null without one. */
export function boxSpan(line: string): { open: number; close: number } | null {
  const match = line.match(BOX);
  if (!match) return null;
  const open = match[1].length;
  return { open, close: open + 3 };
}

/** True when a click that put the cursor at `ch` was on the box itself. */
export function isBoxClick(line: string, ch: number): boolean {
  const span = boxSpan(line);
  return span !== null && ch > span.open && ch < span.close;
}

/** Per line, whether it has a box to click: a box outside any code fence. */
export function clickableBoxes(lines: string[]): ({ open: number; close: number } | null)[] {
  const fenced = fencedLines(lines);
  return lines.map((text, i) => (fenced[i] ? null : boxSpan(text)));
}

/** The line after clicking its box: flipped, with the tag write that follows. Null in a code fence. */
export function clickBox(lines: string[], line: number, path?: string): string | null {
  const text = lines[line];
  if (fencedLines(lines)[line]) return null;
  const state = boxState(text);
  const span = boxSpan(text);
  if (state === null || span === null) return null;
  const flipped = text.slice(0, span.open + 1) + (state ? " " : "x") + text.slice(span.open + 2);
  return syncCheckboxToggle(flipped, lineContext(lines, line, path)) ?? flipped;
}

/**
 * The tag write after a box was typed into, or null. `line` is the line
 * after the edit, and `from`–`to` the columns the edit's new text covers;
 * only an edit inside the box counts, so typing a tag after a ticked box is
 * left as typed. Null when the box and the tag already agree, and in a
 * code fence (syncCheckboxToggle skips fenced lines).
 */
export function typedBoxSync(lines: string[], line: number, from: number, to: number, path?: string): string | null {
  const text = lines[line];
  const span = boxSpan(text);
  if (!span || from < span.open + 1 || to > span.close - 1) return null;
  const rewritten = syncCheckboxToggle(text, lineContext(lines, line, path));
  return rewritten !== null && rewritten !== text ? rewritten : null;
}
