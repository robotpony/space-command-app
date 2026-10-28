import * as vscode from "vscode";

/** The document's lines, without their line endings (CRLF included). */
export function documentLines(document: vscode.TextDocument): string[] {
  const lines: string[] = [];
  for (let i = 0; i < document.lineCount; i++) lines.push(document.lineAt(i).text);
  return lines;
}

export function isMarkdown(document: vscode.TextDocument): boolean {
  return document.languageId === "markdown";
}

/** A short message, with the logo, as the plugin's notices have. */
export function notify(message: string): void {
  void vscode.window.showInformationMessage(`␣⌘ ${message}`);
}
