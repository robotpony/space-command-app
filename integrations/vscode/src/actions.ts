import { completeAllInBlock, LineEdit, taggedBlockAt } from "../../shared/src/blockOps";
import { applyOp, applyToggle, LineChange, lineContext, LineOp, OpResult, Selection, targetLines, toggleDone } from "../../shared/src/lineOps";
import {
  CalendarDay,
  convertLineToTask,
  isFocused,
  isSnoozedItem,
  makeTaskFromIdea,
  PRIORITY_TAGS,
  readsAsDone,
  setPriority,
  snoozeUntil,
  tidyTags,
  toggleFocus,
  toggleSnooze,
} from "../../shared/src/tags";

/**
 * The tag commands, pure: each takes the document's lines and the selection
 * and returns the line changes, or why nothing changed. The rules are
 * Space Command's, from integrations/shared/ (lineOps.ts, tags.ts), and
 * match Space Command for Obsidian's TagCommands.ts command for command.
 */

export interface TagAction {
  /** Command id, after `spaceCommand.`. */
  id: string;
  title: string;
  /** `path` is the file's, so a task file's untagged boxes count (taskFiles.ts). */
  run: (lines: string[], targets: number[], path?: string) => OpResult;
  /** Convert to tasks also takes plain lines in a selection. */
  anyLine?: boolean;
  /** Refuses on a tagged heading with children instead of acting on them. */
  refuseOnHeading?: string;
  /** On a tagged heading with children, acts on the heading, not the children. */
  headingItself?: boolean;
}

const op = (fn: LineOp) => (lines: string[], targets: number[], path?: string) => applyOp(lines, targets, fn, path);

export const ACTIONS: TagAction[] = [
  {
    id: "toggleDone", title: "Mark Done or Reopen", run: toggleDone,
    // Never a whole block from its heading; ideas under it would be let go too.
    refuseOnHeading: "Complete the items under this heading one by one, or run Complete All Under Heading.",
  },
  {
    id: "toggleFocus", title: "Toggle Focus", headingItself: true,
    run: (lines, targets, path) => applyToggle(lines, targets, isFocused, toggleFocus, toggleFocus, path),
  },
  {
    id: "toggleSnooze", title: "Toggle Snooze",
    run: (lines, targets, path) => applyToggle(lines, targets, isSnoozedItem, toggleSnooze, toggleSnooze, path),
  },
  ...PRIORITY_TAGS.map((_tag, p): TagAction => ({
    id: `setPriority${p}`, title: `Set Priority P${p}`, run: op((line) => setPriority(line, p)),
  })),
  { id: "removePriority", title: "Remove Priority", run: op((line) => setPriority(line, null)) },
  { id: "convertToTasks", title: "Convert to Tasks", run: op(convertLineToTask), anyLine: true },
  { id: "makeTaskFromIdea", title: "Make Task from Idea", run: op(makeTaskFromIdea) },
  { id: "tidyTags", title: "Tidy Tags", run: op((line) => tidyTags(line)) },
];

/**
 * Snooze Until…'s write for the day chosen (null: No Date, a bare
 * `#snooze`), over the same lines as Toggle Snooze. Not in ACTIONS: the
 * command asks for the day first (SnoozeUntil.ts).
 */
export function snoozeUntilAction(day: CalendarDay | null): TagAction {
  return { id: "snoozeUntil", title: "Snooze Until…", run: op((line, ctx) => snoozeUntil(line, day, ctx)) };
}

export type ActionResult = { changes: LineChange[] } | { message: string };

/** Runs `action` over the selection: the lines to replace, or what to tell the user. */
export function runAction(lines: string[], sel: Selection, action: TagAction, path?: string): ActionResult {
  const targets = targetLines(lines, sel, action.anyLine, action.headingItself, path);
  if (action.refuseOnHeading && sel.fromLine === sel.toLine && !targets.includes(sel.fromLine)) {
    return { message: action.refuseOnHeading };
  }
  const result = action.run(lines, targets, path);
  if (result.changes.length === 0) return { message: result.reason ?? "Nothing to change." };
  return { changes: result.changes };
}

/** Complete All Under Heading: the open tasks in the tagged block at `line`. */
export function completeAllAt(lines: string[], line: number): { edit: LineEdit } | { message: string } {
  const block = taggedBlockAt(lines, line);
  if (!block) return { message: "The cursor isn't under a tagged heading." };
  const edit = completeAllInBlock(lines, block);
  return edit ? { edit } : { message: "No open tasks under this heading." };
}

/** One ⌘. action: what it says and the lines it replaces. */
export interface QuickAction {
  title: string;
  changes: LineChange[];
}

/** The lightbulb's actions, in this order; each named for what it will do on these lines. */
const QUICK: { id: string; title: (lines: string[], targets: number[]) => string }[] = [
  { id: "toggleDone", title: (lines, t) => (t.every((i) => readsAsDone(lines[i])) ? "Reopen" : "Mark Done") },
  { id: "toggleFocus", title: (lines, t) => (t.every((i) => isFocused(lines[i])) ? "Remove Focus" : "Focus") },
  {
    id: "toggleSnooze",
    title: (lines, t) => (t.every((i) => isSnoozedItem(lines[i], lineContext(lines, i))) ? "Remove Snooze" : "Snooze"),
  },
  ...PRIORITY_TAGS.map((_tag, p) => ({ id: `setPriority${p}`, title: () => `Priority P${p}` })),
  { id: "removePriority", title: () => "Remove Priority" },
  { id: "makeTaskFromIdea", title: () => "Make Task from Idea" },
];

/**
 * The ⌘. actions for the selection: offered only on an item Space Command
 * reads (one Mark Done or Reopen would change, or a tagged heading's
 * items), and only those that would change something, so P1 isn't offered
 * on a line that's already P1.
 */
export function quickActions(lines: string[], sel: Selection, path?: string): QuickAction[] {
  if (!isItemSelection(lines, sel, path)) return [];
  const out: QuickAction[] = [];
  for (const quick of QUICK) {
    const a = action(quick.id);
    const result = runAction(lines, sel, a, path);
    if (!("changes" in result)) continue;
    out.push({ title: quick.title(lines, targetLines(lines, sel, a.anyLine, a.headingItself, path)), changes: result.changes });
  }
  return out;
}

/**
 * True when the selection is on an item Space Command reads (one Mark Done
 * or Reopen would change) or on a tagged heading with items. Where the
 * lightbulb shows, and where ⌘↩ and ⌥⌘F are Space Command's.
 */
export function isItemSelection(lines: string[], sel: Selection, path?: string): boolean {
  return "changes" in runAction(lines, sel, action("toggleDone"), path) || targetLines(lines, sel, false, false, path).some((t) => t !== sel.fromLine);
}

function action(id: string): TagAction {
  const found = ACTIONS.find((a) => a.id === id);
  if (!found) throw new Error(`No action ${id}`);
  return found;
}
