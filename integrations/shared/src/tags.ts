/**
 * Space Command's tag vocabulary and write rules, one place (PLAN.md ›
 * "Space Command's write rules"). Pure, line-in/line-out. Mirrors Space
 * Command's `Tags/Tag.swift`, `Tags/TagExtractor.swift`,
 * `Mutations/Mutator.swift` and `Mutations/LineEdit.swift`.
 *
 * Rules kept here: tags are renamed in place and keep their alias form
 * (#todo ↔ #todone, #todos ↔ #todones) and their case (#TODO → #TODONE);
 * new tags go at the end of the line; no date stamp is ever written; a
 * struck line is never "fixed" by the checkbox sync; a line under a tagged
 * heading never gains a kind tag. Section rules follow Space Command's
 * TaggedLinesParser.swift: any heading level opens a section when it
 * carries an open kind tag, a done heading (`#todone`) doesn't, and a
 * child's own kind tag wins over the heading's. A triage line (`#triage`,
 * sorted in Space Command with Plan · Later · Drop) takes none of the tag
 * writes: Space Command writes its record.
 */

import { headingLevel } from "./blocks";

export const TASK_TAGS = ["#todo", "#todos"] as const;
export const DONE_TAGS = ["#todone", "#todones"] as const;
export const IDEA_TAGS = ["#idea", "#ideas", "#ideation"] as const;
export const PRINCIPLE_TAGS = ["#principle", "#principles"] as const;
/** A line to sort: Plan · Later · Drop, in Space Command. */
export const TRIAGE_TAG = "#triage";
export const KIND_TAGS: readonly string[] = [...TASK_TAGS, ...DONE_TAGS, ...IDEA_TAGS, ...PRINCIPLE_TAGS, TRIAGE_TAG];
export const FOCUS_TAG = "#focus";
export const PRIORITY_TAGS = ["#p0", "#p1", "#p2", "#p3", "#p4"] as const;
/** The tag snooze writes. */
export const SNOOZE_TAG = "#snooze";
/** Read as snoozed; `#future` and `#snoozed` are never written or renamed, only removed by unsnooze. */
export const SNOOZE_TAGS = [SNOOZE_TAG, "#snoozed", "#future"] as const;
/** A test that failed, in a test file. */
export const FAIL_TAG = "#fail";

export type ItemKind = "task" | "idea" | "principle" | "triage";

/** What a tag means to Space Command. Every tag outside the vocabulary is a project/category tag. */
export type TagRole = "todo" | "todone" | "idea" | "principle" | "triage" | "focus" | "priority" | "snooze" | "fail" | "category";

export function tagRole(tag: string): TagRole {
  const name = tag.toLowerCase();
  if ((TASK_TAGS as readonly string[]).includes(name)) return "todo";
  if ((DONE_TAGS as readonly string[]).includes(name)) return "todone";
  if ((IDEA_TAGS as readonly string[]).includes(name)) return "idea";
  if ((PRINCIPLE_TAGS as readonly string[]).includes(name)) return "principle";
  if (name === TRIAGE_TAG) return "triage";
  if (name === FOCUS_TAG) return "focus";
  if ((PRIORITY_TAGS as readonly string[]).includes(name)) return "priority";
  if ((SNOOZE_TAGS as readonly string[]).includes(name)) return "snooze";
  // A dated snooze, `#snooze/2026-12-20`, as Space Command reads it (0.171.0);
  // a date that doesn't parse is still a snooze. It wakes at the start of
  // its day (snoozedByTags).
  const slash = name.indexOf("/");
  if (slash > 0 && (SNOOZE_TAGS as readonly string[]).includes(name.slice(0, slash))) return "snooze";
  if (name === FAIL_TAG) return "fail";
  return "category";
}

export function isVocabularyTag(tag: string): boolean {
  return tagRole(tag) !== "category";
}

/** Where a line sits, as far as the write rules care. */
export interface LineContext {
  /**
   * Kind the line takes from above, if any: the tagged heading it sits
   * under, or the file's bare kind line (levels.ts). The tag is there, not
   * on the line.
   */
  headingKind?: ItemKind;
  /** The line is a tagged heading with child lines (completion refuses). */
  headingHasChildren?: boolean;
  /**
   * The line is in a well-known task file (`PLAN.md`, `TODO.md`, …), where
   * `#triage` isn't read: its boxes are tasks there, as in Space Command.
   */
  inTaskFile?: boolean;
  /** The line is inside (or opens or closes) a code fence, where tags are never items. */
  fenced?: boolean;
  /**
   * The snooze tag the line takes from its heading or file (levels.ts),
   * when it has none of its own; whether it holds depends on the day.
   */
  inheritedSnooze?: string;
}

export type WriteResult = { ok: true; line: string } | { ok: false; reason: string };

// MARK: - Finding tags

/** A tag as written on a line. */
export interface FoundTag {
  /** As written, `#` included (`#Todos`). */
  raw: string;
  /** Lower-cased, `#` included. */
  name: string;
  /** UTF-16 offsets in the line, `#` included; `to` is exclusive. */
  from: number;
  to: number;
}

/**
 * Per-index flag: true inside an inline code span, backticks included. A
 * run of N backticks opens a span that closes at the next run of exactly
 * N; an unclosed run is literal text (TagExtractor.codeSpanMask).
 */
export function codeSpanMask(line: string): boolean[] {
  const mask: boolean[] = new Array(line.length).fill(false);
  const runLength = (from: number) => {
    let end = from;
    while (line[end] === "`") end++;
    return end - from;
  };
  let i = 0;
  while (i < line.length) {
    if (line[i] !== "`") { i++; continue; }
    const open = runLength(i);
    let search = i + open;
    let closed = false;
    while (search < line.length) {
      if (line[search] === "`") {
        const run = runLength(search);
        if (run === open) {
          mask.fill(true, i, search + run);
          i = search + run;
          closed = true;
          break;
        }
        search += run;
      } else {
        search++;
      }
    }
    if (!closed) i += open;
  }
  return mask;
}

const TAG = /#[\p{L}\p{N}_/-]+/gu;

/**
 * Per-index flag: true for every unit of a wikilink or embed (`[[…]]`,
 * `![[…]]`), of an image, `![alt](src)` or `![alt][ref]`, and of a link's
 * target, the `(url)` or `[ref]` after its text. Brackets nest; a `[` with no target after its `]` is plain text.
 * Code spans are skipped, so a bracket in one doesn't count
 * (TagExtractor.linkMask).
 */
export function linkMask(line: string, code: boolean[]): boolean[] {
  const mask: boolean[] = new Array(line.length).fill(false);
  /** The index of the closer matching the opener at `start`, or null. */
  const closer = (start: number, open: string, close: string): number | null => {
    let depth = 0;
    for (let i = start; i < line.length; i++) {
      if (code[i]) continue;
      // An escaped bracket is text.
      if (line[i] === "\\") { i++; continue; }
      if (line[i] === open) depth++;
      if (line[i] === close && --depth === 0) return i;
    }
    return null;
  };
  let i = 0;
  while (i < line.length) {
    // A wikilink, `[[Note#Heading]]` or embed `![[…]]`, is masked whole, so
    // `[[#Setup]]` isn't a tag (the user, 2026-10-22, question 26).
    if (line.startsWith("[[", i) && !code[i] && !code[i + 1]) {
      const end = line.indexOf("]]", i + 2);
      if (end !== -1 && !code[end]) {
        const isEmbed = i > 0 && line[i - 1] === "!" && !code[i - 1];
        mask.fill(true, isEmbed ? i - 1 : i, end + 2);
        i = end + 2;
        continue;
      }
    }
    const text = line[i] === "[" && !code[i] && (i === 0 || line[i - 1] !== "\\") ? closer(i, "[", "]") : null;
    if (text === null || text + 1 >= line.length) { i++; continue; }
    const next = line[text + 1];
    const target = next === "(" ? closer(text + 1, "(", ")") : next === "[" ? closer(text + 1, "[", "]") : null;
    if (target === null) { i++; continue; }
    const isImage = i > 0 && line[i - 1] === "!" && !code[i - 1];
    mask.fill(true, isImage ? i - 1 : text + 1, target + 1);
    // A link's text is read on, for an image inside it.
    i = isImage ? target + 1 : i + 1;
  }
  return mask;
}

/**
 * Per-index flag: true where a tag or mention can't come from: inline code
 * spans, images (alt text and source), and links' targets
 * (TagExtractor.skipMask).
 */
export function skipMask(line: string): boolean[] {
  const code = codeSpanMask(line);
  const links = linkMask(line, code);
  return code.map((c, i) => c || links[i]);
}

/**
 * Tags on a line, Space Command's way: a `#` at the start of the line,
 * after whitespace, or right after `(` or `[` (so "(#todo find link)" in
 * prose is a task), running over letters, digits, `_`, `-` and `/`, with at
 * least one non-digit (`#123` is an issue number). Tags in inline code
 * spans, images and link targets are skipped; fenced code is the caller's
 * job.
 */
export function findTags(line: string): FoundTag[] {
  const mask = skipMask(line);
  const tags: FoundTag[] = [];
  for (const match of line.matchAll(TAG)) {
    const from = match.index!;
    if (mask[from] || (from > 0 && !/[\s([]/.test(line[from - 1]))) continue;
    if (/^#\d+$/.test(match[0])) continue;
    tags.push({ raw: match[0], name: match[0].toLowerCase(), from, to: from + match[0].length });
  }
  return tags;
}

/** Tags on the line outside code spans and link targets, lower-cased. */
export function lineTags(line: string): string[] {
  return findTags(line).map((t) => t.name);
}

export function hasAnyTag(line: string, tags: readonly string[]): boolean {
  return lineTags(line).some((t) => tags.includes(t));
}

/**
 * Kind named by the line's own open kind tag, if any: triage over idea
 * over principle over task, as in TaggedLinesParser.kind(of:): a line
 * tagged `#todo` and `#idea` is an idea not yet made a task.
 */
export function ownKind(line: string): ItemKind | null {
  if (hasAnyTag(line, [TRIAGE_TAG])) return "triage";
  if (hasAnyTag(line, IDEA_TAGS)) return "idea";
  if (hasAnyTag(line, PRINCIPLE_TAGS)) return "principle";
  if (hasAnyTag(line, TASK_TAGS)) return "task";
  return null;
}

/**
 * Kind of a heading that opens a tagged section, or null. A done heading
 * (`#todone`/`#todones`) closes rather than opens one.
 */
export function taggedHeadingKind(line: string): ItemKind | null {
  if (!headingLevel(line) || hasAnyTag(line, DONE_TAGS)) return null;
  return ownKind(line);
}

export function isTaggedHeading(line: string): boolean {
  return taggedHeadingKind(line) !== null;
}

/**
 * True for a line Space Command sorts rather than ticks: its own `#triage`,
 * or a child of a `#triage` heading or file without a kind tag of its own.
 * Never in a well-known task file. Every tag write refuses it.
 */
export function isTriageItem(line: string, ctx: LineContext = {}): boolean {
  if (ctx.inTaskFile) return false;
  const own = ownKind(line);
  if (own) return own === "triage";
  return ctx.headingKind === "triage" && !hasAnyTag(line, DONE_TAGS);
}

export const TRIAGE_REFUSAL: WriteResult = { ok: false, reason: "That line is for sorting in Space Command." };

/**
 * Where a sorted triage line went (TriageRecord): into a plan's phase
 * (`Phase 25`, or an unnumbered plan's `Beta requests`), Future, or dropped.
 */
export type TriageRecord = { phase: string } | "later" | "drop";

/** A capital, then no tag or arrow, to the end of the line (TriageRecord.pattern, 0.141.0). */
const TRIAGE_RECORD = /\s→\s(\p{Lu}[^→#]*?)\s*$/u;

/**
 * The record a triage line carries, or null while it's unsorted: ` → Phase
 * 25`, ` → Beta requests` or ` → Future` at its end, or the line struck
 * through (TriageRecord.read).
 */
export function triageRecord(line: string): TriageRecord | null {
  const match = line.match(TRIAGE_RECORD);
  if (match) return match[1] === "Future" ? "later" : { phase: match[1] };
  return isStruck(line) ? "drop" : null;
}

// MARK: - Line edits

function splice(line: string, from: number, to: number, insert: string): string {
  return line.slice(0, from) + insert + line.slice(to);
}

/** `to`, written in the case style of `tag` (`#TODO` → `#TODONE`). */
function inCaseOf(tag: FoundTag, to: string): string {
  const shouted = tag.raw === tag.raw.toUpperCase() && tag.raw !== tag.raw.toLowerCase();
  return shouted ? to.toUpperCase() : to;
}

/**
 * Renames every tag named in `renames` (lower-case name → new tag), in
 * place. With `dropStamp`, an `@YYYY-MM-DD` directly after a renamed tag
 * goes too (for reopening legacy `#todone @2026-05-08` lines).
 */
function renameTags(line: string, renames: Record<string, string>, dropStamp = false): string {
  const tags = findTags(line).filter((t) => t.name in renames);
  // Right to left, so earlier offsets stay valid.
  for (const tag of tags.reverse()) {
    let to = tag.to;
    if (dropStamp) {
      const stamp = line.slice(to).match(/^\s+@\d{4}-\d{2}-\d{2}(?![\w-])/);
      if (stamp) to += stamp[0].length;
    }
    line = splice(line, tag.from, to, inCaseOf(tag, renames[tag.name]));
  }
  return line;
}

/** Removes each tag and one space beside it (the one before, else the one after). */
function removeTags(line: string, tags: FoundTag[]): string {
  for (const tag of [...tags].sort((a, b) => b.from - a.from)) {
    let { from, to } = tag;
    if (from > 0 && line[from - 1] === " ") from--;
    else if (line[to] === " ") to++;
    line = splice(line, from, to, "");
  }
  return line;
}

function tagsWithRole(line: string, role: TagRole): FoundTag[] {
  return findTags(line).filter((t) => tagRole(t.name) === role);
}

/**
 * Appends a tag at the end of the line's text, before any trailing
 * whitespace, so a Markdown hard break stays one (Space Command: new tags
 * always go last).
 */
export function appendTag(line: string, tag: string): string {
  const end = line.trimEnd().length;
  return splice(line, end, end, end === 0 ? tag : ` ${tag}`);
}

const BOX = /^(\s*(?:[-*+]|\d+[.)])\s+)\[([ xX])\]/;
const BULLET = /^(\s*(?:[-*+]|\d+[.)])\s+)/;
const CONTENT_START = /^(?:\s*(?:[-*+]|\d+[.)])\s+(?:\[[ xX]\]\s*)?|#{1,6}\s+|\s*)/;

/** true/false for a checked/unchecked task box, null for a line without one. */
export function boxState(line: string): boolean | null {
  const match = line.match(BOX);
  return match ? match[2] !== " " : null;
}

function setBox(line: string, checked: boolean): string {
  return line.replace(BOX, `$1[${checked ? "x" : " "}]`);
}

/**
 * Span of the item's own text: after the list marker and box (or heading
 * marks, or indent), before the trailing run of tags and whitespace
 * (LineEdit.textSpan).
 */
function textSpan(line: string): [number, number] {
  const start = line.match(CONTENT_START)![0].length;
  const tags = findTags(line).filter((t) => t.from >= start);
  let end = line.length;
  for (;;) {
    while (end > start && /[ \t]/.test(line[end - 1])) end--;
    const last = tags[tags.length - 1];
    if (!last || last.to !== end) break;
    end = last.from;
    tags.pop();
  }
  return [start, Math.max(start, end)];
}

/** `~~…~~` around the line's text (after any list marker and box): Space Command's "Let Go". */
export function isStruck(line: string): boolean {
  const body = line.replace(BOX, "").replace(BULLET, "").trim();
  return /^~~.+~~/.test(body);
}

/** Wraps the item's text in `~~`, leaving trailing tags outside. Null when there's no text. */
function strikeThrough(line: string): string | null {
  const [start, end] = textSpan(line);
  if (end === start) return null;
  return splice(splice(line, end, end, "~~"), start, start, "~~");
}

/** Removes the `~~` wrapping the item's text, or null when it isn't wrapped. */
function unstrike(line: string): string | null {
  const [start, end] = textSpan(line);
  const text = line.slice(start, end);
  if (text.length < 4 || !text.startsWith("~~") || !text.endsWith("~~")) return null;
  return splice(splice(line, end - 2, end, ""), start, start + 2, "");
}

const DONE_FORM: Record<string, string> = { "#todo": "#todone", "#todos": "#todones" };
const OPEN_FORM: Record<string, string> = { "#todone": "#todo", "#todones": "#todos" };
const TASK_FORM_OF_IDEA: Record<string, string> = { "#idea": "#todo", "#ideas": "#todos", "#ideation": "#todo" };

// MARK: - Completion

/**
 * Complete a task line (Space Command's rule):
 * - `- [ ] text #todo` → `- [x] text #todone` (aliases kept)
 * - `- text #todo` → `- [x] text #todone` (box inserted)
 * - under a tagged heading: the box toggles, no tag is written
 * - a tagged heading with children: refused
 * - a struck line, or one already done: refused, left alone
 */
export function completeTaskLine(line: string, ctx: LineContext = {}): WriteResult {
  if (isTriageItem(line, ctx)) return TRIAGE_REFUSAL;
  if (isStruck(line)) return { ok: false, reason: "That line is already done." };

  const hasTask = hasAnyTag(line, TASK_TAGS);

  if (headingLevel(line)) {
    if (ctx.headingHasChildren) {
      return { ok: false, reason: "Complete the items under this heading one by one." };
    }
    if (!hasTask) return { ok: false, reason: "That heading isn't a task." };
    return { ok: true, line: renameTags(line, DONE_FORM) };
  }

  const box = boxState(line);

  if (hasAnyTag(line, [...IDEA_TAGS, ...PRINCIPLE_TAGS]) && !hasTask) {
    return { ok: false, reason: "That line isn't a task." };
  }

  if (ctx.headingKind === "task" && !hasTask && !hasAnyTag(line, DONE_TAGS)) {
    if (box === true) return { ok: false, reason: "That item is already done." };
    if (box === false) return { ok: true, line: setBox(line, true) };
    // A TODO line with no box or tag of its own is struck through, which
    // reads as done everywhere (Mutator.complete, question 112).
    if (isTodoMarked(line)) return strikeResult(line);
    if (BULLET.test(line)) return { ok: true, line: line.replace(BULLET, "$1[x] ") };
    return { ok: false, reason: "That line isn't a task." };
  }

  if (!hasTask) {
    return hasAnyTag(line, DONE_TAGS)
      ? { ok: false, reason: "That item is already done." }
      : { ok: false, reason: "That line isn't a task." };
  }

  let out = renameTags(line, DONE_FORM);
  if (box === false) out = setBox(out, true);
  else if (box === null && BULLET.test(out)) out = out.replace(BULLET, "$1[x] ");
  return { ok: true, line: out };
}

/**
 * "Let Go" an idea or principle: tags are left alone. A box is checked
 * (Space Command's Mutator checks a box when there is one); a line with
 * no box is struck through, trailing tags left outside the `~~`.
 */
export function letGoLine(line: string, ctx: LineContext = {}): WriteResult {
  if (isTriageItem(line, ctx)) return TRIAGE_REFUSAL;
  if (isStruck(line) || boxState(line) === true) return { ok: false, reason: "That line is already done." };
  if (headingLevel(line) && ctx.headingHasChildren) {
    return { ok: false, reason: "Complete the items under this heading one by one." };
  }
  if (boxState(line) === false) return { ok: true, line: setBox(line, true) };
  return strikeResult(line);
}

function strikeResult(line: string): WriteResult {
  const struck = strikeThrough(line);
  return struck ? { ok: true, line: struck } : { ok: false, reason: "That line has no text to strike through." };
}

/**
 * Mark done, whatever the line is: tasks by `completeTaskLine`, ideas and
 * principles by `letGoLine`. A child's own kind tag wins over its heading's.
 */
export function completeLine(line: string, ctx: LineContext = {}): WriteResult {
  if (isTriageItem(line, ctx)) return TRIAGE_REFUSAL;
  const kind = ownKind(line) ?? (hasAnyTag(line, DONE_TAGS) ? "task" : ctx.headingKind ?? "task");
  // A `#triage` line in a task file is one of its tasks.
  return kind === "task" || kind === "triage" ? completeTaskLine(line, ctx) : letGoLine(line, ctx);
}

/**
 * Reopen a done line (Space Command's rule): the box unchecked,
 * `#todone` → `#todo` (aliases kept, a legacy `@date` after it dropped),
 * and a struck line unstruck. Under a tagged heading that's only the box.
 */
export function reopenLine(line: string): WriteResult {
  let out = line;
  if (boxState(out) === true) out = setBox(out, false);
  out = renameTags(out, OPEN_FORM, true);
  out = unstrike(out) ?? out;
  return out !== line ? { ok: true, line: out } : { ok: false, reason: "That item isn't done." };
}

/**
 * The tag write that follows a checkbox toggle, or null for none. `line`
 * is the line *after* the toggle; its box state says which way it went.
 * - checked with `#todo(s)` → `#todone(s)`; unchecked with `#todone(s)` → `#todo(s)`
 * - under a tagged heading: nothing (the heading carries the tag)
 * - struck lines, idea, principle and triage lines: nothing
 * - lines in a code fence: nothing (tags there are never items)
 */
export function syncCheckboxToggle(line: string, ctx: LineContext = {}): string | null {
  if (ctx.fenced) return null;
  const box = boxState(line);
  if (box === null || isStruck(line) || isTriageItem(line, ctx)) return null;
  if (hasAnyTag(line, [...IDEA_TAGS, ...PRINCIPLE_TAGS])) return null;

  // Under a tagged heading the box is the whole state — unless the child
  // carries its own task tag, which then follows the box like any other line.
  if (ctx.headingKind && !hasAnyTag(line, [...TASK_TAGS, ...DONE_TAGS])) return null;

  // Both forms present (e.g. `#todo … #todone`): the line already reads done/open.
  if (box && (hasAnyTag(line, DONE_TAGS) || !hasAnyTag(line, TASK_TAGS))) return null;
  if (!box && (hasAnyTag(line, TASK_TAGS) || !hasAnyTag(line, DONE_TAGS))) return null;

  return box ? renameTags(line, DONE_FORM) : renameTags(line, OPEN_FORM, true);
}

// MARK: - Other tag writes

/**
 * Set priority 0–4, or null for none: the first `#pN` is replaced in
 * place and any others dropped; appended when there's none. A priority
 * inherited from a heading isn't on the line, so "none" refuses there.
 */
export function setPriority(line: string, priority: number | null): WriteResult {
  const existing = tagsWithRole(line, "priority");
  if (priority === null) {
    if (existing.length === 0) return { ok: false, reason: "It has no priority." };
    return { ok: true, line: removeTags(line, existing) };
  }
  const tag = PRIORITY_TAGS[priority];
  if (!tag) return { ok: false, reason: `There's no priority ${priority}.` };
  if (existing.length === 0) return { ok: true, line: appendTag(line, tag) };
  if (existing.length === 1 && existing[0].name === tag) return { ok: false, reason: `Already ${tag}.` };
  const [first, ...others] = existing;
  // `first` is leftmost, so removing the others leaves its offsets valid.
  const trimmed = removeTags(line, others);
  return { ok: true, line: splice(trimmed, first.from, first.to, tag) };
}

export function isFocused(line: string): boolean {
  return tagsWithRole(line, "focus").length > 0;
}

/** Focus appends `#focus`; unfocus removes every `#focus` on the line. */
export function toggleFocus(line: string): WriteResult {
  const focus = tagsWithRole(line, "focus");
  return focus.length
    ? { ok: true, line: removeTags(line, focus) }
    : { ok: true, line: appendTag(line, FOCUS_TAG) };
}

// MARK: - Snooze

/** A calendar day, with no time or zone of its own (Space Command's SnoozeDay). */
export interface CalendarDay {
  year: number;
  month: number;
  day: number;
}

/**
 * `2026-12-20`, strictly: four digits, two, two, and a real date; else
 * null (SnoozeDay's init).
 */
export function parseDay(text: string): CalendarDay | null {
  const match = text.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!match) return null;
  const [year, month, day] = [Number(match[1]), Number(match[2]), Number(match[3])];
  const date = new Date(year, month - 1, day);
  if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) return null;
  return { year, month, day };
}

/** The day `date` falls on, local time. */
export function dayOf(date: Date): CalendarDay {
  return { year: date.getFullYear(), month: date.getMonth() + 1, day: date.getDate() };
}

/** Midnight at the start of `day`, local time. */
export function dayStart(day: CalendarDay): Date {
  return new Date(day.year, day.month - 1, day.day);
}

/** `2026-12-20`. */
export function formatDay(day: CalendarDay): string {
  const pad = (n: number, w: number) => String(n).padStart(w, "0");
  return `${pad(day.year, 4)}-${pad(day.month, 2)}-${pad(day.day, 2)}`;
}

/** The day `days` later (earlier when negative). */
export function addDays(day: CalendarDay, days: number): CalendarDay {
  return dayOf(new Date(day.year, day.month - 1, day.day + days));
}

/** The day `months` later, clamped to the month's end (Jan 31 + 1 is Feb 28), as Calendar does. */
export function addMonths(day: CalendarDay, months: number): CalendarDay {
  const first = new Date(day.year, day.month - 1 + months, 1);
  const last = new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate();
  return { year: first.getFullYear(), month: first.getMonth() + 1, day: Math.min(day.day, last) };
}

/** Milliseconds from `now` to the start of the next local day: when a dated snooze can wake. */
export function msUntilNextDay(now: Date = new Date()): number {
  return dayStart(addDays(dayOf(now), 1)).getTime() - now.getTime();
}

/** The tag a snooze until `day` writes: `#snooze/2026-12-20`, or `#snooze` with no day. */
export function snoozeTagFor(day: CalendarDay | null): string {
  return day ? `${SNOOZE_TAG}/${formatDay(day)}` : SNOOZE_TAG;
}

/** Snooze Until…'s lengths, as Space Command's Snooze menus list them (Pick a Date… aside). */
export type SnoozeLength = "tomorrow" | "week" | "month" | "none";

export const SNOOZE_LENGTHS: readonly { length: SnoozeLength; title: string }[] = [
  { length: "tomorrow", title: "Tomorrow" },
  { length: "week", title: "In a Week" },
  { length: "month", title: "In a Month" },
  { length: "none", title: "No Date" },
];

/** The day a length wakes, counted from the day `now` falls on; null for No Date. */
export function snoozeLengthDay(length: SnoozeLength, now: Date = new Date()): CalendarDay | null {
  const today = dayOf(now);
  switch (length) {
    case "tomorrow": return addDays(today, 1);
    case "week": return addDays(today, 7);
    case "month": return addMonths(today, 1);
    case "none": return null;
  }
}

/**
 * Pick a Date…'s typed day: a `2026-12-20` from tomorrow on, as the app's
 * calendar allows, or why not.
 */
export function pickedDay(text: string, now: Date = new Date()): { day: CalendarDay } | { reason: string } {
  const day = parseDay(text.trim());
  if (!day) return { reason: "Write the day as 2026-12-20." };
  if (dayStart(day) <= now) return { reason: "Pick a day after today." };
  return { day };
}

/**
 * The day a dated snooze tag (`#snooze/2026-12-20`, or an alias) wakes, or
 * null for a bare snooze or a date that doesn't parse (read as bare), as
 * Space Command's Tag.snoozeDay reads it: everything after the first `/`.
 */
export function snoozeDay(tag: string): CalendarDay | null {
  const slash = tag.indexOf("/");
  if (slash < 0 || tagRole(tag) !== "snooze") return null;
  return parseDay(tag.slice(slash + 1));
}

/**
 * Whether a list of tags (a line's own, then what it inherits, levels.ts)
 * reads as snoozed at `now`: the first snooze tag rules, a bare one until
 * it's taken off, a dated one until the start of its day, local time. A
 * spent date is awake, and stays as the record (Space Command 0.171.0).
 */
export function snoozedByTags(tags: readonly string[], now: Date = new Date()): boolean {
  const tag = tags.find((t) => tagRole(t) === "snooze");
  if (!tag) return false;
  const day = snoozeDay(tag);
  return day === null || now < dayStart(day);
}

/**
 * Whether one snooze tag still holds at `now`: a bare one, or a date not
 * yet come. A spent one is drawn as a record, not as a snooze.
 */
export function snoozeTagHolds(tag: string, now: Date = new Date()): boolean {
  return tagRole(tag) === "snooze" && snoozedByTags([tag], now);
}

/** Snoozed by the line's own tags at `now`; a spent dated snooze isn't. */
export function isSnoozed(line: string, now: Date = new Date()): boolean {
  return snoozedByTags(lineTags(line), now);
}

/**
 * Snoozed as an item at `now`: by its own snooze tag, spent or not, else
 * by the one it inherits (`ctx.inheritedSnooze`, from lineContext), as
 * Space Command's Item.isSnoozed reads it.
 */
export function isSnoozedItem(line: string, ctx: LineContext = {}, now: Date = new Date()): boolean {
  const tags = lineTags(line);
  return snoozedByTags(ctx.inheritedSnooze ? [...tags, ctx.inheritedSnooze] : tags, now);
}

/**
 * Snooze until `day` (null: no date, a bare `#snooze`), Space Command's
 * Mutator.snooze: with no snooze tag of its own the tag goes at the end,
 * unless its heading or file is snoozed now; otherwise the first snooze
 * tag is replaced in place and any others dropped, always written as
 * `#snooze`, never `#future` or `#snoozed`. Refused when nothing would
 * change: bare for bare, or the same day already written.
 */
export function snoozeUntil(line: string, day: CalendarDay | null, ctx: LineContext = {}, now: Date = new Date()): WriteResult {
  const tag = snoozeTagFor(day);
  const [first, ...others] = tagsWithRole(line, "snooze");
  if (!first) {
    if (isSnoozedItem(line, ctx, now)) return { ok: false, reason: "Its heading is snoozed." };
    return { ok: true, line: appendTag(line, tag) };
  }
  if (!day && [first, ...others].every((t) => !t.name.includes("/"))) return { ok: false, reason: "Already snoozed." };
  if (day && others.length === 0 && first.name === tag) return { ok: false, reason: `Already snoozed until ${formatDay(day)}.` };
  // `first` is leftmost, so removing the others leaves its offsets valid.
  return { ok: true, line: splice(removeTags(line, others), first.from, first.to, tag) };
}

/**
 * Toggle snooze's on: snooze until tomorrow, `#snooze/<tomorrow>`, as
 * Space Command's S does at its default length.
 */
export function snoozeLine(line: string, ctx: LineContext = {}, now: Date = new Date()): WriteResult {
  return snoozeUntil(line, snoozeLengthDay("tomorrow", now), ctx, now);
}

/**
 * Unsnooze removes every snooze tag on the line, `#future` and `#snoozed`
 * included, only while the item is snoozed now. It refuses a spent dated
 * snooze: that tag is the record that it was snoozed, and stays; and a
 * line snoozed only from above, whose heading's tag is the one to take
 * off (Space Command's Mutator.unsnooze).
 */
export function unsnoozeLine(line: string, ctx: LineContext = {}, now: Date = new Date()): WriteResult {
  const snoozes = tagsWithRole(line, "snooze");
  const snoozedNow = isSnoozedItem(line, ctx, now);
  if (snoozes.length === 0) return { ok: false, reason: snoozedNow ? "Its heading is snoozed." : "It isn't snoozed." };
  if (!snoozedNow) return { ok: false, reason: "It isn't snoozed." };
  return { ok: true, line: removeTags(line, snoozes) };
}

/** Unsnooze while snoozed now, else snooze until tomorrow. */
export function toggleSnooze(line: string, ctx: LineContext = {}, now: Date = new Date()): WriteResult {
  return isSnoozedItem(line, ctx, now) ? unsnoozeLine(line, ctx, now) : snoozeLine(line, ctx, now);
}

/**
 * Make a task from an idea: `#idea`/`#ideation` → `#todo`, `#ideas` →
 * `#todos`, in place. An untagged child of an idea heading gains `#todo`
 * (a child's own kind tag wins over the heading's).
 */
export function makeTaskFromIdea(line: string, ctx: LineContext = {}): WriteResult {
  if (hasAnyTag(line, IDEA_TAGS)) return { ok: true, line: renameTags(line, TASK_FORM_OF_IDEA) };
  if (ctx.headingKind === "idea" && !ownKind(line) && !hasAnyTag(line, DONE_TAGS)) {
    return { ok: true, line: appendTag(line, "#todo") };
  }
  return { ok: false, reason: "It isn't an idea." };
}

/**
 * Convert a line to a task: `- [ ] text #todo`; under a tagged task
 * heading, plain `- [ ] text` (the heading carries the tag). A bullet
 * gains a box; a plain line gains `- [ ] ` at its indent.
 */
export function convertLineToTask(line: string, ctx: LineContext = {}): WriteResult {
  if (headingLevel(line)) return { ok: false, reason: "That's a heading." };
  if (line.trim() === "") return { ok: false, reason: "That line is empty." };
  if (hasAnyTag(line, KIND_TAGS)) return { ok: false, reason: "That line is already an item." };

  const underTaskHeading = ctx.headingKind === "task";
  if (underTaskHeading && boxState(line) !== null) return { ok: false, reason: "That line is already a task." };

  let out: string;
  if (boxState(line) !== null) out = line;
  else if (BULLET.test(line)) out = line.replace(BULLET, "$1[ ] ");
  else out = line.replace(/^(\s*)/, "$1- [ ] ");
  return { ok: true, line: underTaskHeading ? out : appendTag(out, "#todo") };
}

// MARK: - Tidy

const TAG_TOKEN = /^#[\p{L}\p{N}_/-]+$/u;
const HANDLE_TOKEN = /^@\p{L}(?:[\p{L}\p{N}_.-]*[\p{L}\p{N}_])?$/u;
const DATE_WORDS = new Set(["@today", "@tomorrow", "@yesterday"]);

/** Tidy order: kind, priority, focus/snooze, project tags, handles. */
function tidyGroup(token: string): number {
  if (token.startsWith("@")) return 4;
  switch (tagRole(token)) {
    case "todo": case "todone": case "idea": case "principle": case "triage": return 0;
    case "priority": return 1;
    case "focus": return 2;
    case "snooze": return 2;
    default: return 3;
  }
}

/**
 * Tidy tags: reorders the line's trailing run of tags and `@handle`s into
 * kind, priority, focus/snooze, project tags, handles (stable within each
 * group), and drops repeats (case-insensitive, first spelling kept). Tags
 * inside the sentence or in code spans stay put, and nothing is renamed:
 * `#todo` and `#todos` are different tags.
 */
export function tidyTags(line: string): WriteResult {
  const start = line.match(CONTENT_START)![0].length;
  const trailing = line.slice(line.trimEnd().length);
  const tokens = line.slice(start, line.length - trailing.length).split(/(\s+)/);
  // tokens alternates word, space, word, ...; walk words from the right.
  let first = tokens.length;
  for (let i = tokens.length - 1; i >= 0; i -= 2) {
    const word = tokens[i];
    const isTag = TAG_TOKEN.test(word) && !/^#\d+$/.test(word);
    const isHandle = HANDLE_TOKEN.test(word) && !DATE_WORDS.has(word.toLowerCase());
    if (!isTag && !isHandle) break;
    first = i;
  }
  const run = tokens.slice(first).filter((_, i) => i % 2 === 0);
  if (run.length === 0) return { ok: false, reason: "No tags at the end of the line." };

  const seen = new Set<string>();
  const unique = run.filter((word) => {
    const key = word.toLowerCase();
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
  const ordered = unique
    .map((word, index) => ({ word, index, group: tidyGroup(word) }))
    .sort((a, b) => a.group - b.group || a.index - b.index)
    .map((t) => t.word);

  const head = line.slice(0, start) + tokens.slice(0, first).join("");
  const out = head + ordered.join(" ") + trailing;
  return out !== line ? { ok: true, line: out } : { ok: false, reason: "Tags are already tidy." };
}

// MARK: - Reading

/**
 * Kind tag to append to a child line leaving its tagged heading (moved to
 * another file), so it stays an item there. Null when the line already
 * carries a kind tag or the heading has none.
 */
export function kindTagForDetachedChild(line: string, heading: string): string | null {
  return kindTagForDetached(line, taggedHeadingKind(heading));
}

/** Kind tag a line taking `kind` from above needs to stay an item elsewhere; null when it has its own. */
export function kindTagForDetached(line: string, kind: ItemKind | null): string | null {
  if (hasAnyTag(line, KIND_TAGS)) return null;
  switch (kind) {
    case "task": return boxState(line) === true ? "#todone" : "#todo";
    case "idea": return "#idea";
    case "principle": return "#principle";
    case "triage": return "#triage";
    default: return null;
  }
}

/** Read-as-done: a struck line, a checked box, or a done tag. */
export function readsAsDone(line: string): boolean {
  return isStruck(line) || boxState(line) === true || hasAnyTag(line, DONE_TAGS);
}

/**
 * Sort rank for a task line by priority: `#focus` first, then `#p0`–`#p4`,
 * then unprioritized, then snoozed (a spent dated snooze sorts as awake).
 * Lower sorts first.
 */
export function priorityRank(line: string, now: Date = new Date()): number {
  return tagsRank(lineTags(line), now);
}

/** priorityRank over a list of lower-cased tags: a line's own plus what it inherits (levels.ts). */
export function tagsRank(tags: readonly string[], now: Date = new Date()): number {
  if (tags.includes(FOCUS_TAG)) return 0;
  for (let p = 0; p < PRIORITY_TAGS.length; p++) if (tags.includes(PRIORITY_TAGS[p])) return 1 + p;
  if (snoozedByTags(tags, now)) return 7;
  return 6;
}

// MARK: - Anchor text

/**
 * The line's content after its list marker and box, or heading marker
 * (MarkdownLine.content). Any one-character box state counts, as in
 * Space Command (`[/]`, `[-]`), when whitespace or the line's end follows.
 */
export function lineContent(line: string): string {
  const heading = line.match(/^ {0,3}(#{1,6})(?:[ \t]+(.*))?$/);
  if (heading) {
    let body = (heading[2] ?? "").trim();
    // An optional closing run of #s (`## Title ##`).
    const closing = body.match(/^(.*?)(?:^|[ \t]+)#+$/);
    if (closing) body = closing[1].trim();
    return body;
  }
  const item = line.match(/^[ \t]*(?:[-*+]|\d{1,9}[.)])(?:[ \t]+|$)/);
  if (!item) return line.trim();
  let rest = line.slice(item[0].length);
  const box = rest.match(/^\[.\](?:[ \t]+|$)/u);
  if (box) rest = rest.slice(box[0].length);
  return rest;
}

/**
 * A line marked TODO: its content starts with `TODO` in capitals, then a
 * colon, a space or nothing ("TODO: call the bank", "- TODO fix the
 * link"), struck through or not; not "todo", and not TODO later in the
 * line (TodoMarker.isMarked, question 111).
 */
export function isTodoMarked(line: string): boolean {
  if (headingLevel(line)) return false;
  let content = lineContent(line).replace(/^[ \t]+/, "");
  if (content.startsWith("~~")) content = content.slice(2);
  return /^TODO(?:$|[: \t])/.test(content);
}

function removingTags(text: string): string {
  const tags = findTags(text);
  for (const tag of tags.reverse()) text = splice(text, tag.from, tag.to, "");
  return text;
}

const collapse = (text: string) => text.split(/\s+/).filter(Boolean).join(" ");

/**
 * Space Command's anchor text (ItemText.normalized): the line's content
 * with its tags, `@YYYY-MM-DD` stamps, a trailing block ID (`^id`) and
 * `~~` taken out, whitespace collapsed. Changing an item's state never
 * changes it, so it finds a line again after it moved.
 */
export function normalizedText(line: string): string {
  let text = removingTags(lineContent(line));
  text = text.replace(/@\d{4}-\d{2}-\d{2}/g, "");
  text = text.replace(/\^[A-Za-z0-9-]+\s*$/, "");
  text = text.split("~~").join("");
  return collapse(text);
}

/**
 * A heading or bold sub-heading as a section label (ItemText.label):
 * tags, `@mentions` and bold markers removed.
 */
export function sectionLabel(text: string): string {
  let label = removingTags(text);
  label = label.replace(/@\w[\w.-]*/g, "");
  label = label.split("**").join("").split("__").join("");
  return collapse(label);
}

/** A line that is only bold text, maybe with trailing tags or mentions (`**Tuesday** #weekly`). */
export function isBoldSubheading(line: string): boolean {
  return /^(\*\*|__)[^*_]+?\1(\s+[#@][\w./-]+)*$/.test(line.trim());
}
