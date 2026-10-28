import { describe, expect, it } from "vitest";
import { moveTargets, planMove, quickAdd } from "../moves";

describe("Quick Add TODO", () => {
  it("starts a task on a blank line, cursor after the box", () => {
    expect(quickAdd("")).toEqual({ text: "- [ ] #todo ", cursor: 6 });
    expect(quickAdd("  ")).toEqual({ text: "  - [ ] #todo ", cursor: 8 });
  });

  it("tags a line that has text", () => {
    expect(quickAdd("water the robot ferns  ")).toEqual({ text: "water the robot ferns #todo", cursor: 27 });
  });
});

describe("Move TODO", () => {
  it("cuts a task with its sub-items and appends it to the target", () => {
    const lines = ["- [ ] tune the rover #todo", "  - check the wheels", "- [ ] pack the cheese #todo"];
    expect(planMove(lines, 0, "# Later\n")).toEqual({
      edit: { from: 0, to: 2, lines: [] },
      target: "# Later\n- [ ] tune the rover #todo\n  - check the wheels\n",
      extra: 1,
    });
  });

  it("gives a child of a tagged heading the heading's tag", () => {
    const lines = ["### Moon base #todo", "- [ ] pack the cheese", "- [ ] name the crater"];
    const plan = planMove(lines, 1, "");
    expect("target" in plan && plan.target).toBe("- [ ] pack the cheese #todo\n");
  });

  it("refuses prose", () => {
    expect(planMove(["plain prose"], 0, "")).toEqual({ message: "The cursor isn't on a task, an idea or a tagged heading." });
  });

  it("offers recent targets, then open files, then the rest, never the source", () => {
    expect(moveTargets("/w/a.md", ["/w/c.md"], ["/w/a.md", "/w/b.md"], ["/w/z.md", "/w/c.md", "/w/b.md", "/w/d.md"])).toEqual([
      "/w/c.md", "/w/b.md", "/w/d.md", "/w/z.md",
    ]);
  });
});
