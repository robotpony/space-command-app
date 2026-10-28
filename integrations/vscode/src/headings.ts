import { blockAtHeading, headingLevel } from "../../shared/src/blocks";
import { hasCheckbox, headingProgress, LineEdit, sortableBlockAt, sortBlock } from "../../shared/src/blockOps";
import { fileKind, sectionKind, TagLevels } from "../../shared/src/levels";
import { taskFileKind } from "../../shared/src/taskFiles";

/**
 * What shows over a heading, pure: its progress (task items done of all,
 * as Space Command counts), and whether Sort and Complete All apply. The
 * same headings as the plugin's sort button and progress widget
 * (HeaderSortExtension.ts): a tagged heading, or in a well-known task file
 * or a file with a bare `#todo` line, any heading with a box under it.
 */
export interface HeadingInfo {
  line: number;
  progress: { done: number; total: number } | null;
  sortable: boolean;
  /** It has open tasks for Complete All. */
  open: boolean;
}

/** A heading with at least two child lines, in a task kind's section (the plugin's isSortableHeading). */
function isSortable(lines: string[], line: number, inTaskFile: boolean): boolean {
  const tagged = sectionKind(lines, line) === "task";
  if (!tagged && !inTaskFile) return false;
  const block = blockAtHeading(lines, line);
  if (!block || (!tagged && !hasCheckbox(lines, block))) return false;
  let children = 0;
  for (let i = block.headingLine + 1; i < block.end; i++) {
    if (lines[i].trim() !== "" && ++children >= 2) return true;
  }
  return false;
}

export function headingInfo(lines: string[], path?: string | null): HeadingInfo[] {
  const inTaskFile = (taskFileKind(path) ?? fileKind(lines)) === "task";
  const levels = new TagLevels(lines);
  const out: HeadingInfo[] = [];
  for (let line = 0; line < lines.length; line++) {
    if (!headingLevel(lines[line])) continue;
    if (!inTaskFile && !sectionKind(lines, line)) continue;
    const progress = headingProgress(lines, line, levels);
    const sortable = isSortable(lines, line, inTaskFile);
    if (!progress && !sortable) continue;
    out.push({ line, progress, sortable, open: progress !== null && progress.done < progress.total });
  }
  return out;
}

/** Sort for the block at `line`: the edit, or why there's nothing to do. */
export function sortAt(lines: string[], line: number, path?: string | null): { edit: LineEdit } | { message: string } {
  const block = sortableBlockAt(lines, line, path);
  if (!block) return { message: "The cursor isn't under a tagged heading." };
  const edit = sortBlock(lines, block);
  return edit ? { edit } : { message: "Already sorted." };
}

/** "3 of 5", for a heading's progress. */
export function progressLabel({ done, total }: { done: number; total: number }): string {
  return `${done} of ${total}`;
}

