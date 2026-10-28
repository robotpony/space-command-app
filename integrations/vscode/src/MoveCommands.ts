import * as path from "path";
import * as vscode from "vscode";
import { rangeEdit } from "./edits";
import { documentLines, isMarkdown, notify } from "./editor";
import { isMovableLine, moveTargets, planMove, quickAdd } from "./moves";

/**
 * Quick Add TODO, and Move TODO to Another File: the task, idea or tagged
 * heading at the cursor (with its sub-items or block) goes to the end of a
 * Markdown file you pick in the workspace, as one edit across both files.
 * The list of files is looked up when the command runs; nothing is kept but
 * the last ten targets, in the workspace's own state.
 */

const RECENT = "spaceCommand.moveTargets";

function quickAddTodo(editor: vscode.TextEditor): void {
  const line = editor.selection.active.line;
  const { text, cursor } = quickAdd(editor.document.lineAt(line).text);
  void editor.edit((edit) => edit.replace(editor.document.lineAt(line).range, text)).then((ok) => {
    if (ok) editor.selection = new vscode.Selection(line, cursor, line, cursor);
  });
}

async function moveTodo(context: vscode.ExtensionContext, editor: vscode.TextEditor): Promise<void> {
  const source = editor.document;
  const line = editor.selection.active.line;
  if (!isMovableLine(documentLines(source), line)) {
    notify("The cursor isn't on a task, an idea or a tagged heading.");
    return;
  }

  const recent = context.workspaceState.get<string[]>(RECENT, []);
  const open = vscode.workspace.textDocuments.filter((d) => d.uri.scheme === "file" && isMarkdown(d)).map((d) => d.uri.fsPath);
  const found = (await vscode.workspace.findFiles("**/*.md", "**/node_modules/**", 5000)).map((u) => u.fsPath);
  // Only files in the workspace, or already open: nothing is written outside it.
  const allowed = new Set([...open, ...found]);
  const paths = moveTargets(source.uri.fsPath, recent.filter((p) => allowed.has(p)), open, found);
  if (paths.length === 0) {
    notify("There's no other Markdown file in this workspace to move it to.");
    return;
  }

  const recentSet = new Set(recent);
  const pick = await vscode.window.showQuickPick(
    paths.map((p) => ({
      label: path.basename(p),
      description: vscode.workspace.asRelativePath(p, true),
      detail: recentSet.has(p) ? "Moved here recently" : undefined,
      path: p,
    })),
    { placeHolder: "Move to which file?", matchOnDescription: true },
  );
  if (!pick) return;

  const target = await vscode.workspace.openTextDocument(vscode.Uri.file(pick.path));
  const wasDirty = target.isDirty;
  // Re-read the source: it may have changed while the list was open.
  const lines = documentLines(source);
  // The target's text with \n endings, for the shared rules; written back in its own endings.
  const targetText = target.getText();
  const plan = planMove(lines, line, targetText.replace(/\r\n/g, "\n"));
  if ("message" in plan) {
    notify(plan.message);
    return;
  }

  const eol = source.eol === vscode.EndOfLine.CRLF ? "\r\n" : "\n";
  const cut = rangeEdit(lines, plan.edit, eol);
  const targetEol = target.eol === vscode.EndOfLine.CRLF ? "\r\n" : "\n";
  const edit = new vscode.WorkspaceEdit();
  // Only the end of the target changes: from after its last text to its end.
  const kept = targetText.replace(/\s+$/, "").length;
  const keptNormal = targetText.replace(/\r\n/g, "\n").replace(/\s+$/, "").length;
  const appended = plan.target.slice(keptNormal).replace(/\n/g, targetEol);
  edit.replace(target.uri, new vscode.Range(target.positionAt(kept), target.positionAt(targetText.length)), appended);
  edit.replace(source.uri, new vscode.Range(cut.start.line, cut.start.ch, cut.end.line, cut.end.ch), cut.text);
  if (!(await vscode.workspace.applyEdit(edit))) {
    notify("Couldn't move it. Nothing was changed.");
    return;
  }
  // The target may not be open in an editor, so save it, unless it already had changes of yours.
  if (!wasDirty) await target.save();

  await context.workspaceState.update(RECENT, [pick.path, ...recent.filter((p) => p !== pick.path)].slice(0, 10));
  notify(plan.extra > 0 ? `Moved to ${pick.label}, with ${plan.extra} ${plan.extra === 1 ? "line" : "lines"} under it.` : `Moved to ${pick.label}.`);
}

export function registerMoveCommands(context: vscode.ExtensionContext): void {
  const register = (id: string, fn: (editor: vscode.TextEditor) => void) =>
    context.subscriptions.push(
      vscode.commands.registerTextEditorCommand(`spaceCommand.${id}`, (editor) => {
        if (!isMarkdown(editor.document)) {
          notify("Space Command's commands work in Markdown files.");
          return;
        }
        fn(editor);
      }),
    );
  register("quickAddTodo", quickAddTodo);
  register("moveTodo", (editor) => void moveTodo(context, editor));
}
