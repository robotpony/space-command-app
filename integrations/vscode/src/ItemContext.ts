import * as vscode from "vscode";
import { isItemSelection } from "./actions";
import { documentLines, filePath, isMarkdown } from "./editor";

/**
 * The `spaceCommand.onItem` context key: true while the cursor is on an
 * item or a tagged heading in a Markdown file, so ⌘↩ (Mark Done or
 * Reopen) and ⌥⌘F (Focus) are Space Command's there and VS Code's own
 * everywhere else. It reads the line as the cursor moves and never writes.
 */
const KEY = "spaceCommand.onItem";

let current = false;

function update(editor: vscode.TextEditor | undefined): void {
  let onItem = false;
  if (editor && isMarkdown(editor.document)) {
    const { start, end } = editor.selection;
    onItem = isItemSelection(documentLines(editor.document), { fromLine: start.line, toLine: end.line, toCh: end.character }, filePath(editor.document));
  }
  if (onItem === current) return;
  current = onItem;
  void vscode.commands.executeCommand("setContext", KEY, onItem);
}

export function registerItemContext(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    vscode.window.onDidChangeActiveTextEditor(update),
    vscode.window.onDidChangeTextEditorSelection((e) => update(e.textEditor)),
    vscode.workspace.onDidChangeTextDocument((e) => {
      const editor = vscode.window.activeTextEditor;
      if (editor && e.document === editor.document) update(editor);
    }),
  );
  update(vscode.window.activeTextEditor);
}
