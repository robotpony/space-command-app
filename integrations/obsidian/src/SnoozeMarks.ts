import { MarkdownPostProcessor } from "obsidian";
import { Prec, RangeSetBuilder, StateEffect } from "@codemirror/state";
import { Decoration, DecorationSet, EditorView, ViewPlugin, ViewUpdate } from "@codemirror/view";
import { findTags, msUntilNextDay, snoozeTagHolds } from "../../shared/src/tags";

/**
 * Dated snoozes, drawn by the day: a `#snooze/2026-12-20` whose day hasn't
 * come gets the snooze chip (styles.css, `.sc-snooze-holds`); once it has,
 * the tag is a record and draws as any other tag. Bare `#snooze`,
 * `#snoozed` and `#future` are styled by class alone. Reading only.
 *
 * Also the day turn: at the start of each local day every editor gets
 * `dayTurned`, so the header progress and these marks are drawn again.
 */

/** Sent to each editor at the start of a local day. */
export const dayTurned = StateEffect.define<null>();

/** True when `update` carries the day turn. */
export function isDayTurn(update: ViewUpdate): boolean {
  return update.transactions.some((tr) => tr.effects.some((e) => e.is(dayTurned)));
}

/** A timer per editor, sending `dayTurned` at each local midnight. */
const dayTurnPlugin = ViewPlugin.fromClass(
  class {
    private timer = 0;

    constructor(private view: EditorView) {
      this.schedule();
    }

    private schedule(): void {
      // A second past midnight, so the new day has surely begun.
      this.timer = window.setTimeout(() => {
        this.view.dispatch({ effects: dayTurned.of(null) });
        this.schedule();
      }, msUntilNextDay() + 1000);
    }

    destroy(): void {
      window.clearTimeout(this.timer);
    }
  }
);

const holds = Decoration.mark({ class: "sc-snooze-holds" });

/** Dated snooze tags only: bare ones need no mark. */
function isDated(name: string): boolean {
  return name.includes("/");
}

const snoozeMarkPlugin = ViewPlugin.fromClass(
  class {
    decorations: DecorationSet;

    constructor(view: EditorView) {
      this.decorations = this.build(view);
    }

    update(update: ViewUpdate) {
      if (update.docChanged || update.viewportChanged || isDayTurn(update)) this.decorations = this.build(update.view);
    }

    build(view: EditorView): DecorationSet {
      const builder = new RangeSetBuilder<Decoration>();
      const now = new Date();
      for (const { from, to } of view.visibleRanges) {
        let pos = from;
        while (pos <= to) {
          const line = view.state.doc.lineAt(pos);
          if (/#(?:snooze|snoozed|future)\//i.test(line.text)) {
            for (const tag of findTags(line.text)) {
              if (isDated(tag.name) && snoozeTagHolds(tag.name, now)) builder.add(line.from + tag.from, line.from + tag.to, holds);
            }
          }
          pos = line.to + 1;
        }
      }
      return builder.finish();
    }
  },
  { decorations: (v) => v.decorations }
);

/** The editor extensions: the day-turn timer, and the marks, drawn outside Obsidian's tag spans. */
export function createSnoozeExtensions() {
  return [dayTurnPlugin, Prec.highest(snoozeMarkPlugin)];
}

/** Reading view: a dated snooze tag whose day hasn't come gets the snooze chip. */
export const snoozeTagPostProcessor: MarkdownPostProcessor = (el) => {
  const now = new Date();
  el.querySelectorAll<HTMLAnchorElement>("a.tag").forEach((a) => {
    const name = (a.textContent ?? "").toLowerCase();
    if (isDated(name) && snoozeTagHolds(name, now)) a.classList.add("sc-snooze-holds");
  });
};
