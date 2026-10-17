import Testing
@testable import SpaceCommandCore

@Suite struct ConfigEditorTests {
    private func add(_ entries: [String], _ text: String) -> String? {
        try? ConfigEditor.addIgnores(entries, to: text).get()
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
