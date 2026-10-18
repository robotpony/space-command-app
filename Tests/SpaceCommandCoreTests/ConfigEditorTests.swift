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

    @Test func removingFromSeveralLinesTakesTheEntrysLine() {
        let text = "ignore = [\n  \"drafts/\", # old work\n  \"tests/\",\n  \"a\", \"b\",\n]\n"
        #expect(remove(["tests/"], text) == "ignore = [\n  \"drafts/\", # old work\n  \"a\", \"b\",\n]\n")
        #expect(remove(["a"], text) == "ignore = [\n  \"drafts/\", # old work\n  \"tests/\",\n  \"b\",\n]\n")
        #expect(RootConfig(toml: remove(["drafts/", "b"], text) ?? "").ignore == ["tests/", "a"])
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
        #expect(ConfigEditor.newFile("follow", ["a/"]) == "follow = [\"a/\"]\n")
    }

    @Test func gitmodulesGiveEachPath() {
        let text = "[submodule \"themes/fugu\"]\n\tpath = themes/fugu\n\turl = git@github.com:me/fugu.git\n[submodule \"x\"]\n\tpath = \"vendor/x\"\n"
        #expect(GitModules.paths(in: text) == ["themes/fugu", "vendor/x"])
    }

    @Test func aNewFileHoldsJustTheIgnores() {
        #expect(ConfigEditor.newFile(ignoring: ["tests/", "Fixtures/"]) == "ignore = [\"tests/\", \"Fixtures/\"]\n")
        #expect(RootConfig(toml: ConfigEditor.newFile(ignoring: ["tests/"])).ignore == ["tests/"])
    }

    @Test func oneLineArraysGrowInPlace() {
        #expect(add(["tests/"], "# Mine\nignore = [\"drafts/\"] # keep\neditor = \"zed\"\n")
            == "# Mine\nignore = [\"drafts/\", \"tests/\"] # keep\neditor = \"zed\"\n")
        #expect(add(["tests/"], "ignore = []\n") == "ignore = [\"tests/\"]\n")
    }

    @Test func multiLineArraysGetALinePerEntry() {
        let text = "ignore = [\n  \"drafts/\",\n  \"old\"\n]\n"
        #expect(add(["tests/"], text) == "ignore = [\n  \"drafts/\",\n  \"old\",\n  \"tests/\",\n]\n")
        #expect(RootConfig(toml: add(["tests/"], text) ?? "").ignore == ["drafts/", "old", "tests/"])
    }

    @Test func aMissingKeyGoesAboveTheFirstTable() {
        #expect(add(["tests/"], "editor = \"zed\"\n\n[[tasks]]\nglob = \"x\"\n")
            == "editor = \"zed\"\n\nignore = [\"tests/\"]\n\n[[tasks]]\nglob = \"x\"\n")
        #expect(add(["tests/"], "editor = \"zed\"") == "editor = \"zed\"\nignore = [\"tests/\"]\n")
    }

    @Test func entriesAlreadyThereChangeNothing() {
        #expect(add(["tests/"], "ignore = [\"tests/\"]\n") == nil)
    }
}
