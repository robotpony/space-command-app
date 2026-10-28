import * as vscode from "vscode";
import { quickActions } from "./actions";
import { documentLines, filePath } from "./editor";

/**
 * The lightbulb (⌘.) on a task, idea or tagged heading: Mark Done or
 * Reopen, Focus, Snooze, a priority, and Make Task from Idea, from
 * actions.ts. Reading only: nothing is written until an action is chosen,
 * and then as one edit, so one undo reverses it.
 */
class QuickActionProvider implements vscode.CodeActionProvider {
  static readonly kind = vscode.CodeActionKind.QuickFix.append("spaceCommand");

  provideCodeActions(document: vscode.TextDocument, range: vscode.Range | vscode.Selection): vscode.CodeAction[] {
    const lines = documentLines(document);
    const sel = { fromLine: range.start.line, toLine: range.end.line, toCh: range.end.character };
    return quickActions(lines, sel, filePath(document)).map(({ title, changes }, i) => {
      const codeAction = new vscode.CodeAction(title, QuickActionProvider.kind);
      codeAction.edit = new vscode.WorkspaceEdit();
      for (const { line, text } of changes) codeAction.edit.replace(document.uri, document.lineAt(line).range, text);
      // The first (Mark Done or Reopen, when it applies) is what ⌥⌘. runs.
      codeAction.isPreferred = i === 0;
      return codeAction;
    });
  }
}

export function registerQuickActions(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    vscode.languages.registerCodeActionsProvider({ language: "markdown" }, new QuickActionProvider(), {
      providedCodeActionKinds: [QuickActionProvider.kind],
    }),
  );
}
