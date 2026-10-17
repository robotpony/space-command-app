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

    @Test func aRepoOrSiteInsideAProjectIsOnlySuggested() {
        let folders = [
            folder("sites/w42", [".git", "hugo.toml"]),
            folder("sites/w42/themes/w42", [".git"]),
            folder("sites/w42/themes/kept", [".git"]),
            folder("sites/w42/docs", ["hugo.toml"]),
        ]
        let detected = ProjectDetector.detect(folders: folders, promoted: ["sites/w42/themes/kept"], rootName: "projects")
        #expect(detected.projects.map(\.path) == ["sites/w42", "sites/w42/themes/kept"])
        #expect(detected.nested == ["sites/w42/themes/w42": "sites/w42", "sites/w42/docs": "sites/w42"])

        let suggestions = ProjectDetector.suggestions(root: "r", folders: folders, files: [],
                                                      projects: detected.projects.map { RootPath(root: "r", path: $0.path) },
                                                      nested: detected.nested)
        #expect(suggestions.map(\.folder.path) == ["sites/w42/docs", "sites/w42/themes/w42"])
        #expect(suggestions.map(\.reasons) == [[.nested(inside: "sites/w42")], [.nested(inside: "sites/w42")]])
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
                                         remote: "git@example.com:me/app.git"))
    }

    @Test func gitFileFollowsItsGitdir() throws {
        let tree = try TempTree()
        try tree.gitRepo("real", committed: Date(timeIntervalSince1970: 1_700_000_000))
        try tree.write("worktree/.git", "gitdir: ../real/.git\n")
        #expect(GitReader.facts(project: tree.url.appending(path: "worktree")).branch == "main")
    }
}
