import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// A focus card's right-click menu, the same on Today's card, a scope's
/// and the focus's detail, wherever on the card it's clicked: a project's
/// Go to Project, then Copy (its title, then its open items), then Remove
/// Focus; a section's, file's, phase's or post's Open first; a task's, its
/// own row menu (T205).
struct FocusMenu: View {
    let item: IndexedItem
    let tasks: TasksController
    let remove: () -> Void
    let finish: () -> Void

    var body: some View {
        if item.fileFocus?.p0s == true {
            Button("Copy") { tasks.copyP0s() }
            Divider()
            Button("Remove Focus", action: remove)
        } else if let file = item.fileFocus, file.isProject {
            if let project = item.project {
                Button("Go to Project") { tasks.showPage(project) }
                Divider()
            }
            Button("Copy") { tasks.copy(item) }
            Divider()
            Button("Remove Focus", action: remove)
        } else if let file = item.fileFocus {
            // A section's opens at its heading; failed tests', at the first.
            Button("Open") { tasks.open(item.file, line: file.heading != nil || file.tests != nil ? item.item.lineNumber : nil) }
            Divider()
            Button("Copy") { tasks.copy(item) }
            Divider()
            Button("Remove Focus", action: remove)
        } else {
            ItemMenu(item: item, tasks: tasks, focus: item, toggle: finish)
        }
    }
}

/// The Snooze menus' items (docs/design/tasks.md, Snooze dates, round 2):
/// Tomorrow, In a Week, In a Month, each with its day, then Pick a Date…
/// and No Date, the default marked S, and at the foot what S writes.
struct SnoozeMenuItems: View {
    let snooze: (SnoozeDay?) -> Void
    /// Pick a Date…'s calendar; nil leaves it out.
    var pickDate: (() -> Void)?
    /// In a right-click menu, S shows as the default's key; in a pop-up
    /// menu, where a key would act while it's closed, it's in the words.
    var keys = false

    var body: some View {
        let chosen = Preferences.shared.snoozeFor
        ForEach(TasksController.snoozeLengths, id: \.self) { length in
            if let day = length.day() {
                item(length.menuTitle, TasksController.snoozeDayText(day), isDefault: length == chosen) { snooze(day) }
            }
        }
        if let pickDate { Button("Pick a Date…", action: pickDate) }
        item("No Date", "Until you unsnooze it", isDefault: chosen == .noDate) { snooze(nil) }
        Divider()
        Text("S writes #\(chosen.day()?.tag ?? "snooze")")
    }

    @ViewBuilder private func item(_ title: String, _ detail: String, isDefault: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
            Text(isDefault && !keys ? "\(detail) · S" : detail)
        }
        .keyboardShortcut(isDefault && keys ? KeyboardShortcut("s", modifiers: []) : nil)
    }
}

/// Pick a Date…: a calendar from tomorrow on, then Snooze or Cancel.
struct SnoozeDatePicker: View {
    /// The day picked, or nil for Cancel.
    let done: (SnoozeDay?) -> Void
    @State private var date = Calendar.current.date(byAdding: .day, value: 7, to: Calendar.current.startOfDay(for: .now)) ?? .now

    var body: some View {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? .now
        VStack(alignment: .leading, spacing: 8) {
            DatePicker("Snooze until", selection: $date, in: tomorrow..., displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
            Text("Writes #\(SnoozeDay(date).tag)")
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
            ChoiceRow(choices: [Choice(title: "Cancel") { done(nil) },
                                Choice(title: "Snooze") { done(SnoozeDay(date)) }])
        }
        .padding(12)
        .frame(width: 240)
    }
}

/// The line an Unsnooze leaves in the Snoozed list, with Undo, until the
/// next write (docs/design/mocks/snooze-dates.html).
struct UnsnoozedLine: View {
    let text: String
    let tasks: TasksController

    var body: some View {
        HStack(spacing: 8) {
            Text("Unsnoozed")
                .foregroundStyle(Palette.dim)
            Text(text)
                .foregroundStyle(Palette.faint)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            Button("Undo") { tasks.undoUnsnooze() }
                .buttonStyle(.plain)
                .font(Typeface.control())
                .foregroundStyle(Palette.sage)
                .help("Snooze it again (⌘Z)")
        }
        .font(Typeface.meta())
        .padding(.horizontal, 12)
        .transition(Motion.reveal)
    }
}
