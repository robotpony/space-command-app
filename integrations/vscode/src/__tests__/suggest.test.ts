import { describe, expect, it } from "vitest";
import { atSuggestions, atTrigger, formatDate, tagSuggestions, tagTrigger } from "../suggest";

const labels = (list: { label: string }[]) => list.map((s) => s.label);

describe("triggers", () => {
  it("fires on # where Space Command reads a tag", () => {
    expect(tagTrigger("- [ ] tune the rover #p")).toEqual({ start: 21, query: "p" });
    expect(tagTrigger("(#to")).toEqual({ start: 1, query: "to" });
    expect(tagTrigger("[#id")).toEqual({ start: 1, query: "id" });
    expect(tagTrigger("#")).toBeNull();
    expect(tagTrigger("[[#Setup")).toBeNull();
    expect(tagTrigger("issue#12")).toBeNull();
  });

  it("fires on @ at a word's start", () => {
    expect(atTrigger("ask @Ri")).toEqual({ start: 4, query: "ri" });
    expect(atTrigger("mail me@home")).toBeNull();
  });
});

describe("tag suggestions", () => {
  const doc = ["- [ ] a #todo #moonbase", "- [ ] b #todo #moonbase #rover", "```", "#incode", "```", "- now #mo"];

  it("puts the vocabulary first, aliases only when typed toward", () => {
    expect(labels(tagSuggestions("", doc, 5)).slice(0, 12)).toEqual([
      "#todo", "#todone", "#idea", "#principle", "#triage", "#focus", "#p0", "#p1", "#p2", "#p3", "#p4", "#snooze",
    ]);
    expect(labels(tagSuggestions("todo", doc, 5))).toEqual(["#todo", "#todone", "#todos", "#todones"]);
  });

  it("then the file's own tags by use, never code or the line being typed", () => {
    expect(labels(tagSuggestions("", doc, 5)).slice(12)).toEqual(["#moonbase", "#rover"]);
    expect(tagSuggestions("mo", doc, 5)[0]).toEqual({ label: "#moonbase", insert: "#moonbase ", hint: "2 in this file" });
  });
});

describe("@ suggestions", () => {
  const day = new Date(2026, 9, 28);

  it("gives dates in the chosen format, then @me, then the file's task handles", () => {
    const doc = ["- [ ] call the moon @Riya #todo", "Prose about @nobody.", "- [ ] ask @riya again #todo"];
    const list = atSuggestions("", doc, day, "YYYY-MM-DD");
    expect(labels(list)).toEqual(["@date", "@today", "@tomorrow", "@yesterday", "@me", "@Riya"]);
    expect(list[2]).toEqual({ label: "@tomorrow", insert: "2026-10-29", hint: "Tomorrow's date: 2026-10-29" });
    expect(labels(atSuggestions("ri", doc, day, "YYYY-MM-DD"))).toEqual(["@Riya"]);
  });

  it("formats the plugin's dates", () => {
    expect(formatDate(day, "dddd, MMMM Do")).toBe("Wednesday, October 28th");
    expect(formatDate(new Date(2026, 6, 1), "ddd, MMM D")).toBe("Wed, Jul 1");
    expect(formatDate(new Date(2026, 6, 12), "D/M/YYYY")).toBe("12/7/2026");
    expect(formatDate(new Date(2026, 6, 22), "MMMM Do")).toBe("July 22nd");
  });
});
