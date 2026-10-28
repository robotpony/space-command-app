import { describe, expect, it } from "vitest";
import { boxSpan, clickBox, isBoxClick } from "../boxes";

describe("box clicks", () => {
  it("finds the box and counts only a click between its brackets", () => {
    const line = "- [ ] feed the dragon #todo";
    expect(boxSpan(line)).toEqual({ open: 2, close: 5 });
    expect([1, 2, 3, 4, 5, 6].map((ch) => isBoxClick(line, ch))).toEqual([false, false, true, true, false, false]);
    expect(isBoxClick("  1. [x] nested", 6)).toBe(true);
    expect(isBoxClick("plain [ ] text", 7)).toBe(false);
  });

  it("ticks a tagged task and swaps its tag, then reopens it", () => {
    expect(clickBox(["- [ ] feed the dragon #todo"], 0)).toBe("- [x] feed the dragon #todone");
    expect(clickBox(["- [X] feed the dragon #todone"], 0)).toBe("- [ ] feed the dragon #todo");
  });

  it("flips only the box under a tagged heading, in a task file, or with no tag", () => {
    expect(clickBox(["### Moon base #todo", "- [ ] pack the cheese"], 1)).toBe("- [x] pack the cheese");
    expect(clickBox(["- [ ] oil the robot"], 0, "/repo/TODO.md")).toBe("- [x] oil the robot");
    expect(clickBox(["- [ ] a plain box"], 0)).toBe("- [x] a plain box");
  });

  it("leaves a line without a box alone", () => {
    expect(clickBox(["- feed the dragon #todo"], 0)).toBeNull();
  });
});
