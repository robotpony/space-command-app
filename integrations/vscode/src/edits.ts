import { LineEdit } from "../../shared/src/blockOps";

/**
 * A block edit (lines `[from, to)` replaced) as a line-and-column range and
 * its text, using the document's own line ending, so a CRLF file stays CRLF.
 * Pure, so tests needn't load VS Code.
 */
export interface RangeEdit {
  start: { line: number; ch: number };
  end: { line: number; ch: number };
  text: string;
}

export function rangeEdit(lines: string[], edit: LineEdit, eol: string): RangeEdit {
  if (edit.to < lines.length) {
    return {
      start: { line: edit.from, ch: 0 },
      end: { line: edit.to, ch: 0 },
      text: edit.lines.map((l) => l + eol).join(""),
    };
  }
  // The edit runs to the end of the document, after which no line ending follows.
  const last = lines.length - 1;
  const end = { line: last, ch: lines[last].length };
  if (edit.lines.length > 0) return { start: { line: edit.from, ch: 0 }, end, text: edit.lines.join(eol) };
  // Deleting through the end also takes the line ending before the cut.
  if (edit.from === 0) return { start: { line: 0, ch: 0 }, end, text: "" };
  return { start: { line: edit.from - 1, ch: lines[edit.from - 1].length }, end, text: "" };
}
