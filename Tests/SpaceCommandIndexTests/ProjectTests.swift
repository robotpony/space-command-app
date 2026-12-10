import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

private func folder(_ path: String, _ markers: [String], chapters: Int = 0) -> FolderRecord {
    FolderRecord(rootID: "r", path: path, markers: markers, chapterFiles: chapters)
}

@Suite struct ProjectDetectionTests {
    @Test func gitAndHugoAreDetected() {
        let projects = ProjectDetector.detect(folders: [
            folder("", []),
            folder("app", [".git", "README.md"]),
            folder("site", ["hugo.toml"]),
            folder("old-site", ["config.toml", "content"]),
            folder("tool", ["config.yaml"]),
        ], promoted: [], rootName: "projects").projects
        #expect(projects.map(\.path) == ["app", "old-site", "site"])
        #expect(projects.map(\.signals) == [[.git], [.hugo], [.hugo]])
    }

    @Test func aConfigFolderMakesASite() {
        let detected = ProjectDetector.detect(folders: [
            folder("cookbook", ["config", "content"]),
            folder("cookbook/config", ["_default"]),
            folder("cookbook/config/_default", ["hugo.toml"]),
            folder("cookbook/config/production", ["hugo.toml"]),
            folder("legacy", ["config"]),
            folder("legacy/config/_default", ["config.yaml"]),
            folder("app/config/_default", ["settings.toml"]),
        ], promoted: [], rootName: "writing")
        #expect(detected.projects.map(\.path) == ["cookbook", "legacy"])
        #expect(detected.projects.map(\.signals) == [[.hugo], [.hugo]])
        // The config folder isn't a site inside the site.
        #expect(detected.nested.isEmpty)
    }

    @Test func promotedFoldersAndTheRootItself() {
        let projects = ProjectDetector.detect(folders: [folder("", [".git"]), folder("books/novel", [])],
                                              promoted: ["books/novel"], rootName: "writing").projects
        #expect(projects.map(\.name) == ["writing", "novel"])
        #expect(projects[1].isPromoted)
    }

    @Test func micrositesSkipFixtures() {
        let detected = ProjectDetector.detect(folders: [
            folder("fugu", [".git"]),
            folder("fugu/exampleSite", ["hugo.toml"]),
            folder("fugu/tests/sites/a", ["hugo.toml"]),
            folder("fugu/docs", ["hugo.toml"]),
            folder("chef", ["hugo.toml"]),
            folder("chef/themes/blowfish/exampleSite", ["hugo.toml"]),
            folder("chef/themes/blowfish/site", ["hugo.toml"]),
            folder("chef/themes/own", [".git"]),
            folder("chef/themes/own/fixtures/one", ["hugo.toml"]),
            folder("chef/testing", ["hugo.toml"]),
            folder("demo/x", ["hugo.toml"]),
        ], promoted: ["chef/themes/blowfish/site"], rootName: "projects",
           microsites: true, notSites: IndexSettings.defaultNotSites)
        // A nested repo stays a project, as does a promoted site.
        #expect(detected.projects.map(\.path) == ["chef", "chef/testing", "chef/themes/blowfish/site",
                                                   "chef/themes/own", "demo/x", "fugu", "fugu/docs"])
        #expect(detected.fixtures == [
            "fugu/exampleSite": "fugu", "fugu/tests/sites/a": "fugu",
            "chef/themes/blowfish/exampleSite": "chef", "chef/themes/own/fixtures/one": "chef/themes/own",
        ])
        #expect(detected.nested.isEmpty)
    }

    /// Every kind of site, not only Hugo's (question 23): another site
    /// inside a project is a project with the switch on, a fixture under a
    /// Not sites folder, and nothing on its own at the top.
    @Test func otherSitesInsideAProjectAreProjects() {
        let folders = [
            folder("app", [".git"]),
            folder("app/blog", ["_config.yml", "_posts"]),
            folder("app/tests/site", ["astro.config.mjs"]),
            folder("app/notes/news", []),
            folder("loose", ["eleventy.config.js"]),
        ]
        let sites: Set<String> = ["app/blog", "app/tests/site", "app/notes/news", "loose"]
        let on = ProjectDetector.detect(folders: folders, promoted: [], rootName: "projects",
                                        microsites: true, notSites: IndexSettings.defaultNotSites, sites: sites)
        #expect(on.projects.map(\.path) == ["app", "app/blog", "app/notes/news"])
        #expect(on.projects.first { $0.path == "app/blog" }?.signals == [.site])
        #expect(on.fixtures == ["app/tests/site": "app"])
        let off = ProjectDetector.detect(folders: folders, promoted: [], rootName: "projects",
                                         microsites: false, notSites: IndexSettings.defaultNotSites, sites: sites)
        #expect(off.projects.map(\.path) == ["app"])
        #expect(off.fixtures.isEmpty)
    }

    @Test func notSitesMatchFoldersAtAnyDepth() {
        let defaults = IndexSettings.defaultNotSites
        #expect(ProjectDetector.isFixture("a/exampleSite", inside: "a", notSites: defaults))
        #expect(ProjectDetector.isFixture("a/docs/test/x", inside: "a", notSites: defaults))
        #expect(ProjectDetector.isFixture("a/docs/themes/t/site", inside: "a", notSites: defaults))
        #expect(ProjectDetector.isFixture("a/themes/t", inside: "a", notSites: defaults))
        #expect(!ProjectDetector.isFixture("a/themes", inside: "a", notSites: defaults))
        #expect(!ProjectDetector.isFixture("a/docs", inside: "a", notSites: defaults))
        // Only the path inside the project counts: a project in a test folder keeps its sites.
        #expect(!ProjectDetector.isFixture("test/app/docs", inside: "test/app", notSites: defaults))
        #expect(ProjectDetector.isFixture("a/demo/x", inside: "a", notSites: ["/demo/"]))
        #expect(!ProjectDetector.isFixture("a/docs", inside: "a", notSites: ["", " / "]))
    }

    @Test func aRepoInsideAProjectIsAProjectButASiteIsOnlySuggested() {
        let folders = [
            folder("sites/w42", [".git", "hugo.toml"]),
            folder("sites/w42/themes/w42", [".git"]),
            folder("sites/w42/themes/w42/exampleSite", ["hugo.toml"]),
            folder("sites/w42/docs", ["hugo.toml"]),
        ]
        let detected = ProjectDetector.detect(folders: folders, promoted: [], rootName: "projects")
        #expect(detected.projects.map(\.path) == ["sites/w42", "sites/w42/themes/w42"])
        // A nested site belongs to the deepest project it's in.
        #expect(detected.nested == ["sites/w42/docs": "sites/w42", "sites/w42/themes/w42/exampleSite": "sites/w42/themes/w42"])

        let suggestions = ProjectDetector.suggestions(root: "r", folders: folders, files: [],
                                                      projects: detected.projects.map { RootPath(root: "r", path: $0.path) },
                                                      nested: detected.nested)
        #expect(suggestions.map(\.folder.path) == ["sites/w42/docs", "sites/w42/themes/w42/exampleSite"])
        #expect(suggestions.map(\.reasons) == [[.nested(inside: "sites/w42")], [.nested(inside: "sites/w42/themes/w42")]])
    }

    @Test func ownersFromRemotes() {
        #expect(GitReader.owner(remote: "git@github.com:robotpony/fugu.git") == "github.com/robotpony")
        #expect(GitReader.owner(remote: "https://github.com/nunocoracao/blowfish") == "github.com/nunocoracao")
        #expect(GitReader.owner(remote: "ssh://git@GitHub.com:22/RobotPony/x.git") == "github.com/robotpony")
        #expect(GitReader.owner(remote: "/local/path") == nil)
    }

    @Test func localCommitsCountOnlyCommitsMadeHere() {
        let reflog = """
        0 1 Me <m@x> 1700000000 -0700\tclone: from github.com:x/y
        1 2 Me <m@x> 1700000500 -0700\tcommit: More
        2 3 Me <m@x> 1700000600 -0700\tcommit (amend): More
        3 4 Me <m@x> 1700000700 -0700\tpull: Fast-forward
        """
        #expect(GitReader.localCommits(reflog: reflog) == 2)
    }

    @Test func whoseANestedRepoIs() {
        let parent = "git@github.com:robotpony/not-a-chef.git"
        #expect(Ownership.infer(remote: "git@github.com:robotpony/fugu.git", parentRemote: parent, localCommits: 0)
            == Ownership(isYours: true, reason: .sameOwner("github.com/robotpony")))
        #expect(Ownership.infer(remote: "https://github.com/nunocoracao/blowfish", parentRemote: parent, localCommits: 0)
            == Ownership(isYours: false, reason: .otherOwner("github.com/nunocoracao")))
        #expect(Ownership.infer(remote: "https://github.com/nunocoracao/blowfish", parentRemote: parent, localCommits: 3)
            == Ownership(isYours: true, reason: .commitsHere(3)))
        #expect(Ownership.infer(remote: nil, parentRemote: parent, localCommits: 0) == Ownership(isYours: true, reason: .noRemote))
    }

    @Test func suggestionsComeFromProjectSignals() {
        let folders = [
            folder("", []),
            folder("novel", [], chapters: 4),
            folder("plans", ["PLAN.md"]),
            folder("app", [".git"]),
            folder("app/spike", ["PLAN.md"]),
            folder("two", [], chapters: 2),
        ]
        let note = FileRecord(rootID: "r", path: "garden/notes.md", inode: 0, mtime: 0, size: 0, hash: nil, evicted: false,
                              shape: nil, reviewedKey: nil, reviewedDay: nil, declaresProject: true, plan: nil)
        let suggestions = ProjectDetector.suggestions(root: "r", folders: folders, files: [note],
                                                      projects: [RootPath(root: "r", path: "app")])
        #expect(suggestions.map(\.folder.path) == ["garden", "novel", "plans"])
        #expect(suggestions.map(\.reasons) == [[.projectNote("garden/notes.md")], [.chapterFiles(4)], [.planFile]])
    }
}

@Suite struct TagLinkTests {
    let projects = [
        ProjectInfo(ref: RootPath(root: "a", path: "space-command"),
                    project: Project(name: "space-command", path: "space-command", signals: [.git])),
        ProjectInfo(ref: RootPath(root: "a", path: "notes"), project: Project(name: "notes", path: "notes", signals: [.git])),
        ProjectInfo(ref: RootPath(root: "b", path: "notes"), project: Project(name: "Notes", path: "notes", signals: [.promoted])),
    ]

    @Test func slugMatchesLinkOneProject() {
        #expect(TagLink.resolve(tag: "space-command", projects: projects, override: nil)
            == .matched(RootPath(root: "a", path: "space-command")))
        #expect(TagLink.resolve(tag: "garden", projects: projects, override: nil) == .unmatched)
    }

    @Test func aClashLinksNeither() {
        #expect(TagLink.resolve(tag: "notes", projects: projects, override: nil)
            == .ambiguous([RootPath(root: "a", path: "notes"), RootPath(root: "b", path: "notes")]))
    }

    @Test func overridesWin() {
        #expect(TagLink.resolve(tag: "space-command", projects: projects,
                                override: TagLinkRecord(tag: "space-command", rootID: nil, path: nil)) == .unlinked)
        #expect(TagLink.resolve(tag: "notes", projects: projects,
                                override: TagLinkRecord(tag: "notes", rootID: "b", path: "notes"))
            == .redirected(RootPath(root: "b", path: "notes")))
        // A redirect to a project that's gone falls back to the slug.
        #expect(TagLink.resolve(tag: "space-command", projects: projects,
                                override: TagLinkRecord(tag: "space-command", rootID: "a", path: "gone"))
            == .matched(RootPath(root: "a", path: "space-command")))
    }
}

@Suite struct GitReaderTests {
    @Test func reflogGivesTheLastCommitNotACheckout() {
        let reflog = """
        0 1 Me <m@x> 1700000000 -0700\tcommit (initial): Start
        1 2 Me <m@x> 1700000500 -0700\tcommit: More
        2 2 Me <m@x> 1700009999 -0700\tcheckout: moving from main to spike
        """
        #expect(GitReader.lastCommit(reflog: reflog) == Date(timeIntervalSince1970: 1_700_000_500))
        #expect(GitReader.lastCommit(reflog: "") == nil)
        #expect(GitReader.commits(reflog: reflog) == [Date(timeIntervalSince1970: 1_700_000_000),
                                                      Date(timeIntervalSince1970: 1_700_000_500)])
    }

    @Test func factsFromARepo() throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date(timeIntervalSince1970: 1_700_000_000), branch: "trunk")
        let facts = GitReader.facts(project: tree.url.appending(path: "app"))
        #expect(facts == GitReader.Facts(lastCommit: Date(timeIntervalSince1970: 1_700_000_000),
                                         commits: [Date(timeIntervalSince1970: 1_700_000_000)], branch: "trunk",
                                         remote: "git@example.com:me/app.git", localCommits: 1,
                                         started: Date(timeIntervalSince1970: 1_700_000_000)))
    }

    @Test func gitFileFollowsItsGitdir() throws {
        let tree = try TempTree()
        try tree.gitRepo("real", committed: Date(timeIntervalSince1970: 1_700_000_000))
        try tree.write("worktree/.git", "gitdir: ../real/.git\n")
        #expect(GitReader.facts(project: tree.url.appending(path: "worktree")).branch == "main")
    }
}

@Suite struct ProjectRenameTests {
    private func makeProject() throws -> (url: URL, ref: (IndexService) async throws -> RootPath) {
        let url = FileManager.default.temporaryDirectory.appending(path: "rename-\(UUID().uuidString)")
        let repo = url.appending(path: "warped-space-command")
        try FileManager.default.createDirectory(at: repo.appending(path: ".git"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: repo.appending(path: "themes/fugu/.git"), withIntermediateDirectories: true)
        try "- [ ] old #warped-space-command #todo\n- [ ] new #space-command #todo\n- [ ] other #garden #todo\n"
            .write(to: url.appending(path: "notes.md"), atomically: true, encoding: .utf8)
        return (url, { index in
            let root = try await index.addRoot(url)
            return RootPath(root: root, path: "warped-space-command")
        })
    }

    @Test func aNameShowsAndBothTagsLink() async throws {
        let tree = try makeProject()
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        try await index.setProjectName(ref, to: " Space Command ")
        let snapshot = try await index.snapshot()
        let project = try #require(snapshot.project(ref)?.project)
        #expect(project.name == "Space Command")
        #expect(project.folderName == "warped-space-command")
        #expect(project.path == "warped-space-command")
        #expect(snapshot.tagLinks["space-command"] == .matched(ref))
        #expect(snapshot.tagLinks["warped-space-command"] == .matched(ref))
        #expect(snapshot.tagLinks["garden"] == .unmatched)
        let source = try String(contentsOf: tree.url.appending(path: "notes.md"), encoding: .utf8)
        #expect(source.contains("#warped-space-command"))
        await index.stop()
    }

    @Test func aNameOutlastsARebuildAndGoesWithItsFolder() async throws {
        let tree = try makeProject()
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        try await index.setProjectName(ref, to: "space-command")
        try await index.rebuild()
        #expect(try await index.snapshot().project(ref)?.project.name == "space-command")
        try await index.removeRoot(ref.root)
        let again = try await index.addRoot(tree.url)
        #expect(try await index.snapshot().project(RootPath(root: again, path: ref.path))?.project.isRenamed == false)
        await index.stop()
    }

    @Test func emptyOrTheFoldersOwnNameGoesBack() async throws {
        let tree = try makeProject()
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        for back in ["", "  ", "warped-space-command"] {
            try await index.setProjectName(ref, to: "space-command")
            try await index.setProjectName(ref, to: back)
            #expect(try await index.snapshot().project(ref)?.project.isRenamed == false)
        }
        try await index.setProjectName(ref, to: "space-command")
        try await index.setProjectName(ref, to: nil)
        #expect(try await index.snapshot().project(ref)?.project.isRenamed == false)
        await index.stop()
    }

    @Test func aNameAnotherProjectHasAsksWhichItMeans() async throws {
        let tree = try makeProject()
        try FileManager.default.createDirectory(at: tree.url.appending(path: "garden/.git"), withIntermediateDirectories: true)
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        try await index.setProjectName(ref, to: "garden")
        let snapshot = try await index.snapshot()
        let garden = RootPath(root: ref.root, path: "garden")
        #expect(snapshot.tagLinks["garden"] == .ambiguous([garden, ref].sorted()))
        await index.stop()
    }

    @Test func olderScopesStillFindARenamedProject() async throws {
        let tree = try makeProject()
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        let fugu = RootPath(root: ref.root, path: "warped-space-command/themes/fugu")
        var snapshot = try await index.snapshot()
        // Nothing's renamed, so the scope names do all the matching.
        #expect(TaskList.formerScope("warped-space-command", in: snapshot) == nil)
        try await index.setProjectName(ref, to: "space-command")
        snapshot = try await index.snapshot()
        #expect(TaskList.formerScope("Warped-Space-Command", in: snapshot) == ref)
        #expect(TaskList.formerScope("warped-space-command/themes/fugu", in: snapshot) == fugu)
        #expect(TaskList.formerScope("space-command", in: snapshot) == nil)
        await index.stop()
    }

    @Test func everyEarlierNameStillFinds() async throws {
        let tree = try makeProject()
        try "- [ ] b #beta #todo\n- [ ] c #gamma #todo\n".write(to: tree.url.appending(path: "more.md"), atomically: true, encoding: .utf8)
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        try await index.setProjectName(ref, to: "alpha")
        try await index.setProjectName(ref, to: "beta")
        try await index.setProjectName(ref, to: "gamma")
        let snapshot = try await index.snapshot()
        #expect(snapshot.project(ref)?.project.earlierNames == ["alpha", "beta"])
        #expect(snapshot.tagLinks["beta"] == .matched(ref))
        #expect(snapshot.tagLinks["gamma"] == .matched(ref))
        #expect(TaskList.formerScope("BETA", in: snapshot) == ref)
        #expect(TaskList.formerScope("warped-space-command", in: snapshot) == ref)
        #expect(TaskList.formerScope("gamma", in: snapshot) == nil)
        #expect(TaskList.formerScope("alpha/themes/fugu", in: snapshot)?.path == "warped-space-command/themes/fugu")
        await index.stop()
    }

    @Test func aNameTakenBackIsntAlsoAnEarlierOne() async throws {
        let tree = try makeProject()
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        try await index.setProjectName(ref, to: "alpha")
        try await index.setProjectName(ref, to: "beta")
        try await index.setProjectName(ref, to: "Alpha")
        #expect(try await index.projectNameState(of: ref) == ProjectNameState(name: "Alpha", earlierNames: ["beta"]))
        // Back to the folder's name: what it was called still finds it.
        try await index.setProjectName(ref, to: nil)
        #expect(try await index.projectNameState(of: ref) == ProjectNameState(name: nil, earlierNames: ["beta", "Alpha"]))
        // The same name again changes nothing.
        try await index.setProjectName(ref, to: "beta")
        try await index.setProjectName(ref, to: "beta")
        #expect(try await index.projectNameState(of: ref) == ProjectNameState(name: "beta", earlierNames: ["Alpha"]))
        await index.stop()
    }

    @Test func undoPutsBothBackSoAMistakeIsntAnAlias() async throws {
        let tree = try makeProject()
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        try await index.setProjectName(ref, to: "alpha")
        let before = try await index.projectNameState(of: ref)
        try await index.setProjectName(ref, to: "mistake")
        try await index.setProjectName(ref, to: "beta")
        try await index.restoreProjectName(ref, to: before)
        #expect(try await index.projectNameState(of: ref) == before)
        #expect(try await index.snapshot().project(ref)?.project.earlierNames.isEmpty == true)
        await index.stop()
    }

    @Test func aProjectWithTheNameNowWinsOverAnEarlierOne() async throws {
        let tree = try makeProject()
        try "- [ ] g #garden #todo\n".write(to: tree.url.appending(path: "more.md"), atomically: true, encoding: .utf8)
        try FileManager.default.createDirectory(at: tree.url.appending(path: "garden/.git"), withIntermediateDirectories: true)
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        try await index.setProjectName(ref, to: "garden")
        try await index.setProjectName(ref, to: "beta")
        let snapshot = try await index.snapshot()
        #expect(snapshot.tagLinks["garden"] == .matched(RootPath(root: ref.root, path: "garden")))
        await index.stop()
    }

    @Test func forgettingANameStopsItFinding() async throws {
        let tree = try makeProject()
        try "- [ ] b #beta #todo\n".write(to: tree.url.appending(path: "more.md"), atomically: true, encoding: .utf8)
        let index = IndexService(store: try Store(), latency: 0.05)
        let ref = try await tree.ref(index)
        try await index.setProjectName(ref, to: "beta")
        try await index.setProjectName(ref, to: "gamma")
        let before = try await index.projectNameState(of: ref)
        try await index.forgetProjectName(ref, "beta")
        var snapshot = try await index.snapshot()
        #expect(snapshot.project(ref)?.project.earlierNames.isEmpty == true)
        #expect(snapshot.tagLinks["beta"] == .unmatched)
        #expect(TaskList.formerScope("beta", in: snapshot) == nil)
        try await index.restoreProjectName(ref, to: before)
        snapshot = try await index.snapshot()
        #expect(snapshot.tagLinks["beta"] == .matched(ref))
        await index.stop()
    }
}

@Suite struct ProjectNameCheckTests {
    private let reserved: Set<String> = ["all tasks", "today"]
    private let fresh = Project(name: "starter-timer", path: "starter-timer", signals: [.git])
    private let renamed = Project(name: "Feeding Timer", path: "starter-timer", signals: [.git], folderName: "starter-timer", earlierNames: ["Feeder"])
    private let dotfiles = Project(name: "dotfiles", path: "dotfiles", signals: [.git])

    private func check(_ typed: String, _ project: Project) -> ProjectNameCheck {
        ProjectNameCheck(typed, for: project, others: [dotfiles], reserved: reserved)
    }

    @Test func unchangedSaysNothingAndWaits() {
        let result = check("starter-timer", fresh)
        #expect(!result.canRename && !result.warns && result.note.isEmpty)
    }

    @Test func aNewNameSaysWhatLinks() {
        let result = check("Feeding Timer", fresh)
        #expect(result.canRename && !result.warns)
        #expect(result.note == "Tags use #feeding-timer. #starter-timer still links. The folder and files don't change.")
        #expect(check("Timer", renamed).note == "Tags use #timer. #feeding-timer, #starter-timer, #feeder still link. The folder and files don't change.")
    }

    @Test func takingBackAnEarlierNameSaysSo() {
        #expect(check("Feeder", renamed).note.hasPrefix("Takes back an earlier name. Tags use #feeder."))
    }

    @Test func thePanelsNamesAreRefused() {
        let result = check("All Tasks", fresh)
        #expect(!result.canRename && result.warns)
    }

    @Test func anotherProjectsNameIsAllowedWithAWarning() {
        let result = check("Dotfiles", fresh)
        #expect(result.canRename && result.warns)
        #expect(result.note == "dotfiles already has this name, so #dotfiles will ask which project it means.")
    }

    @Test func emptyWaitsAndTheFoldersOwnGoesBack() {
        #expect(!check("  ", fresh).canRename)
        let back = check("starter-timer", renamed)
        #expect(back.canRename && back.note.contains("folder's name"))
    }

    @Test func aVaultTakesNoTags() {
        let vault = Project(name: "notes", path: "notes", signals: [.vault])
        #expect(check("Notes Vault", vault).note == "The folder and files don't change.")
    }

    /// CR-27: the snapshot's finder gives what `deepest` does, for any path.
    @Test func theProjectFinderAgreesWithDeepest() {
        let projects = [RootPath(root: "a", path: ""), RootPath(root: "a", path: "code"),
                        RootPath(root: "a", path: "code/app"), RootPath(root: "a", path: "code/app/themes/fugu"),
                        RootPath(root: "b", path: "site"), RootPath(root: "b", path: "site-old")]
        let finder = IndexSnapshot.ProjectFinder(projects)
        let paths = ["", "x.md", "code", "code/app", "code/app/PLAN.md", "code/apple/x.md", "code/app/themes/fugu/a/b.md",
                     "code/app/themes/x.md", "site", "site/x.md", "site-old/x.md", "sites/x.md", "other/deep/x.md"]
        for root in ["a", "b", "c"] {
            for path in paths {
                let file = RootPath(root: root, path: path)
                #expect(finder.deepest(containing: file) == IndexSnapshot.deepest(projects, containing: file), "\(file)")
            }
        }
    }

}
