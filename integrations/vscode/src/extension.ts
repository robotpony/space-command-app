import * as vscode from "vscode";
import { VERSION } from "./version";

/**
 * ␣⌘ Space Command for VS Code. Activated on the first Markdown file.
 *
 * Nothing scans, indexes or writes on activation: every command reads the
 * open document when it runs, and writes through one `WorkspaceEdit`, so a
 * single undo reverses it (integrations/README.md).
 */
export function activate(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    vscode.commands.registerCommand("spaceCommand.version", () => {
      vscode.window.showInformationMessage(`␣⌘ Space Command for VS Code ${VERSION}`);
    }),
  );
}

export function deactivate(): void {}
