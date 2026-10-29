import { nonBodyLines } from "../../shared/src/landing";
import { taskLineHandles, uniqueHandles } from "../../shared/src/mentions";
import { findTags, isVocabularyTag } from "../../shared/src/tags";

/**
 * What `#` and `@` suggest, pure, as in Space Command for Obsidian
 * (TagSuggest.ts, AtSuggest.ts) but from the open file only, since there's
 * no index: `#` gives Space Command's vocabulary with a hint, then the
 * file's other tags by use; `@` gives dates, `@me`, then the handles on
 * the file's task lines. No team note.
 */

export interface Suggestion {
  /** What the list shows, `#` or `@` included. */
  label: string;
  /** What's written in place of what was typed. */
  insert: string;
  hint: string;
}

export interface Trigger {
  /** Column of the `#` or `@`. */
  start: number;
  query: string;
}

/** Space Command's vocabulary, with a one-word hint. Read-only aliases only when typed toward. */
const VOCABULARY: { tag: string; hint: string; alias?: boolean }[] = [
  { tag: "#todo", hint: "task" },
  { tag: "#todone", hint: "done" },
  { tag: "#idea", hint: "idea" },
  { tag: "#principle", hint: "principle" },
  { tag: "#triage", hint: "to sort" },
  { tag: "#focus", hint: "focus" },
  { tag: "#p0", hint: "priority" },
  { tag: "#p1", hint: "priority" },
  { tag: "#p2", hint: "priority" },
  { tag: "#p3", hint: "priority" },
  { tag: "#p4", hint: "priority" },
  { tag: "#snooze", hint: "snooze" },
  { tag: "#todos", hint: "tasks", alias: true },
  { tag: "#todones", hint: "done", alias: true },
  { tag: "#ideas", hint: "ideas", alias: true },
  { tag: "#ideation", hint: "idea", alias: true },
  { tag: "#principles", hint: "principle", alias: true },
];

/**
 * `#` being typed, by Space Command's tag rule: at the line's start, after
 * whitespace, or right after `(` or `[` (not `[[`). A lone `#` at column 0
 * is a heading on its way.
 */
export function tagTrigger(before: string): Trigger | null {
  const match = before.match(/(?:^|\s|\(|(?<!\[)\[)#([\p{L}\p{N}_/-]*)$/u);
  if (!match || before === "#") return null;
  return { start: before.length - match[1].length - 1, query: match[1].toLowerCase() };
}

/** `@` being typed: at the line's start, after whitespace or `(`. */
export function atTrigger(before: string): Trigger | null {
  const match = before.match(/(?:^|[\s(])@([\p{L}\p{N}_.-]*)$/u);
  return match ? { start: before.length - match[1].length - 1, query: match[1].toLowerCase() } : null;
}

export function tagSuggestions(query: string, lines: string[], skipLine?: number): Suggestion[] {
  const matches = (tag: string) => tag.slice(1).toLowerCase().includes(query);
  const vocabulary = VOCABULARY.filter((v) => (v.alias ? query.length > 0 : true) && matches(v.tag)).map((v) => ({
    label: v.tag, insert: `${v.tag} `, hint: v.hint,
  }));

  // The file's other tags, by use; the line being typed on is left out, so a half-typed tag isn't offered.
  const skip = nonBodyLines(lines);
  const counts = new Map<string, { raw: string; count: number }>();
  lines.forEach((line, i) => {
    if (skip[i] || i === skipLine) return;
    for (const { raw, name } of findTags(line)) {
      if (isVocabularyTag(name)) continue;
      const seen = counts.get(name);
      counts.set(name, { raw: seen?.raw ?? raw, count: (seen?.count ?? 0) + 1 });
    }
  });
  const file = [...counts.values()]
    .filter(({ raw }) => matches(raw))
    .sort((a, b) => {
      const prefix = Number(b.raw.slice(1).toLowerCase().startsWith(query)) - Number(a.raw.slice(1).toLowerCase().startsWith(query));
      return prefix || b.count - a.count || a.raw.localeCompare(b.raw);
    })
    .map(({ raw, count }) => ({ label: raw, insert: `${raw} `, hint: count === 1 ? "in this file" : `${count} in this file` }));

  return [...vocabulary, ...file];
}

const DATES: { id: string; offset: number; hint: string }[] = [
  { id: "date", offset: 0, hint: "Today's date" },
  { id: "today", offset: 0, hint: "Today's date" },
  { id: "tomorrow", offset: 1, hint: "Tomorrow's date" },
  { id: "yesterday", offset: -1, hint: "Yesterday's date" },
];

export function atSuggestions(query: string, lines: string[], today: Date, dateFormat: string, skipLine?: number): Suggestion[] {
  const dates = DATES.map(({ id, offset, hint }) => {
    const day = new Date(today);
    day.setDate(day.getDate() + offset);
    const text = formatDate(day, dateFormat);
    return { id, label: `@${id}`, insert: text, hint: `${hint}: ${text}` };
  });
  const text = lines.filter((_, i) => i !== skipLine).join("\n");
  const handles = uniqueHandles(taskLineHandles(text), ["me"]).map((h) => ({
    id: h, label: `@${h}`, insert: `@${h} `, hint: "On a task in this file",
  }));
  const all = [...dates, { id: "me", label: "@me", insert: "@me ", hint: "You" }, ...handles];
  return all.filter((s) => s.id.toLowerCase().includes(query)).map(({ label, insert, hint }) => ({ label, insert, hint }));
}

const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

function ordinal(n: number): string {
  const tens = n % 100;
  if (tens >= 11 && tens <= 13) return `${n}th`;
  return `${n}${["th", "st", "nd", "rd"][n % 10] ?? "th"}`;
}

/** The plugin's date formats (moment.js tokens): YYYY, MMMM, MMM, MM, M, Do, DD, D, dddd, ddd. */
export function formatDate(date: Date, format: string): string {
  const pad = (n: number) => String(n).padStart(2, "0");
  const tokens: Record<string, () => string> = {
    YYYY: () => String(date.getFullYear()),
    MMMM: () => MONTHS[date.getMonth()],
    MMM: () => MONTHS[date.getMonth()].slice(0, 3),
    MM: () => pad(date.getMonth() + 1),
    M: () => String(date.getMonth() + 1),
    Do: () => ordinal(date.getDate()),
    DD: () => pad(date.getDate()),
    D: () => String(date.getDate()),
    dddd: () => DAYS[date.getDay()],
    ddd: () => DAYS[date.getDay()].slice(0, 3),
  };
  return format.replace(/YYYY|MMMM|MMM|MM|M|Do|DD|D|dddd|ddd/g, (t) => tokens[t]());
}

/** The date formats offered in Settings, as the plugin's DATE_FORMAT_PRESETS. */
export const DATE_FORMATS = ["dddd, MMMM Do", "ddd, MMM D", "MMMM D, YYYY", "YYYY-MM-DD", "D/M/YYYY"];
