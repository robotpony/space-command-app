import Testing
@testable import SpaceCommandCore

@Suite struct ConfigEditorTests {
    private func add(_ entries: [String], _ text: String) -> String? {
        try? ConfigEditor.addIgnores(entries, to: text).get()
    }

    private func remove(_ entries: [String], _ text: String) -> String? {
        try? ConfigEditor.removeIgnores(entries, from: text).get()
    }

    @Test func removingFromOneLineKeepsTheRest() {
        #expect(remove(["tests/"], "# Mine\nignore = [\"drafts/\", \"tests/\"] # keep\neditor = \"zed\"\n")
            == "# Mine\nignore = [\"drafts/\"] # keep\neditor = \"zed\"\n")
        #expect(remove(["tests/"], "ignore = [\"tests/\"]\n") == "ignore = []\n")
    }

    @Test func addingAfterACommentedEntryKeepsTheArrayValid() {
        // The comma goes on the last real entry, before its comment (review 2026-12-08).
        let text = "ignore = [\n  \"a\" # mine\n  # \"b\"\n]\n"
        let added = add(["c/"], text)
        #expect(added == "ignore = [\n  \"a\", # mine\n  # \"b\"\n  \"c/\",\n]\n")
        #expect(RootConfig(toml: added ?? "").ignore == ["a", "c/"])
    }

    @Test func removingFromSeveralLinesTakesTheEntrysLine() {
        let text = "ignore = [\n  \"drafts/\", # old work\n  \"tests/\",\n  \"a\", \"b\",\n]\n"
        #expect(remove(["tests/"], text) == "ignore = [\n  \"drafts/\", # old work\n  \"a\", \"b\",\n]\n")
        #expect(remove(["a"], text) == "ignore = [\n  \"drafts/\", # old work\n  \"tests/\",\n  \"b\",\n]\n")
        #expect(RootConfig(toml: remove(["drafts/", "b"], text) ?? "").ignore == ["tests/", "a"])
    }

    @Test func replacingEditsAnEntryWhereItStands() {
        // Settings › Folders: an ignore edited in place keeps its place.
        func replace(_ old: String, _ new: String, _ text: String) -> String? {
            try? ConfigEditor.replace(old, with: new, in: "ignore", text: text).get()
        }
        #expect(replace("tests/", "test*/", "ignore = [\"drafts/\", \"tests/\", \"x\"] # keep\n")
            == "ignore = [\"drafts/\", \"test*/\", \"x\"] # keep\n")
        let text = "ignore = [\n  \"drafts/\", # old work\n  \"tests/\",\n]\n"
        #expect(replace("drafts/", "notes/", text) == "ignore = [\n  \"notes/\", # old work\n  \"tests/\",\n]\n")
        // Already there: the old one just goes.
        #expect(RootConfig(toml: replace("drafts/", "tests/", text) ?? "").ignore == ["tests/"])
        #expect(replace("nope/", "x/", text) == nil)
        #expect(replace("tests/", "tests/", text) == nil)
    }

    @Test func removingWhatIsntThereChangesNothing() {
        #expect(remove(["nope/"], "ignore = [\"tests/\"]\n") == nil)
        #expect(remove(["tests/"], "editor = \"zed\"\n") == nil)
    }

    @Test func followIsEditedBesideIgnore() throws {
        let text = "ignore = [\"old/\"]\n\n[[tasks]]\nglob = \"*.md\"\n"
        let added = try ConfigEditor.add(["shared/"], to: "follow", in: text).get()
        #expect(RootConfig(toml: added).follow == ["shared/"])
        #expect(RootConfig(toml: added).ignore == ["old/"])
        let removed = try ConfigEditor.remove(["shared/"], from: "follow", in: added).get()
        #expect(RootConfig(toml: removed).follow.isEmpty)
        #expect(ConfigEditor.newFile("follow", ["a/"]) == "follow = [\n  \"a/\",\n]\n")
    }

    @Test func gitmodulesGiveEachPath() {
        let text = "[submodule \"themes/fugu\"]\n\tpath = themes/fugu\n\turl = git@github.com:me/fugu.git\n[submodule \"x\"]\n\tpath = \"vendor/x\"\n"
        #expect(GitModules.paths(in: text) == ["themes/fugu", "vendor/x"])
    }

    @Test func aNewFileHoldsJustTheIgnores() {
        // An entry a line, to read and edit easily (BUGS.md, one long ignore line).
        #expect(ConfigEditor.newFile(ignoring: ["tests/", "Fixtures/"]) == "ignore = [\n  \"tests/\",\n  \"Fixtures/\",\n]\n")
        #expect(RootConfig(toml: ConfigEditor.newFile(ignoring: ["tests/"])).ignore == ["tests/"])
    }

    @Test func oneLineArraysBecomeALinePerEntry() {
        // Each entry as written, and the comment moves up to the array's first line.
        #expect(add(["tests/"], "# Mine\nignore = [\"drafts/\", 'raw'] # keep\neditor = \"zed\"\n")
            == "# Mine\nignore = [ # keep\n  \"drafts/\",\n  'raw',\n  \"tests/\",\n]\neditor = \"zed\"\n")
        #expect(add(["tests/"], "ignore = []\n") == "ignore = [\n  \"tests/\",\n]\n")
        #expect(RootConfig(toml: add(["tests/"], "ignore = [\"a\", \"b\"] # keep\n") ?? "").ignore == ["a", "b", "tests/"])
    }

    @Test func multiLineArraysGetALinePerEntry() {
        let text = "ignore = [\n  \"drafts/\",\n  \"old\"\n]\n"
        #expect(add(["tests/"], text) == "ignore = [\n  \"drafts/\",\n  \"old\",\n  \"tests/\",\n]\n")
        #expect(RootConfig(toml: add(["tests/"], text) ?? "").ignore == ["drafts/", "old", "tests/"])
    }

    @Test func aMissingKeyGoesAboveTheFirstTable() {
        #expect(add(["tests/"], "editor = \"zed\"\n\n[[tasks]]\nglob = \"x\"\n")
            == "editor = \"zed\"\n\nignore = [\n  \"tests/\",\n]\n\n[[tasks]]\nglob = \"x\"\n")
        #expect(add(["tests/"], "editor = \"zed\"") == "editor = \"zed\"\nignore = [\n  \"tests/\",\n]\n")
    }

    @Test func entriesAlreadyThereChangeNothing() {
        #expect(add(["tests/"], "ignore = [\"tests/\"]\n") == nil)
    }
}

/// Settings › Tasks › Your formats: `[[tasks]]` tables added, removed and
/// fixed, with the rest of the file as written.
@Suite struct TaskFormatEditTests {
    let file = doc(
        "# Our formats",
        "ignore = [\"build/\"]",
        "",
        "[[tasks]]",
        "glob = \"notes/*.txt\"   # inbox",
        "shape = \"checkbox-list\"",
        "",
        "[[tasks]]",
        "glob = \"*.todo\"",
        "shape = \"checklist\"",
        "kind = \"bug\"")

    @Test func entriesKeepTheirLinesAndProblems() {
        let entries = RootConfig(toml: file).taskEntries
        #expect(entries.map(\.line) == [3, 7])
        #expect(entries[0].problem == nil && entries[0].format != nil)
        #expect(entries[1].problem == "unknown shape \"checklist\"")
        #expect(entries[1].needsShape)
        #expect(entries[1].problemLine == 9)
    }

    @Test func addingAppendsATable() throws {
        let added = try ConfigEditor.addTask(glob: "logs/*.md", shape: .taggedLines, kind: .idea, to: file).get()
        #expect(added == file + doc("", "[[tasks]]", "glob = \"logs/*.md\"", "shape = \"tagged-lines\"", "kind = \"idea\""))
        #expect(ConfigEditor.newFile(glob: "a.txt", shape: .plan, kind: .todo)
            == doc("[[tasks]]", "glob = \"a.txt\"", "shape = \"plan\"", "kind = \"todo\""))
    }

    @Test func removingTakesOnlyThatTable() throws {
        let first = try ConfigEditor.removeTask(at: 3, glob: "notes/*.txt", from: file).get()
        #expect(first == doc("# Our formats", "ignore = [\"build/\"]", "", "[[tasks]]", "glob = \"*.todo\"",
                             "shape = \"checklist\"", "kind = \"bug\""))
        let last = try ConfigEditor.removeTask(at: 7, glob: "*.todo", from: file).get()
        #expect(last == doc("# Our formats", "ignore = [\"build/\"]", "", "[[tasks]]", "glob = \"notes/*.txt\"   # inbox",
                            "shape = \"checkbox-list\""))
        // A file changed since: nothing.
        #expect((try? ConfigEditor.removeTask(at: 7, glob: "other", from: file).get()) == nil)
    }

    @Test func readAsRewritesOnlyTheShapeLine() throws {
        let fixed = try ConfigEditor.setShape(.headerReport, forTaskAt: 7, glob: "*.todo", in: file).get()
        #expect(fixed == file.replacingOccurrences(of: "shape = \"checklist\"", with: "shape = \"header-report\""))
        let missing = doc("[[tasks]]", "glob = \"*.todo\"", "kind = \"bug\"")
        #expect(try ConfigEditor.setShape(.checkboxList, forTaskAt: 0, glob: "*.todo", in: missing).get()
            == doc("[[tasks]]", "glob = \"*.todo\"", "shape = \"checkbox-list\"", "kind = \"bug\""))
    }
}
