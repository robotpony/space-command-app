import * as vscode from "vscode";
import { isItemSelection, quickActions } from "./actions";
import { documentLines, filePath } from "./editor";

/**
 * The lightbulb (⌘.) on a task, idea or tagged heading: Mark Done or
 * Reopen, Focus, Snooze, Snooze Until…, a priority, and Make Task from Idea, from
 * actions.ts. Reading only: nothing is written until an action is chosen,
 * and then as one edit, so one undo reverses it.
 */
class QuickActionProvider implements vscode.CodeActionProvider {
  static readonly kind = vscode.CodeActionKind.QuickFix.append("spaceCommand");

  provideCodeActions(document: vscode.TextDocument, range: vscode.Range | vscode.Selection): vscode.CodeAction[] {
    const lines = documentLines(document);
    const sel = { fromLine: range.start.line, toLine: range.end.line, toCh: range.end.character };
    const path = filePath(document);
    const actions = quickActions(lines, sel, path).map(({ title, changes }, i) => {
      const codeAction = new vscode.CodeAction(title, QuickActionProvider.kind);
      codeAction.edit = new vscode.WorkspaceEdit();
      for (const { line, text } of changes) codeAction.edit.replace(document.uri, document.lineAt(line).range, text);
      // The first (Mark Done or Reopen, when it applies) is what ⌥⌘. runs.
      codeAction.isPreferred = i === 0;
      return codeAction;
    });
    // Snooze Until… asks for the day, so it runs the command, on the active editor's selection.
    if (isItemSelection(lines, sel, path)) {
      const snooze = new vscode.CodeAction("Snooze Until…", QuickActionProvider.kind);
      snooze.command = { command: "spaceCommand.snoozeUntil", title: "Snooze Until…" };
      const at = actions.findIndex((a) => a.title === "Snooze" || a.title === "Remove Snooze");
      actions.splice(at < 0 ? actions.length : at + 1, 0, snooze);
    }
    return actions;
  }
}

export function registerQuickActions(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    vscode.languages.registerCodeActionsProvider({ language: "markdown" }, new QuickActionProvider(), {
      providedCodeActionKinds: [QuickActionProvider.kind],
    }),
  );
}
