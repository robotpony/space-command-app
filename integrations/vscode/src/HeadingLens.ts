import * as vscode from "vscode";
import { completeAllAt } from "./actions";
import { onDayTurn } from "./DayTurn";
import { rangeEdit } from "./edits";
import { documentLines, filePath, isMarkdown, notify } from "./editor";
import { headingInfo, progressLabel, sortAt } from "./headings";

/**
 * Over a tagged heading: its progress ("3 of 5"), Sort, and Complete All,
 * as CodeLens. Reading only; Sort and Complete All write when clicked, as
 * one edit. Sort Block at Cursor and Complete All Under Heading do the same
 * from the palette.
 */

function apply(editor: vscode.TextEditor, line: number, run: typeof sortAt): void {
  const lines = documentLines(editor.document);
  const result = run(lines, line, filePath(editor.document));
  if ("message" in result) {
    notify(result.message);
    return;
  }
  const eol = editor.document.eol === vscode.EndOfLine.CRLF ? "\r\n" : "\n";
  const { start, end, text } = rangeEdit(lines, result.edit, eol);
  void editor.edit((edit) => edit.replace(new vscode.Range(start.line, start.ch, end.line, end.ch), text));
}

/** The editor showing `uri`, or the active one. */
function editorFor(uri?: vscode.Uri): vscode.TextEditor | undefined {
  if (!uri) return vscode.window.activeTextEditor;
  return vscode.window.visibleTextEditors.find((e) => e.document.uri.toString() === uri.toString());
}

class HeadingLensProvider implements vscode.CodeLensProvider {
  private changed = new vscode.EventEmitter<void>();
  readonly onDidChangeCodeLenses = this.changed.event;

  /** Asks VS Code for the lenses again: at the day turn, a woken item counts in progress. */
  refresh(): void {
    this.changed.fire();
  }

  provideCodeLenses(document: vscode.TextDocument): vscode.CodeLens[] {
    const lenses: vscode.CodeLens[] = [];
    for (const { line, progress, sortable, open } of headingInfo(documentLines(document), filePath(document))) {
      const range = document.lineAt(line).range;
      // A lens with no command id draws as plain text.
      if (progress) lenses.push(new vscode.CodeLens(range, { title: progressLabel(progress), command: "" }));
      if (sortable) {
        lenses.push(new vscode.CodeLens(range, { title: "Sort", command: "spaceCommand.sortAt", arguments: [document.uri, line] }));
      }
      if (open) {
        lenses.push(new vscode.CodeLens(range, { title: "Complete All", command: "spaceCommand.completeAllAt", arguments: [document.uri, line] }));
      }
    }
    return lenses;
  }
}

export function registerHeadingLens(context: vscode.ExtensionContext): void {
  const at = (run: typeof sortAt) => (uri?: vscode.Uri, line?: number) => {
    const editor = editorFor(uri);
    if (!editor || !isMarkdown(editor.document)) return;
    apply(editor, line ?? editor.selection.active.line, run);
  };
  const provider = new HeadingLensProvider();
  onDayTurn(context, () => provider.refresh());
  context.subscriptions.push(
    vscode.languages.registerCodeLensProvider({ language: "markdown" }, provider),
    vscode.commands.registerCommand("spaceCommand.sortAt", at(sortAt)),
    vscode.commands.registerCommand("spaceCommand.completeAllAt", at((lines, line) => completeAllAt(lines, line))),
    vscode.commands.registerTextEditorCommand("spaceCommand.sortBlockAtCursor", (editor) => {
      if (isMarkdown(editor.document)) apply(editor, editor.selection.active.line, sortAt);
    }),
  );
}
