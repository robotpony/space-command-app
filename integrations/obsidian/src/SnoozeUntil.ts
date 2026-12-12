import { App, Editor, MarkdownFileInfo, Modal, Setting, SuggestModal } from "obsidian";
import { applyOp } from "../../shared/src/lineOps";
import {
  addDays,
  CalendarDay,
  dayOf,
  dayStart,
  formatDay,
  pickedDay,
  SNOOZE_LENGTHS,
  snoozeLengthDay,
  snoozeUntil,
} from "../../shared/src/tags";
import { runAction, TagAction } from "./TagCommands";

/**
 * Snooze until…: Tomorrow, In a Week, In a Month, Pick a Date… and No
 * Date, as Space Command's Snooze menus list them. Writes
 * `#snooze/<day>` (or a bare `#snooze`) on the cursor's line, a
 * selection's items, or a tagged heading's items, as one transaction.
 */

type Choice = { title: string; detail: string; day: CalendarDay | null } | { title: string; detail: string; pick: true };

/** "Sat, Dec 13", as the app's menus show a day. */
function dayText(day: CalendarDay): string {
  return dayStart(day).toLocaleDateString(undefined, { weekday: "short", month: "short", day: "numeric" });
}

function snoozeAction(day: CalendarDay | null): TagAction {
  return {
    id: "snooze-until",
    name: "Snooze until…",
    icon: "alarm-clock",
    run: (lines, targets, path) => applyOp(lines, targets, (line, ctx) => snoozeUntil(line, day, ctx), path),
  };
}

export class SnoozeUntilModal extends SuggestModal<Choice> {
  constructor(app: App, private editor: Editor, private info: MarkdownFileInfo) {
    super(app);
    this.setPlaceholder("Snooze until…");
  }

  getSuggestions(query: string): Choice[] {
    const now = new Date();
    const choices: Choice[] = [];
    for (const { length, title } of SNOOZE_LENGTHS) {
      const day = snoozeLengthDay(length, now);
      if (length === "none") choices.push({ title: "Pick a Date…", detail: "A day from tomorrow on", pick: true });
      choices.push({ title, detail: day ? dayText(day) : "Until you unsnooze it", day });
    }
    const q = query.trim().toLowerCase();
    return q ? choices.filter((c) => c.title.toLowerCase().includes(q)) : choices;
  }

  renderSuggestion(choice: Choice, el: HTMLElement): void {
    el.createDiv({ text: choice.title });
    el.createEl("small", { text: choice.detail, cls: "space-command-snooze-detail" });
  }

  onChooseSuggestion(choice: Choice): void {
    if ("pick" in choice) {
      new SnoozeDateModal(this.app, (day) => runAction(this.editor, snoozeAction(day), this.info)).open();
      return;
    }
    runAction(this.editor, snoozeAction(choice.day), this.info);
  }
}

/** Pick a Date…: a day typed as 2026-12-20, from tomorrow on, a week out to start. */
class SnoozeDateModal extends Modal {
  constructor(app: App, private done: (day: CalendarDay) => void) {
    super(app);
  }

  onOpen(): void {
    this.titleEl.setText("Snooze until");
    let text = formatDay(addDays(dayOf(new Date()), 7));
    const hint = this.contentEl.createDiv({ cls: "setting-item-description" });
    const describe = () => {
      const picked = pickedDay(text);
      hint.setText("reason" in picked ? picked.reason : `Writes #snooze/${formatDay(picked.day)}, ${dayText(picked.day)}`);
      return picked;
    };
    const submit = () => {
      const picked = describe();
      if ("reason" in picked) return;
      this.close();
      this.done(picked.day);
    };
    new Setting(this.contentEl).setName("Day").addText((input) => {
      input.setPlaceholder("2026-12-20").setValue(text).onChange((value) => {
        text = value;
        describe();
      });
      input.inputEl.addEventListener("keydown", (e) => {
        if (e.key === "Enter") {
          e.preventDefault();
          submit();
        }
      });
      window.setTimeout(() => input.inputEl.select(), 0);
    });
    this.contentEl.appendChild(hint);
    describe();
    new Setting(this.contentEl)
      .addButton((b) => b.setButtonText("Cancel").onClick(() => this.close()))
      .addButton((b) => b.setButtonText("Snooze").setCta().onClick(submit));
  }

  onClose(): void {
    this.contentEl.empty();
  }
}
