// sc-snapshot: reads a folder with SpaceCommandCore's parsers and prints
// what they found as JSON, in the scan snapshot shape (schema 1) first
// taken from warped-command, now deprecated. A developer tool for checking
// the parsers on real folders. See docs/design/warped-command-snapshot.md.
//
//   swift run sc-snapshot ~/writing/me > /tmp/sc.json
//   swift run sc-snapshot ~/writing/me --projects ~/projects > /tmp/sc.json
//
// With --projects, that folder is scanned by SpaceCommandIndex as a root, and
// its git repos fill `projects`, `taskFiles` and the "projects" item rows.

import Foundation
import SpaceCommandCore
import SpaceCommandIndex

func expand(_ path: String) -> URL {
    URL(filePath: (path as NSString).expandingTildeInPath).standardizedFileURL
}

var arguments = Array(CommandLine.arguments.dropFirst())
var projectsRoot: URL?
if let flag = arguments.firstIndex(of: "--projects"), flag + 1 < arguments.count {
    projectsRoot = expand(arguments[flag + 1])
    arguments.removeSubrange(flag...(flag + 1))
}
guard let rootArgument = arguments.first else {
    FileHandle.standardError.write(Data("usage: sc-snapshot <vault> [--projects <folder>]\n".utf8))
    exit(2)
}
let root = expand(rootArgument)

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

func row(_ item: Item, root: String, file: String) -> [String: Any] {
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
    return [
        "root": root,
        "file": file,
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
    ]
}

func planRow(_ plan: Plan, project: String) -> [String: Any] {
    [
        "project": project,
        "done": plan.done,
        "total": plan.total,
        "phases": plan.phases.map { ["name": $0.name, "done": $0.done, "total": $0.total] },
    ]
}

var rows: [[String: Any]] = []
var plans: [[String: Any]] = []
var vaultItems: [Item] = []
for path in markdownFiles(under: root) {
    guard let text = try? String(contentsOf: root.appending(path: path), encoding: .utf8) else { continue }
    let parsed = DocumentParser.parse(text, path: path)
    for item in parsed.items {
        rows.append(row(item, root: "vault", file: path))
        vaultItems.append(item)
    }
    if let plan = parsed.plan, plan.total > 0 {
        plans.append(planRow(plan, project: (path as NSString).deletingLastPathComponent))
    }
}

// The projects root, read by the index. warped-command's Projects scan sees
// git repos only, and only the task files at each repo's top level, so the
// rows here keep to that scope to stay comparable.
var structured: [[String: Any]] = []
var projectRows: [[String: Any]] = []
if let projectsRoot {
    let index = IndexService(store: try Store(), watching: false)
    try await index.addRoot(projectsRoot)
    let snapshot = try await index.snapshot()
    let repos = snapshot.projects.filter { $0.project.signals.contains(.git) && !$0.ref.path.isEmpty }
    let slugs = Dictionary(grouping: repos, by: \.project.tagSlug)
    let hugo = snapshot.projects.count { $0.project.isHugoSite }
    let nested = snapshot.suggestions.count { $0.reasons.contains { if case .nested = $0 { true } else { false } } }
    FileHandle.standardError.write(Data(("\(snapshot.projects.count) projects (\(repos.count) repos, \(hugo) Hugo sites), "
        + "\(snapshot.suggestions.count) suggestions (\(nested) nested)\n").utf8))

    for repo in repos.sorted(by: { $0.ref.path < $1.ref.path }) {
        let name = repo.project.name
        let topLevel = snapshot.items.filter { indexed in
            indexed.root == repo.ref.root && (indexed.item.path as NSString).deletingLastPathComponent == repo.ref.path
        }
        for (file, items) in Dictionary(grouping: topLevel, by: \.item.path).sorted(by: { $0.key < $1.key }) {
            guard case .taskFile(let shape)? = items.first?.item.source, shape == .checkboxList || shape == .headerReport else { continue }
            structured.append([
                "project": name,
                "file": file,
                "shape": shape == .headerReport ? "headerReport" : "flatList",
                "itemCount": items.count,
            ])
            rows += items.map { row($0.item, root: "projects", file: file) }
        }
        if let plan = snapshot.plans[RootPath(root: repo.ref.root, path: repo.ref.path + "/PLAN.md")], plan.total > 0 {
            plans.append(planRow(plan, project: name))
        }

        // A vault item links when its tag's slug names exactly one repo.
        let linked = vaultItems.filter { item in
            item.categoryTags.contains { tag in
                Project.slug(tag) == repo.project.tagSlug && slugs[repo.project.tagSlug]?.count == 1
            }
        }.map { ["file": $0.path, "line": $0.lineNumber] as [String: Any] }
        let readme = (try? FileManager.default.contentsOfDirectory(atPath: projectsRoot.appending(path: repo.ref.path).path))?
            .first { $0.lowercased().hasPrefix("readme") }
        let title = readme.flatMap { try? String(contentsOf: projectsRoot.appending(path: repo.ref.path + "/" + $0), encoding: .utf8) }
            .flatMap { $0.firstMatch(of: /(?m)^#\s+(.+)$/).map { String($0.1) } }
            .map { $0.unicodeScalars.filter { (0x20...0x7E).contains($0.value) }.map(String.init).joined() }
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        projectRows.append([
            "name": name,
            "path": repo.ref.path,
            "title": (title?.isEmpty == false ? title : nil) ?? name,
            "stack": [] as [Any],
            "branch": repo.branch ?? NSNull(),
            "remote": repo.remote ?? NSNull(),
            "tag": "#" + name,
            "noteFile": NSNull(),
            "linkedItems": linked,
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
    "taskFiles": ["plans": plans, "structured": structured],
    "projects": projectRows,
    "hugo": ["contentDir": NSNull(), "posts": [] as [Any]],
]
let data = try JSONSerialization.data(withJSONObject: snapshot, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
FileHandle.standardOutput.write(data)
FileHandle.standardOutput.write(Data("\n".utf8))
