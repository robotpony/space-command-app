import AppKit
import ImageIO
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI
import UniformTypeIdentifiers

/// The Clipboard tab: the focus card (the project's, in a project scope),
/// the access card once when macOS asks before reads, then the scope's
/// copies, newest first.
struct ClipboardView: View {
    let state: PanelState
    let clipboard: ClipboardController
    let tasks: TasksController

    /// The project or site the tab is scoped to; nil for All copies.
    private var project: RootPath? {
        clipboard.place(named: state.scope(of: .clipboard))
    }

    var body: some View {
        let show = state.clipShow
        let entries = clipboard.entries(in: project, showing: show, matching: state.query)
        let filtered = show != .all || !state.query.isEmpty
        let place = project.map { clipboard.isSite($0) ? "site" : "project" } ?? ""
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Only once macOS has asked: before that, the app isn't in
                // Paste from Other Apps to change.
                if clipboard.access == .alwaysDeny {
                    AccessCard(clipboard: clipboard, denied: true)
                } else if clipboard.access == .ask, !clipboard.accessCardSeen {
                    AccessCard(clipboard: clipboard)
                }
                if show == .saved {
                    // A project's saved references, or in All copies the granted folder's.
                    let saved = (project ?? clipboard.allCopiesPlace).map { place in
                        (place, clipboard.saved(in: place).filter { SavedCard.matches($0, state.query) })
                    }
                    if let (place, items) = saved, !items.isEmpty {
                        SavedCard(project: place, items: items, allCopies: project == nil, clipboard: clipboard, tasks: tasks)
                    } else {
                        EmptyNote(text: !state.query.isEmpty ? "No saved items match."
                                  : "Nothing saved here yet. Save as Reference on a copy keeps it in REFERENCE.md.")
                    }
                } else if entries.isEmpty, filtered {
                    EmptyNote(text: !state.query.isEmpty ? "No copies match."
                              : show == .qa ? "No copies with questions." : "No copies with links or file paths.")
                } else if entries.isEmpty, clipboard.waiting == nil {
                    // Said plainly: what the tab watches, and when.
                    EmptyNote(text: clipboard.keepsWatching
                        ? (project == nil ? "Text copied to the clipboard shows here, with the panel open or closed."
                                          : "Text copied to the clipboard while this \(place) is in view shows here.")
                        : project == nil
                        ? "Text copied to the clipboard shows here, on any tab, while the panel is open."
                        : "Text copied to the clipboard while this \(place) is in view shows here. Copies made while the panel is closed aren't kept.")
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        if let waiting = clipboard.waiting, !filtered {
                            WaitingRow(waiting: waiting) { clipboard.readWaiting() }
                        }
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            if index > 0 || (clipboard.waiting != nil && !filtered) {
                                Rectangle().fill(Palette.edge).frame(height: 1).padding(.horizontal, 8)
                            }
                            ClipRow(entry: entry, clipboard: clipboard, tasks: tasks, scope: project)
                        }
                    }
                    .padding(4)
                    .background(Palette.surface, in: .rect(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.edge))
                    // With Allow set, the line points to the switch that keeps copies with the panel closed.
                    Text(clipboard.keepsWatching ? "Text copied to the clipboard shows here, with the panel open or closed."
                         : clipboard.canRead ? "Text copied to the clipboard shows here while the panel is open. Turn on Keep copies while the panel is closed in Settings › Clipboard."
                         : "Text copied to the clipboard shows here while the panel is open.")
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.faint)
                        .padding(.horizontal, 12)
                }
            }
            .padding(.vertical, 8)
            .dragsPanelBehind()
        }
        .scrollIndicators(.never)
        .fadesWhereCutOff()
        .padding(.top, -8)
        // A project scope leads with the project's focus, as in Posts.
        .pinned {
            TodaysFocus(state: state, tasks: tasks)
            if let picked = state.cardProject {
                ProjectCard(project: picked, state: state, tasks: tasks)
                    .id(picked)
            }
            // What a squash took, above the copies (question 71).
            if let notices = clipboard.notices {
                SquashNoticeLine(kind: .copies, notices: notices)
            }
        }
    }
}

/// Said once, plainly, after macOS has asked: it asks before every read,
/// and Allow, in Paste from Other Apps, stops it. Set to Deny, the tab can't
/// list anything, so that card stays until it's changed.
struct AccessCard: View {
    let clipboard: ClipboardController
    var denied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(AttributedString.suggestion(denied
                ? "**Space Command is set to Deny in Paste from Other Apps,** so it can't list what you copy."
                : "**macOS asks every time an app reads what you copy.** Allow, in Paste from Other Apps, stops that for Space Command."))
                .font(Typeface.prose())
                .foregroundStyle(Palette.dim)
                .fixedSize(horizontal: false, vertical: true)
            ChoiceRow(choices: denied
                ? [Choice(title: "Open System Settings", help: "Open Paste from Other Apps in System Settings") { clipboard.openPasteSettings() }]
                : [Choice(title: "Not Now") { clipboard.dismissAccessCard(openSettings: false) },
                   Choice(title: "Open System Settings", help: "Open Paste from Other Apps in System Settings") { clipboard.dismissAccessCard(openSettings: true) }])
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            DashedCard(radius: 12)
                .stroke(Palette.sage.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }
}

/// A copy noticed but not read: a click reads it, and macOS asks first.
struct WaitingRow: View {
    let waiting: ClipboardController.Waiting
    let read: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("New copy, \(waiting.kind)")
                .font(Typeface.body())
                .foregroundStyle(Palette.sage)
            Text("Click to read it. macOS asks first.")
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .contentShape(.rect)
        .onTapGesture(perform: read)
        .accessibilityAddTraits(.isButton)
    }
}
