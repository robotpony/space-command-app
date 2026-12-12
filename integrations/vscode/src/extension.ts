import * as vscode from "vscode";
import { registerAppSwitch } from "./AppSwitch";
import { registerBoxClicks } from "./BoxClicks";
import { registerHeadingLens } from "./HeadingLens";
import { registerItemContext } from "./ItemContext";
import { registerMoveCommands } from "./MoveCommands";
import { registerLooks } from "./Decorations";
import { extendMarkdownIt, registerPreviewTicks } from "./PreviewTicks";
import { registerQuickActions } from "./QuickActions";
import { registerSnoozeUntil } from "./SnoozeUntil";
import { registerSuggestions } from "./Suggestions";
import { registerTypedBoxes } from "./TypedBoxes";
import { registerTagCommands } from "./TagCommands";
import { VERSION } from "./version";

/**
 * ␣⌘ Space Command for VS Code. Activated on the first Markdown file.
 *
 * Nothing scans, indexes or writes on activation: every command reads the
 * open document when it runs, and writes in one edit, so a single undo
 * reverses it (integrations/README.md).
 */
export function activate(context: vscode.ExtensionContext): { extendMarkdownIt: typeof extendMarkdownIt } {
  registerTagCommands(context);
  registerSnoozeUntil(context);
  registerAppSwitch(context);
  registerQuickActions(context);
  registerHeadingLens(context);
  registerItemContext(context);
  registerBoxClicks(context);
  registerLooks(context);
  registerPreviewTicks(context);
  registerSuggestions(context);
  registerMoveCommands(context);
  registerTypedBoxes(context);
  context.subscriptions.push(
    vscode.commands.registerCommand("spaceCommand.version", () => {
      vscode.window.showInformationMessage(`␣⌘ Space Command for VS Code ${VERSION}`);
    }),
  );
  return { extendMarkdownIt };
}

export function deactivate(): void {}
