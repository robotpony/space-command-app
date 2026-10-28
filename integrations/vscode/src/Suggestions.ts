import * as vscode from "vscode";
import { documentLines } from "./editor";
import { atSuggestions, atTrigger, Suggestion, tagSuggestions, tagTrigger, Trigger } from "./suggest";

/**
 * `#` and `@` suggestions as completions in Markdown (suggest.ts), from the
 * open file only. Reading only; a suggestion is written when you pick it.
 */

function items(position: vscode.Position, trigger: Trigger, list: Suggestion[]): vscode.CompletionItem[] {
  const range = new vscode.Range(position.line, trigger.start, position.line, position.character);
  return list.map((s, i) => {
    const item = new vscode.CompletionItem({ label: s.label, description: s.hint }, vscode.CompletionItemKind.Keyword);
    item.insertText = s.insert;
    item.range = range;
    item.filterText = s.label;
    // Keeps Space Command's order: vocabulary or dates first.
    item.sortText = String(i).padStart(3, "0");
    return item;
  });
}

class SuggestionProvider implements vscode.CompletionItemProvider {
  provideCompletionItems(document: vscode.TextDocument, position: vscode.Position): vscode.CompletionItem[] | undefined {
    const before = document.lineAt(position.line).text.slice(0, position.character);
    const lines = documentLines(document);
    const tag = tagTrigger(before);
    if (tag) return items(position, tag, tagSuggestions(tag.query, lines, position.line));
    const at = atTrigger(before);
    if (at) {
      const format = vscode.workspace.getConfiguration("spaceCommand").get<string>("dateFormat", "dddd, MMMM Do");
      return items(position, at, atSuggestions(at.query, lines, new Date(), format, position.line));
    }
    return undefined;
  }
}

export function registerSuggestions(context: vscode.ExtensionContext): void {
  context.subscriptions.push(
    vscode.languages.registerCompletionItemProvider({ language: "markdown" }, new SuggestionProvider(), "#", "@"),
  );
}
