import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// Rename…: a project's name of the user's, kept app-side. Its folder and
/// files stay as they are (`docs/design/projects.md`, Rename a project).
@MainActor
enum ProjectRename {
    /// Names the scopes already use, which a project can't take.
    static let reserved = Set((Array(PanelState.alls.keys) + [PanelState.allProjects, "All"]).map { $0.lowercased() })

    static func check(_ typed: String, for info: ProjectInfo, in snapshot: IndexSnapshot?) -> ProjectNameCheck {
        ProjectNameCheck(typed, for: info.project, others: (snapshot?.projects ?? []).filter { $0.ref != info.ref }.map(\.project), reserved: reserved)
    }

    #if DEBUG
    /// `--rename-project <name>`: that project's rename starts open, for `--snapshot`.
    static func startsOpen(_ project: Project) -> Bool {
        let arguments = CommandLine.arguments
        guard let at = arguments.firstIndex(of: "--rename-project"), at + 1 < arguments.count else { return false }
        return project.allNames.contains(arguments[at + 1])
    }

    /// `--rename-text <text>`: typed in it.
    static var fixture: String? {
        let arguments = CommandLine.arguments
        return arguments.firstIndex(of: "--rename-text").flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
    }
    #endif
}

/// Where a rename's card is open: at the top of the list under the project's
/// card, or inside its group, where + opens its new-task card.
struct RenameTarget: Equatable {
    var project: RootPath
    var inGroup: Bool
}

/// The panel's rename, on the one card for writing in place.
struct RenameCard: View {
    let project: RootPath
    let tasks: TasksController
    @State private var text = ""
    @State private var seeded = false

    var body: some View {
        if let info = tasks.library.snapshot?.project(project) {
            let check = ProjectRename.check(text, for: info, in: tasks.library.snapshot)
            let cancel = { tasks.renaming = nil }
            let rename = {
                guard check.canRename else { return }
                tasks.library.renameProject(project, to: text)
                tasks.renaming = nil
            }
            EditCard(action: "Rename", destination: Text(info.project.name),
                     note: check.note.isEmpty ? nil : Text(check.note), warns: check.warns,
                     verb: "Rename", verbHelp: "Rename (Return)", canSubmit: check.canRename,
                     cancel: cancel, submit: rename,
                     field: AnyView(CardField(text: $text, placeholder: info.project.folderName, label: "New name for \(info.project.name)",
                                              warns: check.warns, selectsAll: true,
                                              onSubmit: { _ in rename() }, onCancel: cancel)),
                     choice: info.project.isRenamed ? AnyView(Button("Use Folder Name") {
                         tasks.library.renameProject(project, to: nil)
                         tasks.renaming = nil
                     }
                     .buttonStyle(.plain)
                     .font(Typeface.control())
                     .foregroundStyle(Palette.dim)
                     .help("Show it under \(info.project.folderName) again; its earlier names still find it")) : nil)
                .background(ScrollsIntoView())
                .onAppear {
                    guard !seeded else { return }
                    seeded = true
                    text = info.project.name
                    #if DEBUG
                    if let fixture = ProjectRename.fixture { text = fixture }
                    #endif
                }
        }
    }
}

/// Brings its view into the list's view when it appears: the title's menu can
/// open a rename while its card is scrolled away.
private struct ScrollsIntoView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { view.scrollToVisible(view.bounds) }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
