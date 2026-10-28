import * as vscode from "vscode";
import { typedBoxSync } from "./boxes";
import { documentLines, filePath, isMarkdown } from "./editor";

/**
 * Typing into a box: an `x` typed into `[ ]` (or a space over `[x]`) gets
 * the tag write that follows, `#todo` ↔ `#todone` (boxes.ts), as the
 * plugin's checkbox sync does. The tag write joins your typing's undo step
 * (no undo stop between them), so one undo reverses both. Only typing in
 * the editor you're in counts; undo, redo, other files and changes from
 * outside VS Code are left alone.
 */

let writing = false;

function onChange(e: vscode.TextDocumentChangeEvent): void {
  if (writing || e.contentChanges.length !== 1 || e.reason !== undefined) return;
  const editor = vscode.window.activeTextEditor;
  if (!editor || editor.document !== e.document || !isMarkdown(e.document)) return;
  const change = e.contentChanges[0];
  if (change.text.includes("\n")) return;
  const line = change.range.start.line;
  const from = change.range.start.character;
  const rewritten = typedBoxSync(documentLines(e.document), line, from, from + change.text.length, filePath(e.document));
  if (rewritten === null) return;
  writing = true;
  void editor
    .edit((edit) => edit.replace(e.document.lineAt(line).range, rewritten), { undoStopBefore: false, undoStopAfter: false })
    .then(
      () => (writing = false),
      () => (writing = false),
    );
}

export function registerTypedBoxes(context: vscode.ExtensionContext): void {
  context.subscriptions.push(vscode.workspace.onDidChangeTextDocument(onChange));
}
