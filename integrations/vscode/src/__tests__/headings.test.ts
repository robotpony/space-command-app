import { describe, expect, it } from "vitest";
import { isItemSelection } from "../actions";
import { headingInfo, progressLabel, sortAt } from "../headings";

const at = (line: number) => ({ fromLine: line, toLine: line, toCh: 0 });

describe("heading info", () => {
  it("counts a tagged heading's tasks, with Sort and Complete All", () => {
    const doc = ["# Notes", "", "### Moon base #todo", "- [x] pack the cheese", "- [ ] tune the rover #p1", "- [ ] name the crater", "", "## Later"];
    expect(headingInfo(doc)).toEqual([{ line: 2, progress: { done: 1, total: 3 }, sortable: true, open: true }]);
    expect(progressLabel({ done: 1, total: 3 })).toBe("1 of 3");
  });

  it("offers no Complete All once every task is done", () => {
    const doc = ["### Moon base #todo", "- [x] pack the cheese", "- [x] tune the rover"];
    expect(headingInfo(doc)[0]).toMatchObject({ progress: { done: 2, total: 2 }, open: false });
  });

  it("leaves untagged headings alone, except in a task file", () => {
    const doc = ["## Errands", "- [ ] feed the dragon", "- [ ] oil the robot"];
    expect(headingInfo(doc, "/notes/journal.md")).toEqual([]);
    expect(headingInfo(doc, "/repo/TODO.md")[0]).toMatchObject({ line: 0, sortable: true });
  });

  it("sorts open before done, by priority", () => {
    const doc = ["### Moon base #todo", "- [x] pack the cheese", "- [ ] tune the rover #p1"];
    expect(sortAt(doc, 0)).toEqual({ edit: { from: 1, to: 3, lines: ["- [ ] tune the rover #p1", "- [x] pack the cheese"] } });
    expect(sortAt(["### Moon base #todo", "- [ ] a", "- [ ] b"], 0)).toEqual({ message: "Already sorted." });
  });
});

describe("item lines, for the keys", () => {
  it("is true on tasks, ideas and tagged headings, false elsewhere", () => {
    expect(isItemSelection(["- [ ] tune the rover #todo"], at(0))).toBe(true);
    expect(isItemSelection(["- teach the toaster French #idea"], at(0))).toBe(true);
    expect(isItemSelection(["### Moon base #todo", "- [ ] a"], at(0))).toBe(true);
    expect(isItemSelection(["plain prose"], at(0))).toBe(false);
    expect(isItemSelection(["## Notes", "- a"], at(0))).toBe(false);
  });
});
