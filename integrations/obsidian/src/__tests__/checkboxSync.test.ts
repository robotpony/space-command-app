import { describe, it, expect } from "vitest";
import { EditorState } from "@codemirror/state";
import { createCheckboxSyncExtension } from "../CheckboxSyncExtension";

describe("checkbox sync extension", () => {
  const state = (text: string) => EditorState.create({ doc: text, extensions: [createCheckboxSyncExtension()] });
  const toggleAt = (text: string, line: number) => {
    const s = state(text);
    const l = s.doc.line(line + 1);
    const box = l.text.indexOf("[") + 1;
    const next = l.text[box] === " " ? "x" : " ";
    return s.update({ changes: { from: l.from + box, to: l.from + box + 1, insert: next } }).state.doc.toString();
  };

  it("rewrites the tag in the same transaction as the toggle", () => {
    expect(toggleAt("- [ ] a #todo\n- [ ] b #todo", 1)).toBe("- [ ] a #todo\n- [x] b #todone");
    expect(toggleAt("- [x] a #todones", 0)).toBe("- [ ] a #todos");
  });

  it("writes no tag under a tagged heading", () => {
    expect(toggleAt("### T #todo\n- [ ] child", 1)).toBe("### T #todo\n- [x] child");
  });

  it("writes the tag when the nearest heading isn't tagged", () => {
    expect(toggleAt("### T #todo\n#### Sub\n- [ ] child #todo", 2)).toBe("### T #todo\n#### Sub\n- [x] child #todone");
  });

  it("leaves struck lines alone", () => {
    expect(toggleAt("- [ ] ~~old~~ #todo", 0)).toBe("- [x] ~~old~~ #todo");
  });

  it("writes no tag for a box in a code fence", () => {
    expect(toggleAt("```\n- [ ] a #todo\n```", 1)).toBe("```\n- [x] a #todo\n```");
    expect(toggleAt("~~~\n- [x] a #todone\n~~~\n- [ ] b #todo", 1)).toBe("~~~\n- [ ] a #todone\n~~~\n- [ ] b #todo");
    expect(toggleAt("```\ncode\n```\n- [ ] b #todo", 3)).toBe("```\ncode\n```\n- [x] b #todone");
  });

  it("is one undoable transaction (the tag change rides on the toggle)", () => {
    const s = state("- [ ] a #todo");
    const tr = s.update({ changes: { from: 3, to: 4, insert: "x" } });
    expect(tr.newDoc.toString()).toBe("- [x] a #todone");
  });

  it("skips whole-document replaces (file open, external writes)", () => {
    const s = state("- [ ] a #todo");
    const tr = s.update({ changes: { from: 0, to: s.doc.length, insert: "- [x] a #todo\nmore" } });
    expect(tr.newDoc.toString()).toBe("- [x] a #todo\nmore");
  });

  it("ignores edits that don't flip a box", () => {
    const s = state("- [ ] a #todo");
    expect(s.update({ changes: { from: 13, insert: " #p1" } }).newDoc.toString()).toBe("- [ ] a #todo #p1");
  });
  it("leaves #triage lines alone, but not in a task file", () => {
    // A child's own #todo wins over the heading's #triage: it's a task.
    expect(toggleAt("## Requests #triage\n- [ ] Dark icons #todo", 1)).toBe("## Requests #triage\n- [x] Dark icons #todone");
    expect(toggleAt("- [ ] Dark icons #triage #todo", 0)).toBe("- [x] Dark icons #triage #todo");
    const inPlan = EditorState.create({
      doc: "- [ ] Dark icons #triage #todo",
      extensions: [createCheckboxSyncExtension(() => "beta/PLAN.md")],
    });
    expect(inPlan.update({ changes: { from: 3, to: 4, insert: "x" } }).state.doc.toString())
      .toBe("- [x] Dark icons #triage #todone");
  });
});
