import * as vscode from "vscode";
import { ACTIONS, completeAllAt, runAction, TagAction } from "./actions";
import { rangeEdit } from "./edits";
import { documentLines, filePath, isMarkdown, notify } from "./editor";

/**
 * The tag commands in VS Code: each reads the open document when it runs,
 * applies actions.ts, and writes every changed line in one edit, so one
 * undo reverses it. In the command palette and the editor's right-click menu.
 */

function run(editor: vscode.TextEditor, action: TagAction): void {
  const lines = documentLines(editor.document);
  const { start, end } = editor.selection;
  const result = runAction(lines, { fromLine: start.line, toLine: end.line, toCh: end.character }, action, filePath(editor.document));
  if ("message" in result) {
    notify(result.message);
    return;
  }
  void editor.edit((edit) => {
    for (const { line, text } of result.changes) edit.replace(editor.document.lineAt(line).range, text);
  });
}

function completeAll(editor: vscode.TextEditor): void {
  const lines = documentLines(editor.document);
  const result = completeAllAt(lines, editor.selection.active.line);
  if ("message" in result) {
    notify(result.message);
    return;
  }
  const eol = editor.document.eol === vscode.EndOfLine.CRLF ? "\r\n" : "\n";
  const { start, end, text } = rangeEdit(lines, result.edit, eol);
  void editor.edit((edit) => {
    edit.replace(new vscode.Range(start.line, start.ch, end.line, end.ch), text);
  });
}

export function registerTagCommands(context: vscode.ExtensionContext): void {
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
  for (const action of ACTIONS) register(action.id, (editor) => run(editor, action));
  register("completeAllUnderHeading", completeAll);
}
