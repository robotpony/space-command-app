import { execFile } from "child_process";
import * as vscode from "vscode";
import { lineAnchor, revealUrl } from "../../shared/src/landing";
import { documentLines, notify } from "./editor";

/**
 * Open in Space Command: `spacecommand://reveal` for the file and the
 * cursor's line, with the line's anchor text and section label, so Space
 * Command finds the item even if the line has moved. Writes nothing.
 * The way back needs nothing here: Space Command opens a file at its line
 * in VS Code through Settings › Open In.
 *
 * The link goes to macOS's `open` rather than `vscode.env.openExternal`,
 * whose Uri re-encodes the query and can unescape a `&` or `+` in the text.
 * The extension runs on the Mac's side (`extensionKind: ui`), so this is
 * the Mac's `open` even in a remote window.
 */
function openInSpaceCommand(editor: vscode.TextEditor): void {
  const { document } = editor;
  if (document.uri.scheme !== "file") {
    notify("Save this file first, so Space Command can find it.");
    return;
  }
  const line = editor.selection.active.line;
  const { text, heading } = lineAnchor(documentLines(document), line);
  const url = revealUrl({ path: document.uri.fsPath, line, text, heading });
  if (process.platform !== "darwin") {
    notify("Space Command runs on a Mac.");
    return;
  }
  execFile("open", [url], (error) => {
    if (error) notify("Couldn't open Space Command. Is it installed?");
  });
}

export function registerAppSwitch(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    vscode.commands.registerTextEditorCommand("spaceCommand.openInSpaceCommand", openInSpaceCommand),
  );
}
