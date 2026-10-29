import type MarkdownIt from "markdown-it";
import { findTags, normalizedText } from "../../shared/src/tags";
import { ChipLook, chipLook, readsAsDoneIn } from "./itemLooks";

/**
 * Space Command in VS Code's Markdown preview, as a markdown-it plugin:
 * tags as chips in their role's colours (media/preview.css), done items
 * dimmed and struck, and each `[ ]` drawn as a box that ticks when clicked.
 * A box is a link to the extension's own `vscode://` address (the preview
 * hands those to VS Code), carrying the file, the line and the line's
 * text, so a click on a line that has since moved does nothing
 * (PreviewTicks.ts). Rendering only; nothing here writes.
 */

export interface PreviewOptions {
  enabled: () => boolean;
  /** The `vscode://` link that ticks `line` of `path`, whose text reads `text`. */
  tickLink: (path: string, line: number, text: string) => string;
}

type StateCore = Parameters<Parameters<MarkdownIt["core"]["ruler"]["push"]>[1]>[0];
type Token = StateCore["tokens"][number];

const BOX = /^\[([ xX])\][ \t]+/;

function html(state: StateCore, content: string): Token {
  const token = new state.Token("html_inline", "", 0);
  token.content = content;
  return token;
}

/** A text token split into text and a chip for each tag in it. */
function chipped(state: StateCore, text: Token, done: boolean): Token[] {
  const tags = findTags(text.content);
  if (tags.length === 0) return [text];
  const out: Token[] = [];
  let at = 0;
  const plain = (s: string) => {
    if (!s) return;
    const t = new state.Token("text", "", 0);
    t.content = s;
    out.push(t);
  };
  for (const { raw, name, from, to } of tags) {
    plain(text.content.slice(at, from));
    const look: ChipLook = done ? "done" : chipLook(name);
    out.push(html(state, `<span class="sc-tag sc-${look}">${state.md.utils.escapeHtml(raw)}</span>`));
    at = to;
  }
  plain(text.content.slice(at));
  return out;
}

export function spaceCommandPreview(md: MarkdownIt, options: PreviewOptions): void {
  md.core.ruler.push("space_command", (state) => {
    if (!options.enabled()) return;
    const lines = state.src.split(/\r?\n/);
    const doc = (state.env as { currentDocument?: { scheme: string; fsPath: string } } | undefined)?.currentDocument;
    const path = doc && doc.scheme === "file" ? doc.fsPath : null;
    const tokens = state.tokens;
    // The done state of each open list item, innermost last.
    const items: boolean[] = [];

    for (let i = 0; i < tokens.length; i++) {
      const token = tokens[i];
      if (token.type === "list_item_open") {
        const done = token.map && lines[token.map[0]] !== undefined ? readsAsDoneIn(lines, token.map[0], path ?? undefined) : false;
        if (done) token.attrJoin("class", "sc-done");
        items.push(done);
        continue;
      }
      if (token.type === "list_item_close") {
        items.pop();
        continue;
      }
      if (token.type !== "inline" || !token.children) continue;
      const done = items.length > 0 && items[items.length - 1];

      // The item's box: the first text of a list item's first paragraph.
      const first = token.children[0];
      const opensItem = tokens[i - 1]?.type === "paragraph_open" && tokens[i - 2]?.type === "list_item_open";
      let box: Token | null = null;
      if (opensItem && first?.type === "text" && token.map) {
        const match = first.content.match(BOX);
        if (match) {
          first.content = first.content.slice(match[0].length);
          const line = tokens[i - 2].map![0];
          const checked = match[1] !== " ";
          const cls = `sc-box${checked ? " sc-checked" : ""}`;
          box = path
            ? html(state, `<a class="${cls}" href="${state.md.utils.escapeHtml(options.tickLink(path, line, normalizedText(lines[line] ?? "")))}" title="${checked ? "Reopen" : "Mark Done"}"></a>`)
            : html(state, `<span class="${cls}"></span>`);
          tokens[i - 2].attrJoin("class", "sc-task");
        }
      }

      // An item's own text in a span, so a done item dims without its sub-items.
      const children: Token[] = opensItem ? [...(box ? [box] : []), html(state, '<span class="sc-text">')] : [];
      for (const child of token.children) children.push(...(child.type === "text" ? chipped(state, child, done) : [child]));
      if (opensItem) children.push(html(state, "</span>"));
      token.children = children;
    }
  });
}
