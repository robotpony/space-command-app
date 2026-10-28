import { lineContext } from "../../shared/src/lineOps";
import { boxState, syncCheckboxToggle } from "../../shared/src/tags";

/**
 * Clicking a box, pure. A click lands the cursor at a column; one inside a
 * line's `[ ]` (between the brackets) flips the box, and the tag write
 * that follows a toggle (tags.ts's syncCheckboxToggle: `#todo` ↔
 * `#todone`, nothing under a tagged heading) goes in with it, as the
 * plugin's checkbox sync does.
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

/** The line after clicking its box: flipped, with the tag write that follows. */
export function clickBox(lines: string[], line: number, path?: string): string | null {
  const text = lines[line];
  const state = boxState(text);
  const span = boxSpan(text);
  if (state === null || span === null) return null;
  const flipped = text.slice(0, span.open + 1) + (state ? " " : "x") + text.slice(span.open + 2);
  return syncCheckboxToggle(flipped, lineContext(lines, line, path)) ?? flipped;
}
