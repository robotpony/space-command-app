import * as vscode from "vscode";
import { boxSpan, clickableBoxes, clickBox, isBoxClick } from "./boxes";
import { documentLines, filePath, isMarkdown } from "./editor";

/**
 * Click a box to tick it. VS Code has no click target in the text, so a
 * mouse click that lands the cursor inside a `[ ]` is the click: the box
 * flips, with its tag write (boxes.ts), as one edit, so one undo reverses
 * it. Typing, arrow keys and selections never tick anything, nor does a
 * click on a box in a code fence. Off with the
 * spaceCommand.clickBoxes setting.
 */

const pointer = vscode.window.createTextEditorDecorationType({
  // The hand over the box, so it reads as something to click.
  textDecoration: "none; cursor: pointer",
});

function enabled(): boolean {
  return vscode.workspace.getConfiguration("spaceCommand").get<boolean>("clickBoxes", true);
}

function onSelection(e: vscode.TextEditorSelectionChangeEvent): void {
  const { textEditor: editor, selections, kind } = e;
  if (kind !== vscode.TextEditorSelectionChangeKind.Mouse || selections.length !== 1 || !selections[0].isEmpty) return;
  if (!enabled() || !isMarkdown(editor.document)) return;
  const { line, character } = selections[0].active;
  const text = editor.document.lineAt(line).text;
  if (!isBoxClick(text, character)) return;
  const updated = clickBox(documentLines(editor.document), line, filePath(editor.document));
  if (updated === null) return;
  void editor.edit((edit) => edit.replace(editor.document.lineAt(line).range, updated)).then((ok) => {
    // Step the cursor past the box, so a second click there is a new click.
    const span = boxSpan(updated);
    if (ok && span) {
      const after = new vscode.Position(line, Math.min(span.close + 1, updated.length));
      editor.selection = new vscode.Selection(after, after);
    }
  });
}

function decorate(editor: vscode.TextEditor | undefined): void {
  if (!editor) return;
  if (!enabled() || !isMarkdown(editor.document)) {
    editor.setDecorations(pointer, []);
    return;
  }
  // No hand over a box in a code fence: it's code, and a click there does nothing.
  const ranges: vscode.Range[] = [];
  clickableBoxes(documentLines(editor.document)).forEach((span, i) => {
    if (span) ranges.push(new vscode.Range(i, span.open, i, span.close));
  });
  editor.setDecorations(pointer, ranges);
}

export function registerBoxClicks(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    pointer,
    vscode.window.onDidChangeTextEditorSelection(onSelection),
    vscode.window.onDidChangeVisibleTextEditors((editors) => editors.forEach(decorate)),
    vscode.workspace.onDidChangeTextDocument((e) => {
      for (const editor of vscode.window.visibleTextEditors) if (editor.document === e.document) decorate(editor);
    }),
    vscode.workspace.onDidChangeConfiguration((e) => {
      if (e.affectsConfiguration("spaceCommand.clickBoxes")) vscode.window.visibleTextEditors.forEach(decorate);
    }),
  );
  vscode.window.visibleTextEditors.forEach(decorate);
}
