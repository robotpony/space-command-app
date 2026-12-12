import { readFileSync } from "fs";
import { describe, expect, it } from "vitest";
import { ACTIONS, ActionResult, completeAllAt, quickActions, runAction, snoozeUntilAction, TagAction } from "../actions";
import { dayOf, formatDay, snoozeLengthDay } from "../../../shared/src/tags";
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
    const doc = ["- [ ] polish the moon rocks #todo"];
    const done = apply(doc, runAction(doc, at(0), action("toggleDone"))) as string[];
    expect(done).toEqual(["- [x] polish the moon rocks #todone"]);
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

  it("Toggle Snooze snoozes until tomorrow, and Snooze Until writes the day chosen", () => {
    const tomorrow = formatDay(snoozeLengthDay("tomorrow")!);
    const doc = ["- [ ] call the bank #todo"];
    expect(apply(doc, runAction(doc, at(0), action("toggleSnooze")))).toEqual([`- [ ] call the bank #todo #snooze/${tomorrow}`]);
    const day = { year: 2099, month: 1, day: 7 };
    const snoozed = ["- [ ] call the bank #todo #snooze"];
    expect(apply(snoozed, runAction(snoozed, at(0), snoozeUntilAction(day)))).toEqual(["- [ ] call the bank #todo #snooze/2099-01-07"]);
    const same = ["- [ ] call the bank #todo #snooze/2099-01-07"];
    expect(apply(same, runAction(same, at(0), snoozeUntilAction(day)))).toBe("Already snoozed until 2099-01-07.");
    expect(apply(same, runAction(same, at(0), snoozeUntilAction(null)))).toEqual(["- [ ] call the bank #todo #snooze"]);
  });

  it("refuses to unsnooze a spent date, and a line snoozed from its heading", () => {
    const spent = ["- [ ] a #todo #snooze/2020-01-01"];
    expect(quickActions(spent, at(0)).map((q) => q.title)).toContain("Snooze");
    const yesterday = formatDay(dayOf(new Date(Date.now() - 86_400_000)));
    const woke = [`- [ ] a #todo #snooze/${yesterday}`];
    expect(apply(woke, runAction(woke, at(0), snoozeUntilAction(null)))).toEqual(["- [ ] a #todo #snooze"]);
    const heading = ["## Someday #snooze", "### Errands #todo", "- [ ] milk"];
    expect(apply(heading, runAction(heading, at(2), action("toggleSnooze")))).toBe("Its heading is snoozed.");
    expect(quickActions(heading, at(2)).map((q) => q.title)).not.toContain("Snooze");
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

describe("quick actions", () => {
  const titles = (doc: string[], line = 0) => quickActions(doc, at(line)).map((a) => a.title);

  it("offers what a task can take, named for what it will do", () => {
    expect(titles(["- [ ] water the robot ferns #todo #p1"])).toEqual([
      "Mark Done", "Focus", "Snooze", "Priority P0", "Priority P2", "Priority P3", "Priority P4", "Remove Priority",
    ]);
    expect(titles(["- [x] water the robot ferns #todone #focus"])[0]).toBe("Reopen");
    expect(titles(["- [x] water the robot ferns #todone #focus"])).toContain("Remove Focus");
  });

  it("offers Make Task from Idea on an idea", () => {
    expect(titles(["- teach the toaster French #idea"])).toContain("Make Task from Idea");
  });

  it("offers a tagged heading's actions, but not Mark Done", () => {
    const doc = ["### Moon base #todo", "- [ ] pack the cheese"];
    expect(titles(doc)).toEqual(["Focus", "Snooze", "Priority P0", "Priority P1", "Priority P2", "Priority P3", "Priority P4"]);
  });

  it("offers nothing on prose, plain bullets or untagged headings", () => {
    expect(titles(["plain prose"])).toEqual([]);
    expect(titles(["- a bullet"])).toEqual([]);
    expect(titles(["## Notes", "- a bullet"])).toEqual([]);
  });
});

describe("task files", () => {
  const doc = ["## Errands", "- [ ] feed the dragon", "- [ ] oil the robot"];

  it("marks an untagged box done in TODO.md, adding no tag", () => {
    expect(apply(doc, runAction(doc, at(1), action("toggleDone"), "/repo/TODO.md"))).toEqual(["## Errands", "- [x] feed the dragon", "- [ ] oil the robot"]);
    expect(typeof apply(doc, runAction(doc, at(1), action("toggleDone"), "/notes/journal.md"))).toBe("string");
  });

  it("offers quick actions on its boxes, and the keys work there", () => {
    expect(quickActions(doc, at(1), "/repo/TODO.md").map((a) => a.title)[0]).toBe("Mark Done");
    expect(quickActions(doc, at(1), "/notes/journal.md")).toEqual([]);
  });

  it("takes a Windows path", () => {
    expect(quickActions(doc, at(1), "C:\\repo\\PLAN.md").length).toBeGreaterThan(0);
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
