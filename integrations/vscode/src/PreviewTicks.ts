import type MarkdownIt from "markdown-it";
import * as vscode from "vscode";
import { normalizedText } from "../../shared/src/tags";
import { clickBox } from "./boxes";
import { documentLines, filePath, notify } from "./editor";
import { spaceCommandPreview } from "./previewPlugin";

/**
 * The Markdown preview's side: the markdown-it plugin (previewPlugin.ts),
 * and the handler for its boxes' `vscode://space-command.space-command/tick`
 * links. A tick only goes to a file already open in VS Code, on a line
 * whose text still matches, as one edit, so one undo reverses it.
 */

const ID = "space-command.space-command";

function tickLink(path: string, line: number, text: string): string {
  const q = (s: string | number) => encodeURIComponent(String(s));
  // The preview rewrites vscode:// to this editor's own scheme (Cursor, VSCodium).
  return `vscode://${ID}/tick?path=${q(path)}&line=${q(line)}&text=${q(text)}`;
}

async function tick(uri: vscode.Uri): Promise<void> {
  const params = new URLSearchParams(uri.query);
  const path = params.get("path");
  const line = Number(params.get("line"));
  const document = vscode.workspace.textDocuments.find((d) => d.uri.scheme === "file" && d.uri.fsPath === path);
  if (!document || !Number.isInteger(line) || line < 0 || line >= document.lineCount) return;
  const lines = documentLines(document);
  if (normalizedText(lines[line]) !== (params.get("text") ?? "")) {
    notify("That line has changed since the preview drew it. Try again.");
    return;
  }
  const updated = clickBox(lines, line, filePath(document));
  if (updated === null) return;
  const edit = new vscode.WorkspaceEdit();
  edit.replace(document.uri, document.lineAt(line).range, updated);
  await vscode.workspace.applyEdit(edit);
}

/** Returned from `activate` as `extendMarkdownIt`, for VS Code's preview. */
export function extendMarkdownIt(md: MarkdownIt): MarkdownIt {
  spaceCommandPreview(md, {
    enabled: () => vscode.workspace.getConfiguration("spaceCommand").get<boolean>("tagColours", true),
    tickLink,
  });
  return md;
}

export function registerPreviewTicks(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    vscode.window.registerUriHandler({
      handleUri: (uri) => {
        if (uri.path === "/tick") void tick(uri);
      },
    }),
  );
}
