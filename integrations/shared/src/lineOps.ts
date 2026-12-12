/**
 * The editor's tag commands over lines, pure: which lines a command acts on
 * (the cursor's line, every item in a selection, or a tagged heading's
 * children) and the per-line write from tags.ts for each. Callers apply the
 * returned edits as one editor transaction, so one undo reverts them all.
 */

import { blockAtHeading, fencedLines, findBlock, headingLevel } from "./blocks";
import { sectionChildren } from "./blockOps";
import { fileKind, isFileKindLine, sectionKind, TagLevels, titleLine } from "./levels";
import { taskFileKind } from "./taskFiles";
import {
  boxState,
  completeLine,
  DONE_TAGS,
  hasAnyTag,
  isTriageItem,
  KIND_TAGS,
  LineContext,
  lineTags,
  readsAsDone,
  reopenLine,
  ItemKind,
  taggedHeadingKind,
  tagRole,
  TRIAGE_REFUSAL,
  WriteResult,
} from "./tags";

/** Where a command acts: the primary selection, 0-based lines. */
export interface Selection {
  fromLine: number;
  toLine: number;
  /** Column of the selection's end; a selection ending at column 0 leaves that line out. */
  toCh: number;
}

/**
 * The write-rule context for `line`: the kind it takes from above (its
 * tagged heading, else the file's bare kind line when it's a checkbox or
 * TODO line, else a well-known task file's kind when it's a checkbox line
 * outside a fence), and whether it's a heading with children. `path` is the
 * file's path, for the task-file rule; without it that rule is skipped. A
 * task file doesn't read `#triage`, so there a triage heading or file kind
 * gives way to the file's own. A line in a code fence is marked `fenced`.
 */
export function lineContext(lines: string[], line: number, path?: string): LineContext {
  const ctx = readContext(lines, line, path);
  // Fenced code is never an item: say so, for box sync to skip it.
  if (fencedLines(lines)[line]) return { ...ctx, fenced: true };
  const inheritedSnooze = inheritedSnoozeTag(lines, line);
  return inheritedSnooze ? { ...ctx, inheritedSnooze } : ctx;
}

/** The snooze tag a line without one of its own takes from its heading or file, if any. */
function inheritedSnoozeTag(lines: string[], line: number): string | undefined {
  if (lineTags(lines[line]).some((t) => tagRole(t) === "snooze")) return undefined;
  if (!/#(?:snooze|snoozed|future)\b/i.test(lines.join("\n"))) return undefined;
  return new TagLevels(lines).inherited(line, lines[line]).find((t) => tagRole(t) === "snooze");
}

function readContext(lines: string[], line: number, path?: string): LineContext {
  const inTaskFile = taskFileKind(path) !== null;
  const block = findBlock(lines, line);
  if (block?.headingLine === line) {
    // A title's kind tag covers the note's items, so it refuses like a heading with children.
    const titleKind = line === titleLine(lines) && taggedHeadingKind(lines[line]) !== null;
    return withTaskFile({ headingHasChildren: titleKind || sectionChildren(lines, block).length > 0 }, inTaskFile);
  }
  const read = (kind: ItemKind | null) => (kind === "triage" && inTaskFile ? null : kind);
  const headingKind = read(block ? sectionKind(lines, block.headingLine) : null);
  if (headingKind) return withTaskFile({ headingKind }, inTaskFile);
  const file = fileKind(lines);
  const kind = read(isFileKindLine(lines[line], file) ? file : null);
  if (kind) return withTaskFile({ headingKind: kind }, inTaskFile);
  const taskKind = isTaskFileBox(lines, line, path) ? taskFileKind(path) : null;
  return withTaskFile(taskKind ? { headingKind: taskKind } : {}, inTaskFile);
}

function withTaskFile(ctx: LineContext, inTaskFile: boolean): LineContext {
  return inTaskFile ? { ...ctx, inTaskFile } : ctx;
}

/** A checkbox line, outside a fence, in a well-known task file (`PLAN.md`, `TODO.md`, …), where boxes are items untagged. */
function isTaskFileBox(lines: string[], line: number, path?: string): boolean {
  return taskFileKind(path) !== null && boxState(lines[line]) !== null && !fencedLines(lines)[line];
}

/**
 * True for a line Space Command reads as an item: a kind tag of its own, a
 * child of a tagged heading, a checkbox or TODO line in a file with a
 * bare kind line, or a checkbox line in a well-known task file.
 */
function isItemLine(lines: string[], line: number, path?: string): boolean {
  if (headingLevel(lines[line])) return false;
  if (hasAnyTag(lines[line], [...KIND_TAGS, ...DONE_TAGS])) return true;
  const block = findBlock(lines, line);
  if (block && sectionChildren(lines, block).some((c) => c.line === line)) return true;
  const file = fileKind(lines);
  if (file !== null && isFileKindLine(lines[line], file)) return true;
  return isTaskFileBox(lines, line, path);
}

/**
 * Lines a tag command acts on:
 * - a selection over several lines: each item line in it (headings left
 *   out, so a block's priority isn't doubled onto its heading);
 * - the cursor on a tagged heading with children: those children, unless
 *   `headingItself` (Toggle focus: block focus goes on the heading, so done
 *   items drop out of it);
 * - otherwise the cursor's line.
 * With `anyLine`, a selection takes every non-blank, non-heading line
 * (Convert to tasks turns plain lines into items). `path` is the file's,
 * so a selection in a task file takes its untagged boxes.
 */
export function targetLines(
  lines: string[],
  sel: Selection,
  anyLine = false,
  headingItself = false,
  path?: string
): number[] {
  let last = sel.toLine;
  if (last > sel.fromLine && sel.toCh === 0) last--;
  const fenced = fencedLines(lines);

  if (last > sel.fromLine) {
    const out: number[] = [];
    for (let i = sel.fromLine; i <= last; i++) {
      if (fenced[i] || lines[i].trim() === "" || headingLevel(lines[i])) continue;
      if (anyLine || isItemLine(lines, i, path)) out.push(i);
    }
    return out;
  }

  const line = sel.fromLine;
  const block = blockAtHeading(lines, line);
  if (block && sectionKind(lines, line) && !headingItself) {
    const children = sectionChildren(lines, block);
    if (children.length > 0) return children.map((c) => c.line);
  }
  return [line];
}

/** One line's replacement. */
export interface LineChange {
  line: number;
  text: string;
}

export interface OpResult {
  changes: LineChange[];
  /** Why the first refused line was refused, when nothing changed. */
  reason?: string;
}

export type LineOp = (line: string, ctx: LineContext) => WriteResult;

/**
 * Runs `op` on each target line; refused lines are skipped, triage lines
 * among them (Space Command sorts those). `path` is the file's, for `lineContext`.
 */
export function applyOp(lines: string[], targets: number[], op: LineOp, path?: string): OpResult {
  const changes: LineChange[] = [];
  let reason: string | undefined;
  for (const line of targets) {
    const ctx = lineContext(lines, line, path);
    const result = isTriageItem(lines[line], ctx)
      ? TRIAGE_REFUSAL
      : op(lines[line], ctx);
    if (result.ok) {
      if (result.line !== lines[line]) changes.push({ line, text: result.line });
    } else {
      reason ??= result.reason;
    }
  }
  return changes.length > 0 ? { changes } : { changes, reason: reason ?? "Nothing to change." };
}

/**
 * A toggle over several lines picks one direction: on for every line
 * when any is off, else off for all. `isOn` reads a line; `on`/`off` write.
 */
export function applyToggle(
  lines: string[],
  targets: number[],
  isOn: (line: string, ctx: LineContext) => boolean,
  on: LineOp,
  off: LineOp,
  path?: string
): OpResult {
  const anyOff = targets.some((t) => !isOn(lines[t], lineContext(lines, t, path)));
  const pending = anyOff ? targets.filter((t) => !isOn(lines[t], lineContext(lines, t, path))) : targets;
  return applyOp(lines, pending, anyOff ? on : off, path);
}

/** Mark done / reopen: done when any target is open, else reopen them all. */
export function toggleDone(lines: string[], targets: number[], path?: string): OpResult {
  return applyToggle(lines, targets, (line) => readsAsDone(line), completeLine, (line) => reopenLine(line), path);
}

/** Toggle focus or snooze across targets, one direction for all. */
export function toggleTag(
  lines: string[],
  targets: number[],
  isOn: (line: string) => boolean,
  toggle: LineOp,
  path?: string
): OpResult {
  return applyToggle(lines, targets, (line) => isOn(line), toggle, toggle, path);
}
