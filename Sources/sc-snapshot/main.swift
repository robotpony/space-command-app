// sc-snapshot: reads a folder with SpaceCommandCore's parsers and prints
// the warped-command scan snapshot shape (schema 1), so the two can be
// diffed with tools/snapshot-diff.py. See design/warped-command-snapshot.md.
//
//   swift run sc-snapshot ~/writing/me > /tmp/sc.json

import Foundation
import SpaceCommandCore

let arguments = CommandLine.arguments.dropFirst()
guard let rootArgument = arguments.first else {
    FileHandle.standardError.write(Data("usage: sc-snapshot <folder>\n".utf8))
    exit(2)
}
let root = URL(filePath: (rootArgument as NSString).expandingTildeInPath).standardizedFileURL

/// Markdown files under `root`, skipping dot folders and the usual build output.
func markdownFiles(under root: URL) -> [String] {
    let skipped: Set<String> = ["node_modules", ".build", "DerivedData"]
    guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey],
                                                       options: [.skipsHiddenFiles]) else { return [] }
    var paths: [String] = []
    for case let url as URL in walker {
        if skipped.contains(url.lastPathComponent) {
            walker.skipDescendants()
            continue
        }
        guard url.pathExtension.lowercased() == "md" else { continue }
        let relative = String(url.standardizedFileURL.path.dropFirst(root.path.count + 1))
        if relative == "warped-command-snapshot.json" { continue }
        paths.append(relative)
    }
    return paths.sorted()
}

func source(_ item: Item) -> String {
    switch item.source {
    case .taggedHeading: "taggedHeading"
    case .sectionChild: "headerChild"
    case .taggedLine: "taggedLine"
    case .taskFile: "structuredFile"
    }
}

func shape(_ item: Item) -> Any {
    guard case .taskFile = item.source else { return NSNull() }
    return item.form.rawValue
}

var rows: [[String: Any]] = []
var plans: [[String: Any]] = []
for path in markdownFiles(under: root) {
    guard let text = try? String(contentsOf: root.appending(path: path), encoding: .utf8) else { continue }
    let parsed = DocumentParser.parse(text, path: path)
    for item in parsed.items {
        let tagNames = item.tags.map(\.description).sorted()
        let roles = item.tags.map(\.role)
        let structured: Bool = if case .taskFile = item.source { true } else { false }
        let priorities: [Priority] = item.tags.compactMap { tag in
            if case .priority(let priority) = tag.role { return priority }
            return nil
        }
        let priority: Any = priorities.min()?.tag ?? NSNull()
        let section: Any = structured ? NSNull() : (item.section ?? NSNull()) as Any
        let text: String = structured ? item.displayText : item.text.trimmingCharacters(in: .whitespaces)
        rows.append([
            "root": "vault",
            "file": path,
            "line": item.lineNumber,
            "text": text,
            "kind": item.kind.rawValue,
            "status": item.status.rawValue,
            "tags": tagNames,
            "priority": priority,
            "today": item.tags.contains { $0.name == "today" },
            "focus": roles.contains(.focus),
            "snoozed": roles.contains(.snooze),
            "section": section,
            "source": source(item),
            "shape": shape(item),
        ])
    }
    if let plan = parsed.plan, plan.total > 0 {
        plans.append([
            "project": (path as NSString).deletingLastPathComponent,
            "done": plan.done,
            "total": plan.total,
            "phases": plan.phases.map { ["name": $0.name, "done": $0.done, "total": $0.total] },
        ])
    }
}

func codePointLess(_ a: String, _ b: String) -> Bool {
    a.unicodeScalars.lexicographicallyPrecedes(b.unicodeScalars)
}
rows.sort { a, b in
    for key in ["root", "file"] {
        let (x, y) = (a[key] as! String, b[key] as! String)
        if x != y { return codePointLess(x, y) }
    }
    let (la, lb) = (a["line"] as! Int, b["line"] as! Int)
    if la != lb { return la < lb }
    for key in ["kind", "text"] {
        let (x, y) = (a[key] as! String, b[key] as! String)
        if x != y { return codePointLess(x, y) }
    }
    return false
}

let snapshot: [String: Any] = [
    "schema": 1,
    "version": "space-command " + SpaceCommandCore.version,
    "generatedAt": ISO8601DateFormatter().string(from: Date()),
    "items": rows,
    "taskFiles": ["plans": plans, "structured": [] as [Any]],
    "projects": [] as [Any],
    "hugo": ["contentDir": NSNull(), "posts": [] as [Any]],
]
let data = try JSONSerialization.data(withJSONObject: snapshot, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
FileHandle.standardOutput.write(data)
FileHandle.standardOutput.write(Data("\n".utf8))
