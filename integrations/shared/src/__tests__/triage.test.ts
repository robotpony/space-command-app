import { describe, it, expect } from "vitest";
import {
  completeLine,
  completeTaskLine,
  isTriageItem,
  isVocabularyTag,
  kindTagForDetached,
  letGoLine,
  ownKind,
  syncCheckboxToggle,
  taggedHeadingKind,
  tagRole,
  tidyTags,
  triageRecord,
} from "../tags";
import { applyOp, applyToggle, lineContext, targetLines, toggleDone } from "../lineOps";
import { completeAllInBlock, headingProgress, sectionChildren } from "../blockOps";
import { blockAtHeading } from "../blocks";
import { fileKind, isFileKindLine } from "../levels";
import { isFocused, isSnoozedItem, setPriority, toggleFocus, toggleSnooze } from "../tags";

// Space Command 0.140.0: Tag.swift's .triage and .fail, TaggedLinesParser's
// kind(of:), Clipboard/TriageList.swift's TriageRecord.

const NOTE = [
  "# Notes",
  "",
  "## Beta requests #triage",
  "- Export to CSV",
  "- [ ] Dark icons",
  "- ~~Sync to phone~~",
  "- Calendar view → Phase 25",
  "- Undo history → Future",
  "- Check the logs #todo",
  "",
  "## Next #todo",
  "- [ ] Ship it",
];

describe("#triage and #fail tags", () => {
  it("has its own roles", () => {
    expect(tagRole("#triage")).toBe("triage");
    expect(tagRole("#Triage")).toBe("triage");
    expect(tagRole("#fail")).toBe("fail");
    expect(isVocabularyTag("#fail")).toBe(true);
  });

  it("is a kind that wins over idea and task", () => {
    expect(ownKind("- Export #triage #todo")).toBe("triage");
    expect(ownKind("- Export #idea #triage")).toBe("triage");
    expect(taggedHeadingKind("## Beta requests #triage")).toBe("triage");
  });

  it("gives a file its kind from the title or a bare line", () => {
    expect(fileKind(["# Requests #triage", "- [ ] One"])).toBe("triage");
    expect(fileKind(["#triage", "", "- [ ] One"])).toBe("triage");
  });

  it("tidies with the kind tags", () => {
    expect(tidyTags("- Export #p1 #triage")).toEqual({ ok: true, line: "- Export #triage #p1" });
  });

  it("keeps a moved child a triage item", () => {
    expect(kindTagForDetached("- Export", "triage")).toBe("#triage");
  });
});

describe("triage items", () => {
  it("are a #triage heading's children, unless a child has its own kind", () => {
    const children = sectionChildren(NOTE, blockAtHeading(NOTE, 2)!);
    expect(children.map((c) => [c.line, c.kind])).toEqual([
      [3, "triage"], [4, "triage"], [5, "triage"], [6, "triage"], [7, "triage"], [8, "task"],
    ]);
  });

  it("are read from the line's context", () => {
    expect(isTriageItem(NOTE[3], lineContext(NOTE, 3))).toBe(true);
    expect(isTriageItem(NOTE[8], lineContext(NOTE, 8))).toBe(false);
    expect(isTriageItem(NOTE[11], lineContext(NOTE, 11))).toBe(false);
    expect(isTriageItem("- Export #triage")).toBe(true);
  });

  it("aren't read in a task file, where boxes are tasks", () => {
    const plan = ["# Plan", "", "## Asks #triage", "- [ ] Dark icons", "- [ ] Export #triage"];
    const ctx = lineContext(plan, 3, "PLAN.md");
    expect(ctx).toEqual({ headingKind: "task", inTaskFile: true });
    expect(isTriageItem(plan[3], ctx)).toBe(false);
    expect(completeLine(plan[3], ctx)).toEqual({ ok: true, line: "- [x] Dark icons" });
    expect(completeLine(plan[4], lineContext(plan, 4, "PLAN.md"))).toEqual({ ok: true, line: "- [x] Export #triage" });
  });
});

describe("tag writes leave triage lines alone", () => {
  const ctx = { headingKind: "triage" as const };

  it("complete and let go refuse", () => {
    for (const line of ["- Export to CSV", "- [ ] Dark icons", "- Export #triage #todo"]) {
      expect(completeLine(line, ctx).ok).toBe(false);
      expect(completeTaskLine(line, ctx).ok).toBe(false);
      expect(letGoLine(line, ctx).ok).toBe(false);
    }
    expect(completeLine("- Export #triage #todo")).toEqual({ ok: false, reason: "That line is for sorting in Space Command." });
  });

  it("box sync writes nothing", () => {
    expect(syncCheckboxToggle("- [x] Dark icons", ctx)).toBeNull();
    expect(syncCheckboxToggle("- [x] Export #triage #todo")).toBeNull();
  });

  it("complete, reopen, snooze, priority and focus change nothing under a #triage heading", () => {
    const sel = (line: number) => targetLines(NOTE, { fromLine: line, toLine: line, toCh: 0 });
    for (const line of [3, 4, 5, 6, 7]) {
      const targets = sel(line);
      expect(toggleDone(NOTE, targets).changes).toEqual([]);
      expect(applyToggle(NOTE, targets, isSnoozedItem, toggleSnooze, toggleSnooze).changes).toEqual([]);
      expect(applyToggle(NOTE, targets, isFocused, toggleFocus, toggleFocus).changes).toEqual([]);
      expect(applyOp(NOTE, targets, (l) => setPriority(l, 1)).changes).toEqual([]);
    }
    expect(toggleDone(NOTE, sel(3)).reason).toBe("That line is for sorting in Space Command.");
  });

  it("a task child of a #triage heading is still a task", () => {
    expect(toggleDone(NOTE, [8]).changes).toEqual([{ line: 8, text: "- [x] Check the logs #todone" }]);
  });

  it("the heading's commands reach only its task children", () => {
    expect(applyOp(NOTE, targetLines(NOTE, { fromLine: 2, toLine: 2, toCh: 0 }), (l) => setPriority(l, 0)).changes)
      .toEqual([{ line: 8, text: "- Check the logs #todo #p0" }]);
  });

  it("complete all and progress count only tasks", () => {
    const block = blockAtHeading(NOTE, 2)!;
    expect(completeAllInBlock(NOTE, block)).toEqual({
      from: 3, to: block.end, lines: [...NOTE.slice(3, 8), "- [x] Check the logs #todone"],
    });
    expect(headingProgress(NOTE, 2)).toEqual({ done: 0, total: 1 });
  });
});

describe("triageRecord (TriageRecord.read)", () => {
  it("reads a phase, Future or a strike", () => {
    expect(triageRecord("- Calendar view → Phase 25")).toEqual({ phase: "Phase 25" });
    expect(triageRecord("- Undo history → Future  ")).toBe("later");
    expect(triageRecord("- ~~Sync to phone~~")).toBe("drop");
  });

  it("is null while unsorted", () => {
    expect(triageRecord("- Export to CSV")).toBeNull();
    expect(triageRecord("- Phase 25 → later")).toBeNull();
    expect(triageRecord("- A→Future")).toBeNull();
  });
});

// The user, 2026-10-29: a bare #triage line or #triage on the title makes the
// whole file a triage list (question 33), and its plain bullets are items as
// well as its boxes, the one kind whose file level takes them (question 34).
describe("a #triage file", () => {
  const BARE = ["# Beta requests", "", "#triage", "", "- Export to CSV", "- [ ] Dark icons", "Some prose.", "- Check the logs #todo"];
  const TITLED = ["# Beta requests #triage", "", "- Export to CSV", "- [ ] Dark icons"];

  it("takes its kind from a bare line or the title", () => {
    expect(fileKind(BARE)).toBe("triage");
    expect(fileKind(TITLED)).toBe("triage");
  });

  it("reads plain bullets and boxes as triage items, prose as neither", () => {
    expect(isFileKindLine("- Export to CSV", "triage")).toBe(true);
    expect(isFileKindLine("- Export to CSV", "task")).toBe(false);
    expect(isFileKindLine("Some prose.", "triage")).toBe(false);
    expect(isTriageItem(BARE[4], lineContext(BARE, 4))).toBe(true);
    expect(isTriageItem(BARE[5], lineContext(BARE, 5))).toBe(true);
    expect(isTriageItem(TITLED[2], lineContext(TITLED, 2))).toBe(true);
    expect(isTriageItem(BARE[6], lineContext(BARE, 6))).toBe(false);
  });

  it("refuses tag writes on its bullets, but a #todo line still completes", () => {
    expect(applyOp(BARE, [4, 5], (l) => setPriority(l, 1)).changes).toEqual([]);
    expect(toggleDone(BARE, [7]).changes).toEqual([{ line: 7, text: "- [x] Check the logs #todone" }]);
  });

  it("is a plain file in a task file", () => {
    const plan = ["# Plan #triage", "", "- Export to CSV", "- [ ] Dark icons"];
    expect(isTriageItem(plan[2], lineContext(plan, 2, "PLAN.md"))).toBe(false);
    expect(isTriageItem(plan[3], lineContext(plan, 3, "PLAN.md"))).toBe(false);
  });
});

// Space Command 0.141.0 (90105ffb): TriageTests.aTriageFileTakesItsBulletsAndBoxes,
// for both header forms. Outer bullets are items, nested ones notes on them.
describe("a #triage file, as Space Command 0.141.0 reads it", () => {
  const body = [
    "Some prose, not an item.",
    "- Settings search",
    "  - a note on it, not an item",
    "- [ ] Drag between projects",
    "- Widget → Future",
  ];
  const forms = {
    title: ["# Requests #triage", "", ...body],
    bare: ["# Requests", "", "#triage", "", ...body],
  };

  for (const [form, lines] of Object.entries(forms)) {
    it(`reads its items (${form})`, () => {
      const at = (text: string) => lines.indexOf(text);
      const item = (text: string) => isTriageItem(text, lineContext(lines, at(text)));
      expect(fileKind(lines)).toBe("triage");
      expect(item("Some prose, not an item.")).toBe(false);
      expect(item("- Settings search")).toBe(true);
      expect(item("  - a note on it, not an item")).toBe(false);
      expect(item("- [ ] Drag between projects")).toBe(true);
      expect(item("- Widget → Future")).toBe(true);
      expect(triageRecord("- Settings search")).toBeNull();
      expect(triageRecord("- Widget → Future")).toBe("later");
    });
  }

  it("other kinds' files still take no plain bullets", () => {
    expect(isFileKindLine("- Settings search", "idea")).toBe(false);
    expect(isFileKindLine("  - a note on it", "triage")).toBe(false);
  });

  it("reads an unnumbered plan's record (question 47)", () => {
    expect(triageRecord("- Calendar view → Beta requests")).toEqual({ phase: "Beta requests" });
    expect(triageRecord("- Calendar view → beta requests")).toBeNull();
    // Item.text is the whole line (TaggedLinesParser), so a tag after the record stops it, as in Swift.
    expect(triageRecord("- Calendar view → Future #p1")).toBeNull();
    expect(triageRecord("- Convert A → B")).toEqual({ phase: "B" });
  });
});
