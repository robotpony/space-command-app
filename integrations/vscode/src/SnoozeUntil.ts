import * as vscode from "vscode";
import { runAction, snoozeUntilAction } from "./actions";
import { documentLines, filePath, isMarkdown, notify } from "./editor";
import {
  addDays,
  CalendarDay,
  dayOf,
  dayStart,
  formatDay,
  pickedDay,
  SNOOZE_LENGTHS,
  snoozeLengthDay,
} from "../../shared/src/tags";

/**
 * Snooze Until…: Tomorrow, In a Week, In a Month, Pick a Date… and No
 * Date, as Space Command's Snooze menus list them, in a Quick Pick. Writes
 * `#snooze/<day>` (or a bare `#snooze`) over the lines Toggle Snooze acts
 * on, in one edit. From the command palette and the ⌘. quick actions.
 */

/** "Sat, Dec 13", as the app's menus show a day. */
function dayText(day: CalendarDay): string {
  return dayStart(day).toLocaleDateString(undefined, { weekday: "short", month: "short", day: "numeric" });
}

type Pick = vscode.QuickPickItem & { day?: CalendarDay | null; pick?: true };

async function chooseDay(): Promise<CalendarDay | null | undefined> {
  const now = new Date();
  const items: Pick[] = [];
  for (const { length, title } of SNOOZE_LENGTHS) {
    const day = snoozeLengthDay(length, now);
    if (length === "none") items.push({ label: "Pick a Date…", description: "A day from tomorrow on", pick: true });
    items.push({ label: title, description: day ? dayText(day) : "Until you unsnooze it", day });
  }
  const chosen = await vscode.window.showQuickPick(items, { title: "Snooze Until", placeHolder: "Snooze until…" });
  if (!chosen) return undefined;
  if (!chosen.pick) return chosen.day ?? null;
  const text = await vscode.window.showInputBox({
    title: "Snooze Until",
    prompt: "The day it shows again, as 2026-12-20",
    value: formatDay(addDays(dayOf(new Date()), 7)),
    validateInput: (value) => {
      const picked = pickedDay(value);
      return "reason" in picked ? picked.reason : null;
    },
  });
  if (text === undefined) return undefined;
  const picked = pickedDay(text);
  return "day" in picked ? picked.day : undefined;
}

async function snoozeUntil(editor: vscode.TextEditor): Promise<void> {
  const day = await chooseDay();
  if (day === undefined) return;
  // Read after the pick, so edits made while it was open are seen.
  const lines = documentLines(editor.document);
  const { start, end } = editor.selection;
  const result = runAction(lines, { fromLine: start.line, toLine: end.line, toCh: end.character }, snoozeUntilAction(day), filePath(editor.document));
  if ("message" in result) {
    notify(result.message);
    return;
  }
  await editor.edit((edit) => {
    for (const { line, text } of result.changes) edit.replace(editor.document.lineAt(line).range, text);
  });
}

export function registerSnoozeUntil(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    vscode.commands.registerTextEditorCommand("spaceCommand.snoozeUntil", (editor) => {
      if (!isMarkdown(editor.document)) {
        notify("Space Command's commands work in Markdown files.");
        return;
      }
      void snoozeUntil(editor);
    }),
  );
}
