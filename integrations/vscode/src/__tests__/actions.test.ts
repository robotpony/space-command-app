import { readFileSync } from "fs";
import { describe, expect, it } from "vitest";
import { ACTIONS, ActionResult, completeAllAt, runAction, TagAction } from "../actions";
import { rangeEdit } from "../edits";

const action = (id: string): TagAction => ACTIONS.find((a) => a.id === id)!;
const at = (line: number) => ({ fromLine: line, toLine: line, toCh: 0 });

/** The document after `result`, or the message. */
function apply(lines: string[], result: ActionResult): string[] | string {
  if ("message" in result) return result.message;
  const out = [...lines];
  for (const { line, text } of result.changes) out[line] = text;
  return out;
}

describe("tag commands", () => {
  it("marks a tagged line done, and reopens it", () => {
    const doc = ["- [ ] call the vet #todo"];
    const done = apply(doc, runAction(doc, at(0), action("toggleDone"))) as string[];
    expect(done).toEqual(["- [x] call the vet #todone"]);
    expect(apply(done, runAction(done, at(0), action("toggleDone")))).toEqual(doc);
  });

  it("refuses Mark Done on a tagged heading with items", () => {
    const doc = ["### Errands #todo", "- [ ] milk", "- [ ] bread"];
    expect(apply(doc, runAction(doc, at(0), action("toggleDone")))).toContain("Complete All Under Heading");
  });

  it("sets a priority on every item in a selection, in one result", () => {
    const doc = ["- a #todo", "- b #todo", "plain prose"];
    const result = runAction(doc, { fromLine: 0, toLine: 2, toCh: 5 }, action("setPriority1"));
    expect(apply(doc, result)).toEqual(["- a #todo #p1", "- b #todo #p1", "plain prose"]);
  });

  it("says why when nothing changes", () => {
    const doc = ["- a #todo"];
    expect(typeof apply(doc, runAction(doc, at(0), action("removePriority")))).toBe("string");
  });

  it("completes the open tasks under a tagged heading", () => {
    const doc = ["### Errands #todo", "- [ ] milk", "- [x] bread", "", "## Next"];
    expect(completeAllAt(doc, 1)).toEqual({ edit: { from: 1, to: 3, lines: ["- [x] milk", "- [x] bread"] } });
    expect(completeAllAt(["plain"], 0)).toEqual({ message: "The cursor isn't under a tagged heading." });
  });
});

describe("rangeEdit", () => {
  const lines = ["a", "b", "c"];

  it("replaces whole lines with the document's line ending", () => {
    expect(rangeEdit(lines, { from: 0, to: 2, lines: ["x", "y"] }, "\r\n")).toEqual({
      start: { line: 0, ch: 0 }, end: { line: 2, ch: 0 }, text: "x\r\ny\r\n",
    });
  });

  it("adds no line ending after the last line", () => {
    expect(rangeEdit(lines, { from: 1, to: 3, lines: ["y"] }, "\n")).toEqual({
      start: { line: 1, ch: 0 }, end: { line: 2, ch: 1 }, text: "y",
    });
  });

  it("takes the line ending before a cut through the end", () => {
    expect(rangeEdit(lines, { from: 2, to: 3, lines: [] }, "\n")).toEqual({
      start: { line: 1, ch: 1 }, end: { line: 2, ch: 1 }, text: "",
    });
  });
});

describe("package.json", () => {
  const pkg = JSON.parse(readFileSync(new URL("../../package.json", import.meta.url), "utf8"));
  const contributed = new Set(pkg.contributes.commands.map((c: { command: string }) => c.command));

  it("contributes every tag command, with the same title", () => {
    for (const a of ACTIONS) {
      const c = pkg.contributes.commands.find((c: { command: string }) => c.command === `spaceCommand.${a.id}`);
      expect(c?.title).toBe(a.title);
    }
  });

  it("menus name only contributed commands", () => {
    for (const items of Object.values(pkg.contributes.menus) as { command?: string }[][]) {
      for (const item of items) if (item.command) expect(contributed.has(item.command)).toBe(true);
    }
  });
});
