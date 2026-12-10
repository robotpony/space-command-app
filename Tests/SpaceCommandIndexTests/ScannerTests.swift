import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

@Suite struct ScannerTests {
    @Test func walkReadsTextFilesAndPrunes() throws {
        let tree = try TempTree()
        try tree.write("notes/a.md", "- Ship it #todo\n")
        try tree.write("notes/b.txt", "- Plain #todo\n")
        try tree.write("notes/c.swift", "// #todo not a text type\n")
        try tree.write(".obsidian/workspace.md", "#todo\n")
        try tree.write("web/node_modules/pkg/README.md", "#todo\n")
        try tree.write("app/.build/x.md", "#todo\n")
        let harness = try Harness(tree)
        try harness.walk()
        #expect(try harness.paths() == ["notes/a.md", "notes/b.txt"])
        #expect(try harness.items("notes/a.md").map(\.displayText) == ["Ship it #todo"])
    }

    @Test func aFileOverTheSizeCapIsntRead() throws {
        let tree = try TempTree()
        try tree.write("notes/a.md", "- Ship it #todo\n")
        let big = "- Line #todo\n" + String(repeating: "x", count: Int(RootScanner.largestFile))
        try tree.write("logs/huge.txt", big)
        let harness = try Harness(tree)
        try harness.walk()
        #expect(try harness.paths() == ["notes/a.md"])

        // Grown past it: forgotten.
        try tree.write("notes/a.md", "- Ship it #todo\n" + String(repeating: "x", count: Int(RootScanner.largestFile)))
        try harness.walk()
        #expect(try harness.paths() == [])
    }

    @Test func honoursGitignoreUnlessTurnedOff() throws {
        let tree = try TempTree()
        try tree.write(".gitignore", "drafts/\n")
        try tree.write("app/.gitignore", "*.txt\n!keep.txt\n")
        try tree.write("drafts/a.md", "x\n")
        try tree.write("app/a.txt", "x\n")
        try tree.write("app/keep.txt", "x\n")
        try tree.write("b.txt", "x\n")
        var harness = try Harness(tree)
        try harness.walk()
        #expect(try harness.paths() == ["app/keep.txt", "b.txt"])

        harness = try Harness(tree, settings: IndexSettings(honourGitignore: false))
        try harness.walk()
        #expect(try harness.paths() == ["app/a.txt", "app/keep.txt", "b.txt", "drafts/a.md"])
    }

    @Test func rootConfigAddsIgnoresAndFormats() throws {
        let tree = try TempTree()
        try tree.write(".spacecommand.toml", """
        ignore = ["archive"]

        [[tasks]]
        glob = "lists/*.list"
        pattern = '^\\[(?<done> |x)\\] (?<text>.+)$'
        """)
        try tree.write("archive/old.md", "#todo\n")
        try tree.write("lists/home.list", "[ ] Fix the gate\n[x] Paint\n")
        let harness = try Harness(tree)
        try harness.walk()
        #expect(try harness.paths() == ["lists/home.list"])
        #expect(try harness.items("lists/home.list").map(\.status) == [.open, .done])
    }

    @Test func unchangedFilesArentReparsed() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- One #todo\n")
        let harness = try Harness(tree)
        #expect(try harness.walk().changedFiles == 1)
        #expect(try harness.walk().changedFiles == 0)
        // Same bytes, new mtime: hashed, not parsed.
        try tree.touch("a.md", daysAgo: 1)
        #expect(try harness.walk().changedFiles == 0)
        try tree.write("a.md", "- One #todo\n- Two #todo\n")
        #expect(try harness.walk().changedFiles == 1)
        #expect(try harness.items("a.md").count == 2)
    }

    @Test func evictedFilesAreNeverRead() throws {
        let tree = try TempTree()
        try tree.write("cloud.md", "- Read before eviction #todo\n")
        let harness = try Harness(tree)
        try harness.walk()
        let evicted = FileStat(kind: .file, inode: 9, device: 0, mtime: 5, size: 0, isDataless: true)

        // Read before: items kept, file marked evicted.
        try harness.scanner.process("cloud.md", stat: evicted, existing: try harness.store.file("root", "cloud.md"),
                                    root: harness.root, reparse: false)
        #expect(try harness.store.file("root", "cloud.md")?.evicted == true)
        #expect(try harness.items("cloud.md").count == 1)

        // Never read: listed as not downloaded, with no items.
        try harness.scanner.process("never.md", stat: evicted, existing: nil, root: harness.root, reparse: false)
        #expect(try harness.store.file("root", "never.md")?.evicted == true)
        #expect(try harness.store.file("root", "never.md")?.hash == nil)
        #expect(try harness.items("never.md").isEmpty)
    }

    @Test func binaryAndUndecodableFilesAreSkipped() throws {
        let tree = try TempTree()
        try Data([0x23, 0x00, 0x74]).write(to: tree.url.appending(path: "nul.md"))
        try Data([0xC3, 0x28]).write(to: tree.url.appending(path: "bad.md"))
        try Data([0xFF, 0xFE] + Array("- Wide #todo\n".utf16).flatMap { [UInt8($0 & 0xFF), UInt8($0 >> 8)] })
            .write(to: tree.url.appending(path: "wide.md"))
        let harness = try Harness(tree)
        try harness.walk()
        #expect(try harness.paths() == ["wide.md"])
        #expect(try harness.items("wide.md").map(\.displayText) == ["Wide #todo"])
    }

    @Test func eventPathsAddChangeAndRemove() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- A #todo\n")
        try tree.write("dir/b.md", "- B #todo\n")
        let harness = try Harness(tree)
        try harness.walk()

        try tree.write("new.md", "- New #todo\n")
        try tree.write("a.md", "- A changed #todo\n")
        try harness.apply("new.md", "a.md")
        #expect(try harness.paths() == ["a.md", "dir/b.md", "new.md"])
        #expect(try harness.items("a.md").map(\.displayText) == ["A changed #todo"])

        try tree.remove("new.md")
        try harness.apply("new.md")
        #expect(try harness.paths() == ["a.md", "dir/b.md"])
    }

    @Test func folderRenameArrivesAsTwoPaths() throws {
        let tree = try TempTree()
        try tree.write("old/b.md", "- B #todo\n")
        let harness = try Harness(tree)
        try harness.walk()
        try tree.move("old", "new")
        try harness.apply("old", "new")
        #expect(try harness.paths() == ["new/b.md"])
        #expect(try harness.store.folders(in: "root").map(\.path) == ["", "new"])
    }

    @Test func ignoredEventPathsAreDropped() throws {
        let tree = try TempTree()
        try tree.write(".gitignore", "vendor\n")
        let harness = try Harness(tree)
        try harness.walk()
        try tree.write("vendor/lib/README.md", "#todo\n")
        try tree.write("node_modules/x/a.md", "#todo\n")
        try harness.apply("vendor/lib/README.md", "node_modules/x/a.md")
        #expect(try harness.paths().isEmpty)
    }

    @Test func configChangesAskForAWalk() throws {
        let tree = try TempTree()
        let harness = try Harness(tree)
        try harness.walk()
        try tree.write(".spacecommand.toml", "ignore = [\"x\"]\n")
        #expect(try harness.apply(".spacecommand.toml").needsFullWalk?.reparse == true)
        try tree.write("sub/.gitignore", "*.md\n")
        #expect(try harness.apply("sub/.gitignore").needsFullWalk?.reparse == false)
    }

    @Test func aWorktreesCommitMarksTheWorktree() throws {
        // Its commits land in the main repo's .git/worktrees/<name>/ (review 2026-12-08).
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("wt/.git", "gitdir: \(tree.url.realPath.path)/app/.git/worktrees/wt\n")
        try tree.write("app/.git/worktrees/wt/gitdir", "\(tree.url.realPath.path)/wt/.git\n")
        let harness = try Harness(tree)
        try harness.walk()
        let report = try harness.apply("app/.git/worktrees/wt/logs/HEAD")
        #expect(report.gitChanged == ["app", "wt"])
    }

    @Test func gitInternalsMarkTheRepo() throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        let harness = try Harness(tree)
        try harness.walk()
        let report = try harness.apply("app/.git/logs/HEAD", "app/.git/index")
        #expect(report.gitChanged == ["app"])
        #expect(try harness.paths().isEmpty)
    }

    @Test func submoduleGitInternalsMarkTheSubmodule() {
        func changed(_ path: String, in project: String) -> Set<String> {
            RootScanner.submodules(changedBy: path.split(separator: "/").map(String.init)[...], in: project)
        }
        #expect(changed("modules/fugu/logs/HEAD", in: "chef").contains("chef/fugu"))
        #expect(changed("modules/themes/a/HEAD", in: "").contains("themes/a"))
        #expect(changed("modules/a/modules/b/HEAD", in: "").contains("a/b"))
        #expect(changed("logs/HEAD", in: "chef").isEmpty)
    }

    @Test func symlinkedFoldersAreCountedNotFollowed() throws {
        let tree = try TempTree()
        try tree.write("elsewhere/secret.md", "- Outside #todo\n")
        try tree.write("root/a.md", "- Inside #todo\n")
        try FileManager.default.createSymbolicLink(atPath: tree.absolute("root/linked"), withDestinationPath: tree.absolute("elsewhere"))
        try FileManager.default.createSymbolicLink(atPath: tree.absolute("root/.hidden-link"), withDestinationPath: tree.absolute("elsewhere"))
        try FileManager.default.createSymbolicLink(atPath: tree.absolute("root/file-link.md"), withDestinationPath: tree.absolute("root/a.md"))
        let store = try Store()
        let root = RootContext.load(id: "root", url: tree.url.appending(path: "root"))
        try RootScanner(store: store, settings: IndexSettings()).walk(root)
        #expect(try store.files(in: "root").keys.sorted() == ["a.md"])
        #expect(try store.folders(in: "root").map(\.symlinkedFolders) == [1])
    }

    @Test func foldersRecordTheirMarkers() throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/README.md", "# App\n")
        try tree.write("app/notes.md", "x\n")
        try tree.write("book/01 Opening.md", "x\n")
        try tree.write("book/02 Middle.md", "x\n")
        try tree.write("book/Chapter 3.md", "x\n")
        try tree.write("book/2026-10-16.md", "x\n")
        let harness = try Harness(tree)
        try harness.walk()
        let folders = Dictionary(uniqueKeysWithValues: try harness.store.folders(in: "root").map { ($0.path, $0) })
        #expect(folders["app"]?.markers == [".git", "README.md"])
        #expect(folders["book"]?.chapterFiles == 3)
    }

    @Test func aWalkCountsItsProgress() throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/notes.md", "- One #todo\n")
        try tree.write("vault/.obsidian/app.json", "{}")
        try tree.write("misc/a.md", "x\n")
        let harness = try Harness(tree)
        let progress = ScanProgress()
        try RootScanner(store: harness.store, settings: harness.settings, progress: progress).walk(harness.root)
        // The root, app, vault and misc; .git and .obsidian are ignored.
        #expect(progress.current.folders == 4)
        #expect(progress.current.projects == 2)
        progress.reset()
        #expect(progress.current == ScanProgress.Counts())
    }
}
