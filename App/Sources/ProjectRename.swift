import AppKit
import SpaceCommandCore
import SpaceCommandIndex

/// Rename…: a project's name of the user's, kept app-side. Its folder and
/// files stay as they are (`docs/design/projects.md`, Rename a project).
@MainActor
enum ProjectRename {
    /// Names the scopes already use, which a project can't take.
    private static var reserved: Set<String> {
        Set((Array(PanelState.alls.keys) + [PanelState.allProjects, "All"]).map { $0.lowercased() })
    }

    static func ask(_ info: ProjectInfo, library: Library) {
        let project = info.project
        let field = NSTextField(string: project.name)
        field.placeholderString = project.folderName
        field.frame = NSRect(x: 0, y: 0, width: 280, height: 24)
        var problem: String?
        while true {
            let alert = NSAlert()
            alert.messageText = "Rename \(project.name)"
            alert.informativeText = problem ?? "The folder stays \(project.folderName), and no file changes. #\(Project.slug(project.folderName)) still links here, as the new name's tag does."
            alert.accessoryView = field
            alert.addButton(withTitle: "Rename")
            alert.addButton(withTitle: "Cancel")
            if project.isRenamed { alert.addButton(withTitle: "Use Folder Name") }
            alert.window.initialFirstResponder = field
            NSApp.activate()
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                if reserved.contains(name.lowercased()) {
                    problem = "\(name) is a name the panel already uses. Choose another."
                    continue
                }
                if name != project.name { library.renameProject(info.ref, to: name) }
            case .alertThirdButtonReturn:
                library.renameProject(info.ref, to: nil)
            default:
                break
            }
            return
        }
    }
}
