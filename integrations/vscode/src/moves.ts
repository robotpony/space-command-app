import { appendMoved, cutForMove, isMovableLine, LineEdit } from "../../shared/src/blockOps";

/**
 * Quick Add TODO and Move TODO to Another File, pure, as in Space Command
 * for Obsidian (main.ts): the rules for what moves and how it lands in the
 * target are shared's (blockOps.ts).
 */

/** Quick Add on `line`: a blank line becomes a new task; any other line gets `#todo` at its end. */
export function quickAdd(line: string): { text: string; cursor: number } {
  if (line.trim() === "") return { text: `${line}- [ ] #todo `, cursor: line.length + 6 };
  const trimmed = line.replace(/\s+$/, "");
  return { text: `${trimmed} #todo`, cursor: trimmed.length + 6 };
}

export interface MovePlan {
  /** The cut in the source. */
  edit: LineEdit;
  /** The target's whole text after the move. */
  target: string;
  /** Lines moved besides the first (sub-items, or a heading's block). */
  extra: number;
}

/** The move of `line` into a target whose text is `target`, or why it can't go. */
export function planMove(lines: string[], line: number, target: string): MovePlan | { message: string } {
  if (!isMovableLine(lines, line)) return { message: "The cursor isn't on a task, an idea or a tagged heading." };
  const cut = cutForMove(lines, line);
  if (!cut) return { message: "Nothing to move on this line." };
  return { edit: cut.edit, target: appendMoved(target, cut.moved, cut.isBlock), extra: cut.moved.length - 1 };
}

export { isMovableLine };

/** The order Move offers files in: recent targets first, then open files, then the rest by path; never the source. */
export function moveTargets(source: string, recent: string[], open: string[], all: string[]): string[] {
  const out: string[] = [];
  const seen = new Set([source]);
  for (const path of [...recent, ...open, ...[...all].sort((a, b) => a.localeCompare(b))]) {
    if (seen.has(path)) continue;
    seen.add(path);
    out.push(path);
  }
  return out;
}
