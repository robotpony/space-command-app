import Foundation
import SpaceCommandCore
import Testing
@testable import SpaceCommandIndex

@Suite struct HugoThemesTests {
    private func emptyFolder(_ path: String, in tree: TempTree) throws {
        try FileManager.default.createDirectory(at: tree.url.appending(path: path), withIntermediateDirectories: true)
    }

    private func repo(_ tree: TempTree) throws {
        try emptyFolder(".git", in: tree)
    }

    @Test func anEmptySubmoduleNamesTheCommand() throws {
        let tree = try TempTree()
        try repo(tree)
        try tree.write("hugo.toml", "theme = \"fugu\"\n")
        try tree.write(".gitmodules", "[submodule \"themes/fugu\"]\n\tpath = themes/fugu\n\turl = x\n")
        try emptyFolder("themes/fugu", in: tree)
        let hint = HugoThemes.hint(site: tree.url)
        #expect(hint?.line == "Theme “fugu” isn’t checked out")
        #expect(hint?.command == "git submodule update --init")
        #expect(hint?.text.hasPrefix("`themes/fugu` is empty.") == true)
    }

    @Test func anEmptyFolderThatIsntASubmoduleOnlySaysSo() throws {
        let tree = try TempTree()
        try repo(tree)
        try tree.write("config/_default/hugo.toml", "theme = [\"fugu\", \"blowfish\"]\n")
        try emptyFolder("themes/fugu", in: tree)
        try tree.write("themes/blowfish/theme.toml", "name = \"b\"\n")
        let hint = HugoThemes.hint(site: tree.url)
        #expect(hint == .init(line: "Theme “fugu” has an empty folder", text: "`themes/fugu` is empty."))
    }

    @Test func aModuleReplacementCounts() throws {
        let tree = try TempTree()
        try repo(tree)
        try tree.write("config/_default/hugo.toml", "theme = [\"fugu\"]\n[module]\n  replacements = \"github.com/a/hugo-warped -> hugo-warped\"\n")
        try tree.write(".gitmodules", "[submodule \"w\"]\n\tpath = themes/hugo-warped\n")
        try tree.write("themes/fugu/theme.toml", "name = \"f\"\n")
        try emptyFolder("themes/hugo-warped", in: tree)
        #expect(HugoThemes.hint(site: tree.url)?.line == "Theme “hugo-warped” isn’t checked out")
    }

    @Test func aSiteInsideARepoFindsItsSubmodule() throws {
        let tree = try TempTree()
        try repo(tree)
        try tree.write(".gitmodules", "[submodule \"t\"]\n\tpath = docs/themes/fugu\n")
        try tree.write("docs/hugo.yaml", "theme: fugu\nthemesDir: themes\n")
        try emptyFolder("docs/themes/fugu", in: tree)
        let hint = HugoThemes.hint(site: tree.url.appending(path: "docs"))
        #expect(hint?.command == "git submodule update --init")
    }

    @Test func nothingToSayOtherwise() throws {
        let tree = try TempTree()
        try tree.write("hugo.toml", "title = \"No theme\"\n")
        #expect(HugoThemes.hint(site: tree.url) == nil)
        // A missing folder isn't an empty one: Hugo says so itself.
        try tree.write("hugo.toml", "theme = \"gone\"\n")
        #expect(HugoThemes.hint(site: tree.url) == nil)
        try tree.write("themes/gone/theme.toml", "name = \"g\"\n")
        #expect(HugoThemes.hint(site: tree.url) == nil)
    }
}
