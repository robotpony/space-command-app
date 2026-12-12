import { describe, expect, it } from "vitest";
import { lineLooks } from "../itemLooks";

describe("looks", () => {
  it("draws each tag in its role's look", () => {
    const { chips } = lineLooks(["- [ ] tune the rover #todo #p1 #moonbase #snooze", "- teach the toaster French #idea"]);
    expect(chips.map((c) => c.look)).toEqual(["plain", "p1", "plain", "snooze", "idea"]);
    expect(chips[1]).toMatchObject({ line: 0, from: 27, to: 30 });
  });

  it("draws a dated snooze as a snooze until its day comes, then plain, as a record", () => {
    const now = new Date(2026, 11, 10, 12);
    const { chips } = lineLooks(["- [ ] a #todo #snooze/2026-12-11", "- [ ] b #todo #snooze/2026-12-10", "- [ ] c #todo #future/someday"], undefined, now);
    expect(chips.map((c) => c.look)).toEqual(["plain", "snooze", "plain", "plain", "plain", "snooze"]);
  });

  it("dims and strikes a done task's text, its tags all done", () => {
    const looks = lineLooks(["- [x] pack the cheese #todone #p0"]);
    expect(looks.done).toEqual([{ line: 0, from: 6, to: 33 }]);
    expect(looks.chips.map((c) => c.look)).toEqual(["done", "done"]);
    expect(looks.gutter).toEqual([]);
  });

  it("marks a focus, or else a #p0, in the gutter", () => {
    const { gutter } = lineLooks(["- [ ] a #todo #p0 #focus", "- [ ] b #todo #p0", "- [ ] c #todo #p1"]);
    expect(gutter).toEqual([{ line: 0, mark: "focus" }, { line: 1, mark: "p0" }]);
  });

  it("leaves code and front matter alone, and an open heading unstruck", () => {
    const looks = lineLooks(["---", "tags: #p0", "---", "```", "- [x] code #todone", "```", "### Moon base #todo", "Use `#p0` here."]);
    expect(looks.done).toEqual([]);
    expect(looks.chips).toEqual([{ line: 6, from: 14, to: 19, look: "plain" }]);
  });
});

describe("triage lines", () => {
  const note = [
    "## Beta requests #triage",
    "- Export to CSV",
    "- Calendar view → Phase 25",
    "- Undo history → Future",
    "- ~~Sync to phone~~",
    "",
    "## Notes",
    "- Moved it → Future",
  ];

  it("draws #triage in Oak and #fail in Terracotta", () => {
    const { chips } = lineLooks(["## Beta requests #triage", "- [ ] login works #fail"]);
    expect(chips.map((c) => c.look)).toEqual(["triage", "fail"]);
  });

  it("dims a sorted triage line, and only a triage line", () => {
    expect(lineLooks(note).done.map((d) => d.line)).toEqual([2, 3, 4]);
  });

  it("reads a file-level #triage's bullets", () => {
    expect(lineLooks(["#triage", "", "- Export to CSV", "- Calendar view → Phase 25"]).done.map((d) => d.line)).toEqual([3]);
  });

  it("leaves a task file's #triage alone, as Space Command does", () => {
    expect(lineLooks(note, "/p/PLAN.md").done.map((d) => d.line)).toEqual([4]);
  });
});
