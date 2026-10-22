import Testing
@testable import SpaceCommandCore

@Suite struct IgnoreRulesTests {
    @Test func globalListSkipsDotFoldersAndBuildOutput() {
        let rules = IgnoreRules()
        #expect(rules.ignores(".git", isDirectory: true))
        #expect(rules.ignores("app/.obsidian", isDirectory: true))
        #expect(rules.ignores("web/node_modules", isDirectory: true))
        #expect(rules.ignores("pkg/.build", isDirectory: true))
        #expect(!rules.ignores("app/README.md", isDirectory: false))
    }

    @Test func nameWithoutSlashMatchesAtAnyDepth() {
        var rules = IgnoreRules(global: [])
        rules.addGitignore("dist\n*.log\n", base: "")
        #expect(rules.ignores("dist", isDirectory: true))
        #expect(rules.ignores("a/b/dist", isDirectory: true))
        #expect(rules.ignores("a/debug.log", isDirectory: false))
        #expect(!rules.ignores("a/distant", isDirectory: true))
    }

    @Test func slashAnchorsToTheFilesFolder() {
        var rules = IgnoreRules(global: [])
        rules.addGitignore("/build\ndocs/drafts\n", base: "app")
        #expect(rules.ignores("app/build", isDirectory: true))
        #expect(!rules.ignores("app/src/build", isDirectory: true))
        #expect(rules.ignores("app/docs/drafts", isDirectory: true))
        #expect(!rules.ignores("build", isDirectory: true))
        #expect(!rules.ignores("other/build", isDirectory: true))
    }

    @Test func trailingSlashMatchesFoldersOnly() {
        var rules = IgnoreRules(global: [])
        rules.addGitignore("out/\n", base: "")
        #expect(rules.ignores("out", isDirectory: true))
        #expect(!rules.ignores("out", isDirectory: false))
    }

    @Test func lastMatchWinsAndBangReincludes() {
        var rules = IgnoreRules(global: [])
        rules.addGitignore("*.md\n!KEEP.md\n# a comment\n\n", base: "")
        #expect(rules.ignores("notes.md", isDirectory: false))
        #expect(!rules.ignores("KEEP.md", isDirectory: false))
        rules.addGitignore("KEEP.md\n", base: "sub")
        #expect(rules.ignores("sub/KEEP.md", isDirectory: false))
        #expect(!rules.ignores("KEEP.md", isDirectory: false))
    }

    @Test func globalAndRootEntriesCantBeReincluded() {
        var rules = IgnoreRules(root: ["archive"])
        rules.addGitignore("!.github\n!archive\n", base: "")
        #expect(rules.ignores(".github", isDirectory: true))
        #expect(rules.ignores("archive", isDirectory: true))
    }

    @Test func doubleStarCrossesFolders() {
        var rules = IgnoreRules(global: [])
        rules.addGitignore("logs/**/*.txt\n", base: "")
        #expect(rules.ignores("logs/a/b/x.txt", isDirectory: false))
        #expect(rules.ignores("logs/x.txt", isDirectory: false))
        #expect(!rules.ignores("other/logs/x.txt", isDirectory: false))
    }

    @Test func anywhereChecksTheFoldersAbove() {
        var rules = IgnoreRules(global: [])
        rules.addGitignore("vendor\n", base: "")
        #expect(!rules.ignores("vendor/lib/README.md", isDirectory: false))
        #expect(rules.ignoresAnywhere("vendor/lib/README.md", isDirectory: false))
        #expect(IgnoreRules().ignoresAnywhere("app/.git/HEAD", isDirectory: false))
    }

    @Test func aFolderEntryEscapesALeadingBangOrHash() {
        // Leave Out on a project in "!!!projects-to-archive" (BUGS.md).
        let entry = IgnoreRules.entry(forFolder: "!!!archive/old")
        #expect(entry == "\\!!!archive/old/")
        let rules = IgnoreRules(global: [], root: [entry, IgnoreRules.entry(forFolder: "#notes")])
        #expect(rules.ignores("!!!archive/old", isDirectory: true))
        #expect(rules.ignores("#notes", isDirectory: true))
        #expect(IgnoreRules.entry(forFolder: "app") == "app/")
        #expect(IgnoreRules.folder(ofEntry: entry) == "!!!archive/old")
        #expect(IgnoreRules.folder(ofEntry: "app/") == "app")
    }
}
