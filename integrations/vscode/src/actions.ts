import { completeAllInBlock, LineEdit, taggedBlockAt } from "../../shared/src/blockOps";
import { applyOp, applyToggle, LineChange, LineOp, OpResult, Selection, targetLines, toggleDone } from "../../shared/src/lineOps";
import {
  convertLineToTask,
  isFocused,
  isSnoozed,
  makeTaskFromIdea,
  PRIORITY_TAGS,
  setPriority,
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
  run: (lines: string[], targets: number[]) => OpResult;
  /** Convert to tasks also takes plain lines in a selection. */
  anyLine?: boolean;
  /** Refuses on a tagged heading with children instead of acting on them. */
  refuseOnHeading?: string;
  /** On a tagged heading with children, acts on the heading, not the children. */
  headingItself?: boolean;
}

const op = (fn: LineOp) => (lines: string[], targets: number[]) => applyOp(lines, targets, fn);

export const ACTIONS: TagAction[] = [
  {
    id: "toggleDone", title: "Mark Done or Reopen", run: toggleDone,
    // Never a whole block from its heading; ideas under it would be let go too.
    refuseOnHeading: "Complete the items under this heading one by one, or run Complete All Under Heading.",
  },
  {
    id: "toggleFocus", title: "Toggle Focus", headingItself: true,
    run: (lines, targets) => applyToggle(lines, targets, isFocused, toggleFocus, toggleFocus),
  },
  {
    id: "toggleSnooze", title: "Toggle Snooze",
    run: (lines, targets) => applyToggle(lines, targets, isSnoozed, toggleSnooze, toggleSnooze),
  },
  ...PRIORITY_TAGS.map((_tag, p): TagAction => ({
    id: `setPriority${p}`, title: `Set Priority P${p}`, run: op((line) => setPriority(line, p)),
  })),
  { id: "removePriority", title: "Remove Priority", run: op((line) => setPriority(line, null)) },
  { id: "convertToTasks", title: "Convert to Tasks", run: op(convertLineToTask), anyLine: true },
  { id: "makeTaskFromIdea", title: "Make Task from Idea", run: op(makeTaskFromIdea) },
  { id: "tidyTags", title: "Tidy Tags", run: op((line) => tidyTags(line)) },
];

export type ActionResult = { changes: LineChange[] } | { message: string };

/** Runs `action` over the selection: the lines to replace, or what to tell the user. */
export function runAction(lines: string[], sel: Selection, action: TagAction): ActionResult {
  const targets = targetLines(lines, sel, action.anyLine, action.headingItself);
  if (action.refuseOnHeading && sel.fromLine === sel.toLine && !targets.includes(sel.fromLine)) {
    return { message: action.refuseOnHeading };
  }
  const result = action.run(lines, targets);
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
