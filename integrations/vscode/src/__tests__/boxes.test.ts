import { describe, expect, it } from "vitest";
import { boxSpan, clickableBoxes, clickBox, isBoxClick, typedBoxSync } from "../boxes";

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

  it("leaves a box in a code fence alone, and offers no hand there", () => {
    const doc = ["```", "- [ ] feed the dragon #todo", "```", "~~~md", "- [x] done #todone", "~~~", "- [ ] real #todo"];
    expect(clickBox(doc, 1)).toBeNull();
    expect(clickBox(doc, 4)).toBeNull();
    expect(clickBox(doc, 6)).toBe("- [x] real #todone");
    expect(clickableBoxes(doc).map((span) => span !== null)).toEqual([false, false, false, false, false, false, true]);
  });
});

describe("typing into a box", () => {
  it("swaps the tag when x is typed into the box, or the x is cleared", () => {
    expect(typedBoxSync(["- [x] feed the dragon #todo"], 0, 3, 4)).toBe("- [x] feed the dragon #todone");
    expect(typedBoxSync(["- [ ] feed the dragon #todone"], 0, 3, 4)).toBe("- [ ] feed the dragon #todo");
  });

  it("leaves typing outside the box alone", () => {
    expect(typedBoxSync(["- [x] feed the dragon #todo"], 0, 22, 27)).toBeNull();
  });

  it("does nothing when the box and tag agree, or under a tagged heading", () => {
    expect(typedBoxSync(["- [x] feed the dragon #todone"], 0, 3, 4)).toBeNull();
    expect(typedBoxSync(["### Moon base #todo", "- [x] pack the cheese"], 1, 3, 4)).toBeNull();
  });

  it("writes no tag when typing into a box in a code fence", () => {
    expect(typedBoxSync(["```", "- [x] feed the dragon #todo", "```"], 1, 3, 4)).toBeNull();
    expect(typedBoxSync(["```", "- [ ] feed the dragon #todone", "```"], 1, 3, 4)).toBeNull();
  });
});
