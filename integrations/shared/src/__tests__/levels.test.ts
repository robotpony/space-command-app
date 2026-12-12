import { describe, it, expect } from "vitest";
import { fileKind, isBareTagLine, isFileKindLine, TagLevels } from "../levels";
import { completeLine, isSnoozedItem, isTodoMarked, reopenLine, toggleSnooze } from "../tags";
import { blockAtHeading } from "../blocks";
import { cutForMove, headingProgress, isMovableLine, sortableBlockAt, sortBlock } from "../blockOps";
import { applyToggle, lineContext, targetLines, toggleDone } from "../lineOps";
import { taskLineHandles } from "../mentions";
import { sectionLabels } from "../landing";

// Space Command 0.116.0's tag levels (TagLevels.swift, TaggedLinesParser.swift).

describe("isBareTagLine", () => {
  it("is a line of only tags at the margin", () => {
    expect(isBareTagLine("#todo")).toBe(true);
    expect(isBareTagLine("#scorekeep #p1  ")).toBe(true);
    expect(isBareTagLine("#todo buy milk")).toBe(false);
    expect(isBareTagLine("- #todo")).toBe(false);
    expect(isBareTagLine("  #todo")).toBe(false);
    expect(isBareTagLine("# Title #todo")).toBe(false);
  });
});

describe("isTodoMarked", () => {
  it("starts with TODO in capitals, then a colon, a space or nothing", () => {
    expect(isTodoMarked("TODO: call the bank")).toBe(true);
    expect(isTodoMarked("- TODO fix the link")).toBe(true);
    expect(isTodoMarked("- [ ] TODO")).toBe(true);
    expect(isTodoMarked("~~TODO: done~~")).toBe(true);
    expect(isTodoMarked("todo: lower case")).toBe(false);
    expect(isTodoMarked("TODOS later")).toBe(false);
    expect(isTodoMarked("Fix it TODO")).toBe(false);
    expect(isTodoMarked("## TODO list")).toBe(false);
  });
});

describe("file kind", () => {
  const doc = ["# Groceries", "", "#todo", "", "- [ ] eggs", "- plain bullet", "TODO: call the bank", "Some prose."];

  it("comes from the first bare kind line, outside code and front matter", () => {
    expect(fileKind(doc)).toBe("task");
    expect(fileKind(["#ideas", "- [ ] x"])).toBe("idea");
    expect(fileKind(["```", "#todo", "```"])).toBeNull();
    expect(fileKind(["---", "tags: x", "---", "#principle"])).toBe("principle");
    expect(fileKind(["- [ ] x #todo"])).toBeNull();
  });

  it("makes checkbox and TODO lines items, never plain bullets or prose", () => {
    expect(isFileKindLine("- [ ] eggs")).toBe(true);
    expect(isFileKindLine("TODO: call")).toBe(true);
    expect(isFileKindLine("- [ ] ")).toBe(false);
    expect(isFileKindLine("- plain bullet")).toBe(false);
    expect(targetLines(doc, { fromLine: 4, toLine: 7, toCh: 3 })).toEqual([4, 6]);
    expect(lineContext(doc, 4)).toEqual({ headingKind: "task" });
    expect(lineContext(doc, 5)).toEqual({});
  });

  it("ticks a box only, and strikes a TODO line with no box", () => {
    expect(toggleDone(doc, [4, 6]).changes).toEqual([
      { line: 4, text: "- [x] eggs" },
      { line: 6, text: "~~TODO: call the bank~~" },
    ]);
    expect(reopenLine("~~TODO: call the bank~~")).toEqual({ ok: true, line: "TODO: call the bank" });
  });

  it("lets go of an idea file's TODO line by striking it", () => {
    expect(toggleDone(["#idea", "TODO try this"], [1]).changes).toEqual([{ line: 1, text: "~~TODO try this~~" }]);
  });

  it("strikes a TODO bullet under a tagged heading rather than boxing it", () => {
    expect(completeLine("- TODO fix", { headingKind: "task" })).toEqual({ ok: true, line: "- ~~TODO fix~~" });
  });

  it("moves with its kind tag, so it's still an item in the target", () => {
    expect(isMovableLine(doc, 4)).toBe(true);
    expect(isMovableLine(doc, 5)).toBe(false);
    expect(cutForMove(doc, 4)!.moved).toEqual(["- [ ] eggs #todo"]);
    expect(cutForMove(doc, 6)!.moved).toEqual(["TODO: call the bank #todo"]);
  });

  it("makes any heading with a checkbox sortable", () => {
    const lines = ["#todo", "## Errands", "- [x] a", "- [ ] b"];
    expect(sortableBlockAt(lines, 2)).not.toBeNull();
    expect(sortableBlockAt(lines.slice(1), 1)).toBeNull();
  });
});

describe("TagLevels", () => {
  it("hands a heading's priority and snooze to its section and subsections, nearest first", () => {
    const lines = ["# Notes", "## Later #p3", "- a", "### Soon #p1", "- b", "## Other", "- c"];
    const levels = new TagLevels(lines);
    expect(levels.inherited(2, lines[2])).toEqual(["#p3"]);
    expect(levels.inherited(4, lines[4])).toEqual(["#p1"]);
    expect(levels.inherited(6, lines[6])).toEqual([]);
  });

  it("lets an item's own tag win", () => {
    const lines = ["## Later #p3 #snooze", "- a #p0"];
    expect(new TagLevels(lines).inherited(1, lines[1])).toEqual(["#snooze"]);
  });

  it("reads the title and bare lines as the file's: project, priority, snooze", () => {
    const lines = ["# Garden #yard #p2", "#chores #snooze", "- [ ] weed #todo #yard"];
    expect(new TagLevels(lines).inherited(2, lines[2])).toEqual(["#p2", "#chores", "#snooze"]);
  });

  it("never hands down focus or kind tags", () => {
    const lines = ["## Release #todo #focus", "- [ ] a"];
    expect(new TagLevels(lines).inherited(1, lines[1])).toEqual([]);
  });

  it("ranks an inherited priority in a sort", () => {
    const lines = ["#p1", "### Tasks #todo", "- [ ] none", "- [ ] own #p2"];
    expect(sortBlock(lines, blockAtHeading(lines, 1)!)).toBeNull();
    const snoozed = ["### Someday #todo #snooze", "- [ ] none", "- [ ] own #p4"];
    expect(sortBlock(snoozed, blockAtHeading(snoozed, 0)!)!.lines).toEqual(["- [ ] own #p4", "- [ ] none"]);
  });

  it("sets aside items snoozed from above in progress", () => {
    const lines = ["## Someday #snooze", "### Tasks #todo", "- [ ] a", "- [x] b"];
    expect(headingProgress(lines, 1)).toBeNull();
  });

  it("reads a spent dated snooze as awake, its own or a heading's, in progress and sorts", () => {
    const spent = ["## Someday #snooze/2020-01-01", "### Tasks #todo", "- [ ] a", "- [x] b"];
    expect(headingProgress(spent, 1)).toEqual({ done: 1, total: 2 });
    const own = ["### Tasks #todo #snooze", "- [ ] woke #snooze/2020-01-01", "- [ ] none"];
    expect(headingProgress(own, 0)).toEqual({ done: 0, total: 1 });
    const sort = ["### Tasks #todo", "- [ ] later #snooze", "- [ ] woke #snooze/2020-01-01"];
    expect(sortBlock(sort, blockAtHeading(sort, 0)!)!.lines).toEqual(["- [ ] woke #snooze/2020-01-01", "- [ ] later #snooze"]);
  });

  it("hands a heading's or file's snooze to lines without their own, for the snooze commands", () => {
    const lines = ["## Someday #snooze/2099-01-01", "### Tasks #todo", "- [ ] a", "- [ ] b #snooze"];
    expect(lineContext(lines, 2).inheritedSnooze).toBe("#snooze/2099-01-01");
    expect(lineContext(lines, 3).inheritedSnooze).toBeUndefined();
    const file = ["#snooze", "- [ ] a #todo"];
    expect(lineContext(file, 1).inheritedSnooze).toBe("#snooze");
    const toggle = applyToggle(lines, [2], (l, ctx) => isSnoozedItem(l, ctx), toggleSnooze, toggleSnooze);
    expect(toggle).toEqual({ changes: [], reason: "Its heading is snoozed." });
  });
});

describe("a kind tag on the title (question 110)", () => {
  const doc = ["# Groceries #todo", "", "- [ ] eggs @sam", "- plain bullet", "TODO: call the bank", "- [ ] milk #todo", "", "# Errands #todo", "- pick up"];

  it("is the file's kind, and the title opens no section", () => {
    expect(fileKind(doc)).toBe("task");
    expect(fileKind(["# Notes #ideas", "- [ ] x"])).toBe("idea");
    expect(fileKind(["# Notes", "## Later #todo"])).toBeNull();
    expect(targetLines(doc, { fromLine: 2, toLine: 5, toCh: 3 })).toEqual([2, 4, 5]);
    expect(isMovableLine(doc, 3)).toBe(false);
  });

  it("isn't an item: Mark done on it refuses", () => {
    expect(toggleDone(doc, [0]).changes).toEqual([]);
  });

  it("ticks a #todo line to #todone, not a strike", () => {
    expect(toggleDone(doc, [5]).changes).toEqual([{ line: 5, text: "- [x] milk #todone" }]);
  });

  it("leaves a later # heading's kind tag a block", () => {
    expect(targetLines(doc, { fromLine: 7, toLine: 7, toCh: 0 })).toEqual([8]);
    expect(lineContext(doc, 8)).toEqual({ headingKind: "task" });
  });

  it("reads a ## heading's kind tag as a block", () => {
    const lines = ["# Notes", "## Errands #todo", "- pick up"];
    expect(lineContext(lines, 2)).toEqual({ headingKind: "task" });
  });

  it("counts its checkbox lines' handles as task lines", () => {
    expect(taskLineHandles(doc.join("\n"))).toEqual(["sam"]);
  });

  it("isn't a section for landing's bold labels", () => {
    expect(sectionLabels(["# Groceries #todo", "**Dairy**", "- [ ] milk"])[2]).toBe("Dairy");
  });
});
