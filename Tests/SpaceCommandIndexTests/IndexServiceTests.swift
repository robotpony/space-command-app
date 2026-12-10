import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// End to end: grants, the first walk, FSEvents, replay after a restart,
/// rebuild, and the user's overrides.
@Suite(.serialized) struct IndexServiceTests {
    func makeTree() throws -> TempTree {
        let tree = try TempTree()
        try tree.gitRepo("space-command", committed: Date())
        try tree.write("space-command/README.md", "# Space Command\n")
        try tree.write("space-command/PLAN.md", "## Phase 1\n\n- [x] Design\n- [ ] Build\n")
        try tree.write("vault/.obsidian/app.json", "{}")
        try tree.write("vault/today.md", "- Write the post #todo #space-command\n- Water plants #todo #garden\n")
        try tree.write("novel/01 Start.md", "x\n")
        try tree.write("novel/02 Middle.md", "x\n")
        try tree.write("novel/03 End.md", "x\n")
        return tree
    }

    @Test func changelogsArentTaskSourcesUntilAProjectTurnsThemOn() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/CHANGELOG.md", "## 0.1\n\n- Select a #todo goes to Today.\n")
        try tree.write("app/docs/notes.md", "- Kept #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        func paths() async throws -> [String] { try await index.snapshot().items.map(\.item.path).sorted() }
        #expect(try await paths() == ["app/docs/notes.md"])
        try await index.update(settings: IndexSettings(changelogProjects: [RootPath(root: root, path: "app")]))
        #expect(try await paths() == ["app/CHANGELOG.md", "app/docs/notes.md"])
        try await index.update(settings: IndexSettings())
        let after = try await paths()
        #expect(after == ["app/docs/notes.md"])
        await index.stop()
    }

    /// Quitting saves each root's event ID, so the next launch replays from
    /// there rather than from the last walk (CR-5).
    @Test func stopSavesWhereEachRootsHistoryWasLeft() async throws {
        let tree = try TempTree()
        try tree.write("notes.md", "- Kept #todo\n")
        let store = try Store()
        let index = IndexService(store: store, watching: false)
        let root = try await index.addRoot(tree.url)
        let before = RootWatcher.currentEventID
        await index.stop()
        let saved = try #require(try store.rootState(root))
        #expect(UInt64(bitPattern: try #require(saved.eventID)) >= before)
    }

    /// Settings › Folders' Rename…: the folder's loose files go by its new
    /// name in the panel's groups, and back to its own when it's cleared.
    @Test func aFoldersGivenNameNamesItsLooseFiles() async throws {
        let tree = try TempTree()
        try tree.write("notes.md", "- Loose #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        func names() async throws -> [String] { TaskList.placed(try await index.snapshot(), scope: .all).map(\.title) }
        #expect(try await names().contains(tree.url.lastPathComponent))
        try await index.update(settings: IndexSettings(folderNames: [root: "Inbox"]))
        #expect(try await index.snapshot().roots.first?.name == "Inbox")
        #expect(try await names().contains("Inbox"))
        try await index.update(settings: IndexSettings())
        #expect(try await index.snapshot().roots.first?.name == tree.url.lastPathComponent)
        await index.stop()
    }

    @Test func grantingARootIndexesIt() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        #expect(snapshot.roots.map(\.id) == [root])
        #expect(snapshot.projects.map(\.ref.path).sorted() == ["space-command", "vault"])
        #expect(snapshot.project(RootPath(root: root, path: "space-command"))?.branch == "main")
        // A vault is a project with recency and drift, never setup flags.
        #expect(snapshot.project(RootPath(root: root, path: "vault"))?.project.signals == [.vault])
        #expect(snapshot.health[RootPath(root: root, path: "vault")]?.signals.contains { if case .missingSetup = $0 { true } else { false } } == false)
        #expect(snapshot.vaults == [RootPath(root: root, path: "vault")])
        #expect(snapshot.plans[RootPath(root: root, path: "space-command/PLAN.md")]?.done == 1)

        let project = RootPath(root: root, path: "space-command")
        #expect(snapshot.tagLinks["space-command"] == .matched(project))
        #expect(snapshot.tagLinks["garden"] == .unmatched)
        let (located, tagged) = snapshot.items(in: project)
        #expect(located.map(\.item.displayText) == ["Design", "Build"])
        #expect(tagged.map(\.item.displayText) == ["Write the post #todo #space-command"])
        #expect(snapshot.suggestions.map(\.folder.path) == ["novel"])
        #expect(snapshot.roots.first?.skippedSymlinks == 0)
        #expect(snapshot.health[project]?.signals.contains(.missingSetup(files: ["LICENSE", "CHANGELOG", "CLAUDE"])) == true)
        await index.stop()
    }

    /// Every project's items come from one pass, and match a filter over
    /// every item: its own tag doesn't make a located item tagged too, two
    /// linked tags list it once, and a changed snapshot gathers them again.
    @Test func eachProjectsItemsMatchAFilterOverEveryItem() async throws {
        let tree = try makeTree()
        try tree.write("space-command/NOTES.md", "- Own tag #todo #space-command\n")
        try tree.write("vault/twice.md", "- Twice #todo #space-command #vault\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        var snapshot = try await index.snapshot()
        func filtered(_ snapshot: IndexSnapshot, _ project: RootPath) -> ([String], [String]) {
            let linked = Set(snapshot.tagLinks.compactMap { $0.value.project == project ? $0.key : nil })
            return (snapshot.items.filter { $0.project == project }.map(\.item.displayText),
                    snapshot.items.filter { $0.project != project && !linked.isDisjoint(with: $0.item.categoryTags) }
                        .map(\.item.displayText))
        }
        func check(_ snapshot: IndexSnapshot) {
            for project in snapshot.projects.map(\.ref) {
                let (located, tagged) = snapshot.items(in: project)
                let (wantLocated, wantTagged) = filtered(snapshot, project)
                #expect(located.map(\.item.displayText) == wantLocated)
                #expect(tagged.map(\.item.displayText) == wantTagged)
            }
        }
        check(snapshot)
        let project = try #require(snapshot.projects.first { $0.ref.path == "space-command" }?.ref)
        #expect(snapshot.items(in: project).tagged.filter { $0.item.displayText.hasPrefix("Twice") }.count == 1)
        snapshot.items.removeAll { $0.item.displayText.hasPrefix("Twice") }
        check(snapshot)
        #expect(!snapshot.items(in: project).tagged.contains { $0.item.displayText.hasPrefix("Twice") })
        await index.stop()
    }

    /// A watched folder renamed while the app runs is followed to its new
    /// name, its tasks kept, rather than going stale until relaunch (CR-12).
    @Test func aRootRenamedWhileWatchedIsFollowed() async throws {
        let tree = try TempTree()
        try tree.write("notes/today.md", "- Water plants #todo\n")
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url.appending(path: "notes"))
        try await Task.sleep(for: .milliseconds(200))
        let moved = tree.url.appending(path: "notes-moved")
        try FileManager.default.moveItem(at: tree.url.appending(path: "notes"), to: moved)
        let followed = try await eventually {
            try await index.snapshot().roots.first { $0.id == root }?.url.realPath.path == moved.realPath.path
        }
        #expect(followed)
        #expect(try await index.snapshot().roots.first { $0.id == root }?.unavailable == nil)
        // Still watched where it is now.
        try tree.write("notes-moved/later.md", "- Feed the cat #todo\n")
        let arrived = try await eventually {
            try await index.snapshot().items.contains { $0.item.displayText.hasPrefix("Feed the cat") }
        }
        #expect(arrived)
        await index.stop()
    }

    /// CR-26: editing a note leaves the projects alone; a new project's
    /// marker brings it in.
    @Test func projectsAreWorkedOutAgainOnlyWhenTheyMayHaveChanged() async throws {
        let tree = try TempTree()
        try FileManager.default.createDirectory(at: tree.url.appending(path: "code/app/.git"), withIntermediateDirectories: true)
        try tree.write("code/app/PLAN.md", "- [ ] Ship\n")
        let index = IndexService(store: try Store(), latency: 0.05)
        _ = try await index.addRoot(tree.url.appending(path: "code"))
        try await Task.sleep(for: .milliseconds(200))
        let before = await index.projectRefreshes
        try tree.write("code/app/PLAN.md", "- [ ] Ship\n- [ ] Tell people\n")
        let read = try await eventually {
            try await index.snapshot().items.contains { $0.item.displayText.hasPrefix("Tell people") }
        }
        #expect(read)
        #expect(await index.projectRefreshes == before)

        try FileManager.default.createDirectory(at: tree.url.appending(path: "code/tool/.git"), withIntermediateDirectories: true)
        let found = try await eventually {
            try await index.snapshot().projects.contains { $0.project.name == "tool" }
        }
        #expect(found)
        #expect(await index.projectRefreshes > before)
        await index.stop()
    }

    /// A watched folder that goes (deleted, or its volume ejected) is marked
    /// unavailable rather than staying live and stale.
    @Test func aRootThatGoesWhileWatchedIsUnavailable() async throws {
        let tree = try TempTree()
        try tree.write("notes/today.md", "- Water plants #todo\n")
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url.appending(path: "notes"))
        try await Task.sleep(for: .milliseconds(200))
        try FileManager.default.removeItem(at: tree.url.appending(path: "notes"))
        let marked = try await eventually {
            try await index.snapshot().roots.first { $0.id == root }?.unavailable != nil
        }
        #expect(marked)
        await index.stop()
    }

    @Test func aNestedRootIndexesItsFilesOnceAndTheOuterRootSkipsThem() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let outer = try await index.addRoot(tree.url)
        func roots(of text: String) async throws -> [RootID] {
            try await index.snapshot().items.filter { $0.item.displayText == text }.map(\.root)
        }
        #expect(try await roots(of: "Build") == [outer])

        let inner = try await index.addRoot(tree.url.appending(path: "space-command"))
        #expect(try await roots(of: "Build") == [inner])
        #expect(try await roots(of: "Water plants #todo #garden") == [outer])
        let projects = try await index.snapshot().projects.map(\.ref)
        #expect(Set(projects) == [RootPath(root: inner, path: ""), RootPath(root: outer, path: "vault")])

        // Changes inside the nested root reach it alone.
        try await Task.sleep(for: .milliseconds(200))
        try tree.write("space-command/TODO.md", "- [ ] Ship #todo\n")
        let arrived = try await eventually { try await roots(of: "Ship #todo") == [inner] }
        #expect(arrived)
        try await Task.sleep(for: .milliseconds(300))
        #expect(try await roots(of: "Ship #todo") == [inner])

        try await index.removeRoot(inner)
        #expect(try await roots(of: "Build") == [outer])
        #expect(try await roots(of: "Ship #todo") == [outer])
        await index.stop()
    }

    @Test func anOuterRootGrantedLaterSkipsTheOneInside() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let inner = try await index.addRoot(tree.url.appending(path: "vault"))
        let outer = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        #expect(snapshot.items.filter { $0.item.path == "today.md" }.allSatisfy { $0.root == inner })
        #expect(!snapshot.items.contains { $0.root == outer && $0.item.path.hasPrefix("vault/") })
        await index.stop()
    }

    @Test func anOuterRootCoversAnUnavailableNestedRootUntilItComesBack() async throws {
        let tree = try makeTree()
        let store = try Store()
        let first = IndexService(store: store, latency: 0.05)
        let outer = try await first.addRoot(tree.url)
        let inner = try await first.addRoot(tree.url.appending(path: "space-command"))
        await first.stop()

        // The inner bookmark stops resolving while the app is closed.
        var grant = try #require(try store.grants().first { $0.rootID == inner })
        let bookmark = grant.bookmark
        grant.bookmark = Data("not a bookmark".utf8)
        try store.save(grant)

        let index = IndexService(store: store, latency: 0.05)
        try await index.start()
        func roots(of text: String) async throws -> [RootID] {
            try await index.snapshot().items.filter { $0.item.displayText == text }.map(\.root)
        }
        #expect(try await index.snapshot().roots.first { $0.id == inner }?.unavailable != nil)
        #expect(try await roots(of: "Build") == [outer])
        #expect(try await index.retryUnavailable() == false)

        grant.bookmark = bookmark
        try store.save(grant)
        #expect(try await index.retryUnavailable())
        #expect(try await roots(of: "Build") == [inner])
        await index.stop()
    }

    @Test func changesArriveThroughFSEvents() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        try await index.addRoot(tree.url)
        try await Task.sleep(for: .milliseconds(200))
        try tree.write("vault/new.md", "- Fresh #todo\n")
        let arrived = try await eventually {
            try await index.snapshot().items.contains { $0.item.displayText == "Fresh #todo" }
        }
        #expect(arrived)
        await index.stop()
    }

    @Test func restartReplaysWhatChangedWhileClosed() async throws {
        let tree = try makeTree()
        let store = try Store()
        let first = IndexService(store: store, latency: 0.05)
        try await first.addRoot(tree.url)
        await first.stop()

        try tree.write("vault/today.md", "- Replayed #todo\n")
        try await Task.sleep(for: .milliseconds(300))

        let second = IndexService(store: store, latency: 0.05)
        try await second.start()
        let replayed = try await eventually {
            try await second.snapshot().items.contains { $0.item.displayText == "Replayed #todo" }
        }
        #expect(replayed)
        await second.stop()
    }

    @Test func aFolderRenamedWhileClosedIsWalked() async throws {
        // Its bookmark follows it, but FSEvents' history is for the old
        // path, so an edit made after the rename is read by a walk (review 2026-12-08).
        let tree = try makeTree()
        let store = try Store()
        let first = IndexService(store: store, watching: false)
        try await first.addRoot(tree.url)
        await first.stop()

        let moved = tree.url.deletingLastPathComponent().appending(path: tree.url.lastPathComponent + "-renamed")
        try FileManager.default.moveItem(at: tree.url, to: moved)
        defer { try? FileManager.default.moveItem(at: moved, to: tree.url) }
        try "- After the rename #todo\n".write(to: moved.appending(path: "vault/today.md"), atomically: true, encoding: .utf8)

        let second = IndexService(store: store, watching: false)
        try await second.start()
        #expect(try await second.snapshot().items.contains { $0.item.displayText == "After the rename #todo" })
        await second.stop()
    }

    /// At launch the panel knows its folders before the first read, and
    /// shows last launch's lists from the cache meanwhile (T197).
    @Test func grantedFoldersAreKnownBeforeTheFirstRead() async throws {
        let tree = try makeTree()
        let store = try Store()
        #expect(IndexService(store: store).launch() == .init(granted: 0, cached: false))
        let first = IndexService(store: store, latency: 0.05)
        let root = try await first.addRoot(tree.url)
        await first.stop()

        let second = IndexService(store: store, latency: 0.05)
        #expect(second.launch() == .init(granted: 1, cached: true))
        // Before `start`: the grant, and what the cache held at quit.
        let early = try await second.snapshot()
        #expect(early.roots.map(\.id) == [root])
        #expect(early.items.contains { $0.item.displayText == "Build" })
        await second.stop()

        // After Rebuild Index's clear, or before any read: granted, no cache.
        try store.clearCache()
        let third = IndexService(store: store, latency: 0.05)
        #expect(third.launch() == .init(granted: 1, cached: false))
        #expect(try await third.snapshot().roots.map(\.id) == [root])
        try await third.start()
        #expect(third.launch() == .init(granted: 1, cached: true))
        #expect(third.progress.currentOpening == nil)
        await third.stop()
    }

    @Test func rebuildKeepsGrantsAndOverrides() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        let novel = RootPath(root: root, path: "novel")
        try await index.setPromoted(novel, true)
        try await index.setTagLink("garden", to: novel)
        let before = try await index.snapshot()
        #expect(before.project(novel)?.project.isPromoted == true)
        #expect(before.suggestions.isEmpty)
        #expect(before.tagLinks["garden"] == .redirected(novel))

        try await index.rebuild()
        let after = try await index.snapshot()
        #expect(after.roots.map(\.id) == [root])
        #expect(after.items.count == before.items.count)
        #expect(after.project(novel)?.project.isPromoted == true)
        #expect(after.tagLinks["garden"] == .redirected(novel))
        await index.stop()
    }

    @Test func dismissedSuggestionsStayDismissed() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        try await index.setSuggestionDismissed(RootPath(root: root, path: "novel"), true)
        #expect(try await index.snapshot().suggestions.isEmpty)
        await index.stop()
    }

    @Test func aTagClashAsksInsteadOfLinking() async throws {
        let a = try TempTree()
        let b = try TempTree()
        try a.gitRepo("notes", committed: Date())
        try b.gitRepo("notes", committed: Date())
        try a.write("todo.md", "- Tidy #todo #notes\n")
        let index = IndexService(store: try Store(), latency: 0.05)
        try await index.addRoot(a.url)
        try await index.addRoot(b.url)
        var snapshot = try await index.snapshot()
        guard case .ambiguous(let choices) = snapshot.tagLinks["notes"] else {
            Issue.record("expected an ambiguous link")
            return
        }
        #expect(choices.count == 2)
        #expect(snapshot.tagChoices == ["notes"])
        try await index.setTagChoiceDismissed("notes", true)
        snapshot = try await index.snapshot()
        #expect(snapshot.tagChoices.isEmpty)
        await index.stop()
    }

    @Test func removingARootForgetsIt() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        try await index.removeRoot(root)
        let snapshot = try await index.snapshot()
        #expect(snapshot.roots.isEmpty && snapshot.items.isEmpty && snapshot.projects.isEmpty)
    }

    @Test func removingAllRootsForgetsEveryFolder() async throws {
        let (one, two) = (try makeTree(), try makeTree())
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(one.url)
        _ = try await index.addRoot(two.url)
        try await index.removeAllRoots()
        let snapshot = try await index.snapshot()
        #expect(snapshot.roots.isEmpty && snapshot.items.isEmpty)
    }

    @Test func grantingAFolderTwiceKeepsOneRoot() async throws {
        let tree = try TempTree()
        try tree.write("TODO.md", "- [ ] Once\n")
        let index = IndexService(store: try Store(), watching: false)
        let first = try await index.addRoot(tree.url)
        let again = try await index.addRoot(tree.url.appending(path: "."))
        #expect(again == first)
        let snapshot = try await index.snapshot()
        #expect(snapshot.roots.count == 1)
        #expect(snapshot.items.count == 1)
    }

    @Test func aPlanInANewFolderIsSuggestedLive() async throws {
        // As the watcher delivers them (BUGS.md): the folder made, then its PLAN.md.
        let tree = try TempTree()
        try tree.write("README.md", "# Root\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        #expect(try await index.snapshot().suggestions.isEmpty)
        try tree.mkdir("plans")
        await index.apply(paths: [tree.absolute("plans")], root: root)
        try tree.write("plans/PLAN.md", "# Plan\n\n- [ ] Start\n")
        await index.apply(paths: [tree.absolute("plans/PLAN.md")], root: root)
        #expect(try await index.snapshot().suggestions.map(\.folder.path) == ["plans"])

        // A whole folder holding a PLAN.md, moved in: one path, the folder's.
        let outside = try TempTree()
        try outside.write("moved/PLAN.md", "# Plan\n\n- [ ] Start\n")
        try FileManager.default.moveItem(at: outside.url.appending(path: "moved"), to: tree.url.appending(path: "moved"))
        await index.apply(paths: [tree.absolute("moved")], root: root)
        #expect(try await index.snapshot().suggestions.map(\.folder.path).sorted() == ["moved", "plans"])
        await index.stop()
    }

    @Test func aSubmodulesCommitRefreshesItsFacts() async throws {
        let tree = try TempTree()
        // The submodule's git lives in its parent's .git/modules/fugu.
        try tree.gitRepo("chef", committed: Date(timeIntervalSince1970: 1_700_000_000))
        func commit(_ stamp: Int) throws {
            try tree.write("chef/.git/modules/fugu/logs/HEAD", "0000 1111 Me <me@example.com> \(stamp) -0700\tcommit: Work\n")
        }
        try tree.write("chef/.git/modules/fugu/HEAD", "ref: refs/heads/main\n")
        try commit(1_700_000_000)
        try tree.write("chef/.gitmodules", "[submodule \"fugu\"]\n\tpath = fugu\n")
        try tree.write("chef/fugu/.git", "gitdir: ../.git/modules/fugu\n")
        try tree.write("chef/fugu/README.md", "# Fugu\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let fugu = RootPath(root: root, path: "chef/fugu")
        func lastCommit() async throws -> Date? {
            try await index.snapshot().projects.first { $0.ref == fugu }?.lastCommit
        }
        #expect(try await lastCommit() == Date(timeIntervalSince1970: 1_700_000_000))

        try commit(1_700_000_900)
        await index.apply(paths: [tree.absolute("chef/.git/modules/fugu/logs/HEAD")], root: root)
        #expect(try await lastCommit() == Date(timeIntervalSince1970: 1_700_000_900))
    }

    @Test func anIgnoreAddedOrRemovedChangesOnlyWhatItCovers() async throws {
        // Leave Out and − in Settings › Folders (BUGS.md): no walk of the whole root.
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/notes.md", "- Ship it #todo\n")
        try tree.gitRepo("archive/old", committed: Date())
        try tree.write("archive/old/notes.md", "- Long gone #todo\n")
        try tree.write("archive/old/build/out.md", "- Built #todo\n")
        try tree.write("archive/old/.gitignore", "build/\n")
        try tree.write("drafts/a.md", "- Draft #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        func projects() async throws -> [String] { try await index.snapshot().projects.map(\.ref.path).sorted() }
        func paths() async throws -> [String] { try await index.snapshot().items.map(\.item.path).sorted() }
        func config(_ text: String) async throws {
            try tree.write(".spacecommand.toml", text)
            await index.apply(paths: [tree.absolute(".spacecommand.toml")], root: root)
        }
        #expect(try await projects() == ["app", "archive/old"])

        try await config("ignore = [\"archive/old/\", \"*.md\"]\n")
        #expect(try await projects() == ["app"])
        #expect(try await paths().isEmpty)
        #expect(try await index.snapshot().roots.first?.ignores == ["archive/old/", "*.md"])

        // Removing lets back in what it covered, and the .gitignore still holds.
        try await config("ignore = [\"archive/old/\"]\n")
        #expect(try await paths() == ["app/notes.md", "drafts/a.md"])
        try await config("ignore = []\n")
        #expect(try await projects() == ["app", "archive/old"])
        #expect(try await paths() == ["app/notes.md", "archive/old/notes.md", "drafts/a.md"])

        // The same bytes again (FSEvents re-reporting our own write) change nothing.
        await index.apply(paths: [tree.absolute(".spacecommand.toml")], root: root)
        #expect(try await paths() == ["app/notes.md", "archive/old/notes.md", "drafts/a.md"])
        await index.stop()
    }

    @Test func aChangedTaskFormatStillRereadsTheRoot() async throws {
        let tree = try TempTree()
        try tree.write("lists/home.list", "[ ] Fix the gate\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        #expect(try await index.snapshot().items.isEmpty)
        try tree.write(".spacecommand.toml", """
        [[tasks]]
        glob = "lists/*.list"
        pattern = '^\\[(?<done> |x)\\] (?<text>.+)$'
        """)
        await index.apply(paths: [tree.absolute(".spacecommand.toml")], root: root)
        #expect(try await index.snapshot().items.map(\.item.path) == ["lists/home.list"])
        await index.stop()
    }

    @Test func leaveOutThroughTheWriterDropsTheProjectAndItsItems() async throws {
        // BUGS.md: Leave Out in Settings changed nothing in the panel. As the
        // app does it: the Writer edits .spacecommand.toml, then reads it back.
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/TODO.md", "- [ ] Keep me #todo\n")
        try tree.gitRepo("archive/old", committed: Date())
        try tree.write("archive/old/TODO.md", "- [ ] Leave me #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let config = RootPath(root: root, path: ".spacecommand.toml")
        try await index.perform("Add Ignore", FileChange(config, .create(ConfigEditor.newFile("ignore", ["archive/old/"]))))
        var snapshot = try await index.snapshot()
        #expect(snapshot.projects.map(\.ref.path).sorted() == ["app"])
        #expect(snapshot.items.map(\.item.path) == ["app/TODO.md"])
        try await index.perform("Remove Ignore", FileChange(config, .edit { ConfigEditor.remove(["archive/old/"], from: "ignore", in: $0) }))
        snapshot = try await index.snapshot()
        #expect(snapshot.projects.map(\.ref.path).sorted() == ["app", "archive/old"])
        #expect(snapshot.items.map(\.item.path).sorted() == ["app/TODO.md", "archive/old/TODO.md"])
        await index.stop()
    }

    @Test func aConfigDirectoryKeepsTheFoldersOwnConfigUntouched() async throws {
        // A test run (--config-dir): the real .spacecommand.toml is neither read nor written.
        let tree = try TempTree()
        let configs = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/TODO.md", "- [ ] Mine #todo\n")
        try tree.gitRepo("old", committed: Date())
        try tree.write("old/TODO.md", "- [ ] Old #todo\n")
        let real = "ignore = [\"app/\"]\n"
        try tree.write(".spacecommand.toml", real)
        let index = IndexService(store: try Store(), watching: false, configDirectory: configs.url)
        let root = try await index.addRoot(tree.url)
        #expect(try await index.snapshot().projects.map(\.ref.path).sorted() == ["app", "old"])

        let config = RootPath(root: root, path: ".spacecommand.toml")
        try await index.perform("Add Ignore", FileChange(config, .create(ConfigEditor.newFile("ignore", ["old/"]))))
        #expect(try await index.snapshot().projects.map(\.ref.path) == ["app"])
        #expect(try await index.snapshot().roots.first?.ignores == ["old/"])
        #expect(try String(contentsOf: tree.url.appending(path: ".spacecommand.toml"), encoding: .utf8) == real)
        let own = IndexService.configFile(for: tree.url, in: configs.url)
        #expect(RootConfig(toml: try String(contentsOf: own, encoding: .utf8)).ignore == ["old/"])

        // A change to the real one, as FSEvents reports it, changes nothing here.
        try tree.write(".spacecommand.toml", "ignore = [\"app/\", \"old/\"]\n")
        await index.apply(paths: [tree.absolute(".spacecommand.toml")], root: root)
        #expect(try await index.snapshot().projects.map(\.ref.path) == ["app"])
        await index.stop()
    }
}
