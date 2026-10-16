import AppKit
import SwiftUI

// Spike: grant a root through the open panel or a drop, persist a security-scoped
// bookmark, and restore it after relaunch. `--selftest` resolves the saved roots,
// probes each one, prints the results and quits.

@main
struct FolderAccessSpikeApp: App {
    init() {
        if CommandLine.arguments.contains("--selftest") {
            let lines = Roots.load().flatMap { Probe.run(on: $0) } + [Probe.outsideGrant()]
            for line in lines { print(line) }
            exit(0)
        }
    }

    var body: some Scene {
        Window("Folder Access Spike", id: "main") {
            RootsView()
        }
        .defaultSize(width: 560, height: 420)
    }
}

// MARK: - Bookmarks

/// One granted root, as a bookmark kept in the container's defaults.
struct Root: Codable, Hashable {
    var path: String
    var bookmark: Data
    var via: String
}

enum Roots {
    private static let key = "roots"

    static func load() -> [Root] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Root].self, from: data)) ?? []
    }

    static func save(_ roots: [Root]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(roots), forKey: key)
    }

    /// Make a bookmark while the grant (from the panel or the drop) is live.
    static func add(_ url: URL, via: String) throws -> [Root] {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
        var roots = load().filter { $0.path != url.path }
        roots.append(Root(path: url.path, bookmark: data, via: via))
        save(roots)
        return roots
    }

    static func remove(_ root: Root) -> [Root] {
        let roots = load().filter { $0 != root }
        save(roots)
        return roots
    }
}

// MARK: - Probe

enum Probe {
    /// Resolve the bookmark, then check reading, a child reached by a fresh path,
    /// a write and delete, and that access ends after stopping.
    static func run(on root: Root) -> [String] {
        var out = ["root \(root.path) (granted via \(root.via))"]
        var stale = false
        let url: URL
        do {
            url = try URL(resolvingBookmarkData: root.bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale)
        } catch {
            return out + ["  resolve: FAILED \(error.localizedDescription)"]
        }
        out.append("  resolve: ok, stale \(stale), path \(url.path == root.path ? "unchanged" : "now \(url.path)")")

        guard url.startAccessingSecurityScopedResource() else {
            return out + ["  start access: FAILED"]
        }
        out.append("  start access: ok")

        let fm = FileManager.default
        let top = (try? fm.contentsOfDirectory(atPath: url.path)) ?? []
        out.append("  list: \(top.count) entries")

        // A descendant reached by a path string, not through the bookmark URL.
        let markdown = firstMarkdown(under: url, limit: 5_000)
        if let file = markdown.first {
            let fresh = URL(filePath: file.path)
            let readable = (try? Data(contentsOf: fresh)) != nil
            out.append("  read descendant by fresh path: \(readable) (\(file.path.dropFirst(url.path.count)))")
        }
        out.append("  markdown files seen (capped at 5000 entries walked): \(markdown.count)")

        let probe = url.appending(path: ".spacecommand-probe-\(UUID().uuidString)")
        do {
            try Data("probe\n".utf8).write(to: probe)
            try fm.removeItem(at: probe)
            out.append("  write + delete: ok")
        } catch {
            out.append("  write + delete: FAILED \(error.localizedDescription)")
        }

        url.stopAccessingSecurityScopedResource()
        let afterStop = (try? fm.contentsOfDirectory(atPath: url.path)) != nil
        out.append("  list after stop: \(afterStop)")
        return out
    }

    /// A folder next to the roots that was never granted should stay closed.
    static func outsideGrant() -> String {
        let home = getpwuid(getuid()).flatMap { String(validatingCString: $0.pointee.pw_dir) } ?? "/"
        let documents = URL(filePath: home).appending(path: "Documents")
        let open = (try? FileManager.default.contentsOfDirectory(atPath: documents.path)) != nil
        return "ungranted ~/Documents listable: \(open)"
    }

    private static func firstMarkdown(under url: URL, limit: Int) -> [URL] {
        guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return [] }
        var found: [URL] = []
        var walked = 0
        for case let file as URL in walker {
            walked += 1
            if walked > limit { break }
            if file.lastPathComponent == "node_modules" { walker.skipDescendants() }
            if file.pathExtension == "md" { found.append(file) }
        }
        return found
    }
}

// MARK: - UI

struct RootsView: View {
    @State private var roots = Roots.load()
    @State private var report: [String] = []
    @State private var targeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Grant a folder, or drop one on this window.")
                Spacer()
                Button("Probe All") { probe() }
                Button("Add Folder…") { choose() }
                    .keyboardShortcut(.defaultAction)
            }
            List {
                ForEach(roots, id: \.self) { root in
                    HStack {
                        Text(root.path).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Text(root.via).foregroundStyle(.secondary)
                    }
                    .contextMenu { Button("Remove") { roots = Roots.remove(root) } }
                }
            }
            .frame(minHeight: 100)
            ScrollView {
                Text(report.joined(separator: "\n"))
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .border(targeted ? Color.accentColor : .clear, width: 2)
        .dropDestination(for: URL.self) { urls, _ in
            for url in urls where url.hasDirectoryPath { add(url, via: "drop") }
            return true
        } isTargeted: { targeted = $0 }
        .onAppear { probe() }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Grant Access"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls { add(url, via: "open panel") }
    }

    private func add(_ url: URL, via: String) {
        do {
            roots = try Roots.add(url, via: via)
            report = ["added \(url.path) via \(via)"]
            probe()
        } catch {
            report = ["bookmark FAILED for \(url.path) via \(via): \(error.localizedDescription)"]
        }
    }

    private func probe() {
        report += roots.flatMap { Probe.run(on: $0) } + [Probe.outsideGrant()]
    }
}
