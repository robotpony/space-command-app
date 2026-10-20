import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct EditorTests {
    func resolver(_ choices: EditorResolver.Choices = .init(codeEditor: .vscode),
                  installed: Set<Editor> = Set(Editor.allCases)) -> EditorResolver {
        EditorResolver(choices: choices, installed: { installed.contains($0) })
    }

    func first(_ path: String, _ markers: Set<String> = [], _ resolver: EditorResolver? = nil) -> EditorResolver.Choice {
        (resolver ?? self.resolver()).resolve(path: path, markers: markers)[0]
    }

    // MARK: Resolution order

    @Test func projectOverrideWinsOverEverything() {
        let r = resolver(.init(projectOverride: .nova, rootEditor: .zed, codeEditor: .vscode))
        #expect(first("notes/a.md", [".obsidian"], r) == .init(editor: .nova, reason: .projectOverride))
    }

    @Test func rootConfigBeatsVaultAndMarkers() {
        let r = resolver(.init(rootEditor: .zed, codeEditor: .vscode))
        #expect(first("a.swift", ["Package.swift"], r) == .init(editor: .zed, reason: .rootConfig))
    }

    @Test func vaultMarkdownOpensInObsidianButOtherFilesFallThrough() {
        #expect(first("notes/a.md", [".obsidian"]) == .init(editor: .obsidian, reason: .vault))
        #expect(first("notes/a.txt", [".obsidian"]) == .init(editor: .vscode, reason: .codeEditor))
    }

    @Test func vaultSwitchOff() {
        let r = resolver(.init(vaultMarkdownInObsidian: false, codeEditor: .vscode))
        #expect(first("notes/a.md", [".obsidian"], r).editor == .vscode)
    }

    @Test func appleProjectSourceOpensInXcodeButMarkdownDoesNot() {
        #expect(first("Sources/a.swift", ["App.xcodeproj"]) == .init(editor: .xcode, reason: .appleProject(marker: "App.xcodeproj")))
        #expect(first("README.md", ["Package.swift"]) == .init(editor: .vscode, reason: .codeEditor))
    }

    @Test(arguments: ["a.swift", "b.m", "c.h", "d.c", "e.cpp", "f.metal", "G.SWIFT"])
    func appleSourceOpensInXcode(path: String) {
        #expect(first(path, ["Package.swift"]).editor == .xcode)
    }

    @Test(arguments: ["tools/deploy.sh", "project.yml", "Package.resolved", "config.toml", "data.json", "Makefile"])
    func otherFilesInAnAppleProjectGoToTheCodeEditor(path: String) {
        #expect(first(path, ["App.xcodeproj"]) == .init(editor: .vscode, reason: .codeEditor))
    }

    @Test func vscodeMarkerUsesThePickedFork() {
        let r = resolver(.init(codeEditor: .cursor))
        #expect(first("a.ts", [".vscode"], r) == .init(editor: .cursor, reason: .marker(".vscode")))
        let zed = resolver(.init(codeEditor: .zed))
        #expect(first("a.ts", [".vscode"], zed) == .init(editor: .vscode, reason: .marker(".vscode")))
    }

    @Test func ideaMarkerPointsToJetBrains() {
        #expect(first("a.kt", [".idea"]) == .init(editor: .jetbrains, reason: .marker(".idea")))
    }

    @Test func markdownEditorCoversMarkdownOutsideVaults() {
        let r = resolver(.init(codeEditor: .vscode, markdownEditor: .iaWriter))
        #expect(first("README.md", [], r) == .init(editor: .iaWriter, reason: .markdownEditor))
        #expect(first("main.go", [], r) == .init(editor: .vscode, reason: .codeEditor))
    }

    @Test func uninstalledEditorsAreSkippedAndTheSystemDefaultEndsTheList() {
        let r = resolver(.init(codeEditor: .zed), installed: [.obsidian])
        #expect(r.resolve(path: "a.swift", markers: ["Package.swift"]) == [.init(editor: nil, reason: .systemDefault)])
        let chain = resolver().resolve(path: "notes/a.md", markers: [".obsidian"]).map(\.editor)
        #expect(chain == [.obsidian, .vscode, nil])
    }

    @Test func noCodeEditorMeansSystemDefault() {
        #expect(first("a.py", [], resolver(.init())) == .init(editor: nil, reason: .systemDefault))
    }

    // MARK: Launches

    @Test func vscodeURLKeepsSlashesAndEncodesSpaces() {
        let launches = Editor.vscode.launches(path: "/Users/me/My Notes/a.md", line: 42)
        #expect(launches == [.url(URL(string: "vscode://file/Users/me/My%20Notes/a.md:42:1")!), .app])
    }

    @Test func cliEditorsNeedTheCLIAndALine() {
        let found: (String) -> Bool = { $0 == "zed" || $0 == "codium" }
        #expect(Editor.zed.launches(path: "/p/a.rs", line: 3, cliAvailable: found) == [.cli("zed", ["/p/a.rs:3:1"]), .app])
        #expect(Editor.vscodium.launches(path: "/p/a.rs", line: 3, cliAvailable: found) == [.cli("codium", ["-g", "/p/a.rs:3:1"]), .app])
        #expect(Editor.windsurf.launches(path: "/p/a.rs", line: 3, cliAvailable: found) == [.app])
        #expect(Editor.zed.launches(path: "/p/a.rs", line: nil, cliAvailable: found) == [.app])
        #expect(Editor.zed.launches(path: "/p/a.rs", line: 3, cliAvailable: found, sandboxed: true) == [.app])
    }

    @Test func xcodeUsesXedOutsideTheSandbox() {
        #expect(Editor.xcode.launches(path: "/p/a.swift", line: 7) == [.cli("/usr/bin/xed", ["-l", "7", "/p/a.swift"]), .app])
        #expect(Editor.xcode.launches(path: "/p/a.swift", line: 7, sandboxed: true) == [.app])
    }

    @Test func queryStyleURLs() throws {
        // The file URL is a query value, so its own %20 is encoded again.
        let bbedit = try #require(Editor.bbedit.launches(path: "/p/a b.md", line: 2).first)
        #expect(bbedit == .url(URL(string: "x-bbedit://open?url=file:///p/a%2520b.md&line=2&column=1")!))
        let nova = try #require(Editor.nova.launches(path: "/p/a.md", line: 2).first)
        #expect(nova == .url(URL(string: "nova://open?path=/p/a.md&line=2:1")!))
        #expect(Editor.obsidian.launches(path: "/v/a b.md", line: 9) == [.url(URL(string: "obsidian://open?path=/v/a%20b.md")!), .app])
    }

    @Test func iaWriterOpensAsAnApp() {
        #expect(Editor.iaWriter.launches(path: "/p/a.md", line: 4) == [.app])
    }

    // MARK: Config

    @Test func rootConfigEditor() {
        #expect(RootConfig(toml: #"editor = "zed""#).editor == .zed)
        let bad = RootConfig(toml: #"editor = "emacs""#)
        #expect(bad.editor == nil)
        #expect(bad.problems.count == 1)
        #expect(bad.problems.first?.hasPrefix(#"editor "emacs" isn't one of vscode"#) == true)
    }
}
