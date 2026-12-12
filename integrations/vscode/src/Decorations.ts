import * as vscode from "vscode";
import { onDayTurn } from "./DayTurn";
import { documentLines, filePath, isMarkdown } from "./editor";
import { ChipLook, lineLooks } from "./itemLooks";
import { PALETTE, tint, Tone } from "./palette";

/**
 * Draws itemLooks.ts in Markdown editors: tag chips in Space Command's
 * colours, done lines dimmed and struck, and a gutter mark for a focus or
 * `#p0`. Decorations only; nothing is written. Off with the
 * spaceCommand.tagColours setting.
 */

const chip = (ink: Tone, fill?: Tone): vscode.DecorationRenderOptions => {
  const theme = (p: typeof PALETTE.light): vscode.ThemableDecorationRenderOptions => ({
    color: p[ink],
    backgroundColor: fill ? p[fill] : tint(p[ink]),
  });
  return { borderRadius: "4px", light: theme(PALETTE.light), dark: theme(PALETTE.dark) };
};

const CHIP_STYLES: Record<ChipLook, vscode.DecorationRenderOptions> = {
  p0: chip("terracotta"),
  p1: chip("clay"),
  p2: chip("amber"),
  p3: chip("dim"),
  p4: chip("faint"),
  idea: chip("sage"),
  triage: chip("oak"),
  fail: chip("terracotta"),
  snooze: {
    borderRadius: "4px",
    light: { color: PALETTE.light.dim, border: `1px dashed ${PALETTE.light.faint}` },
    dark: { color: PALETTE.dark.dim, border: `1px dashed ${PALETTE.dark.faint}` },
  },
  plain: chip("dim", "overlay"),
  done: chip("faint", "overlay"),
};

let chipTypes: Map<ChipLook, vscode.TextEditorDecorationType> | null = null;
let doneType: vscode.TextEditorDecorationType | null = null;
let gutterTypes: Record<"focus" | "p0", vscode.TextEditorDecorationType> | null = null;

function create(context: vscode.ExtensionContext): void {
  chipTypes = new Map(
    (Object.keys(CHIP_STYLES) as ChipLook[]).map((look) => [look, vscode.window.createTextEditorDecorationType(CHIP_STYLES[look])]),
  );
  doneType = vscode.window.createTextEditorDecorationType({ opacity: "0.55", textDecoration: "line-through" });
  const icon = (name: string): vscode.DecorationRenderOptions => ({
    light: { gutterIconPath: vscode.Uri.joinPath(context.extensionUri, "media", `${name}-light.svg`), gutterIconSize: "contain" },
    dark: { gutterIconPath: vscode.Uri.joinPath(context.extensionUri, "media", `${name}-dark.svg`), gutterIconSize: "contain" },
  });
  gutterTypes = {
    focus: vscode.window.createTextEditorDecorationType(icon("focus")),
    p0: vscode.window.createTextEditorDecorationType(icon("p0")),
  };
}

function enabled(): boolean {
  return vscode.workspace.getConfiguration("spaceCommand").get<boolean>("tagColours", true);
}

function decorate(editor: vscode.TextEditor): void {
  if (!chipTypes || !doneType || !gutterTypes) return;
  const on = enabled() && isMarkdown(editor.document);
  const looks = on ? lineLooks(documentLines(editor.document), filePath(editor.document)) : { chips: [], done: [], gutter: [] };
  const range = (s: { line: number; from: number; to: number }) => new vscode.Range(s.line, s.from, s.line, s.to);
  for (const [look, type] of chipTypes) editor.setDecorations(type, looks.chips.filter((c) => c.look === look).map(range));
  editor.setDecorations(doneType, looks.done.map(range));
  for (const mark of ["focus", "p0"] as const) {
    editor.setDecorations(gutterTypes[mark], looks.gutter.filter((g) => g.mark === mark).map((g) => new vscode.Range(g.line, 0, g.line, 0)));
  }
}

export function registerLooks(context: vscode.ExtensionContext): void {
  create(context);
  context.subscriptions.push(
    ...chipTypes!.values(),
    doneType!,
    gutterTypes!.focus,
    gutterTypes!.p0,
    vscode.window.onDidChangeVisibleTextEditors((editors) => editors.forEach(decorate)),
    vscode.workspace.onDidChangeTextDocument((e) => {
      for (const editor of vscode.window.visibleTextEditors) if (editor.document === e.document) decorate(editor);
    }),
    vscode.workspace.onDidChangeConfiguration((e) => {
      if (e.affectsConfiguration("spaceCommand.tagColours")) vscode.window.visibleTextEditors.forEach(decorate);
    }),
  );
  vscode.window.visibleTextEditors.forEach(decorate);
  // A dated snooze wakes at the start of its day: its chip turns plain.
  onDayTurn(context, () => vscode.window.visibleTextEditors.forEach(decorate));
}
