import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct ObsidianLinkTests {
    @Test func aRevealIsReadBackWithItsPlusesKept() throws {
        let url = try #require(URL(string: "spacecommand://reveal?path=%2FUsers%2Fme%2Fvault%2FC%2B%2B%20notes.md&line=12&text=Fix%20a%20%2B%20b&heading=Bugs"))
        #expect(ObsidianLink.reveal(url) == ObsidianLink.Reveal(path: "/Users/me/vault/C++ notes.md", line: 12,
                                                                text: "Fix a + b", heading: "Bugs"))
        // Only path is required; a literal + is never a space.
        let bare = try #require(URL(string: "spacecommand://reveal?path=/a/b+c.md"))
        #expect(ObsidianLink.reveal(bare) == ObsidianLink.Reveal(path: "/a/b+c.md"))
        #expect(ObsidianLink.reveal(try #require(URL(string: "spacecommand://reveal?line=3"))) == nil)
        #expect(ObsidianLink.reveal(try #require(URL(string: "spacecommand://other?path=/a"))) == nil)
    }

    /// Only a plugin that knows `obsidian://space-command` gets it: any
    /// `space-command`, or `warped-todo` from 0.60.0 (BUGS.md, 0.76.1).
    @Test func whichPluginsOpenAtALine() {
        #expect(ObsidianLink.pluginOpensLines(id: "space-command", version: "1.0.0"))
        #expect(ObsidianLink.pluginOpensLines(id: "space-command", version: "0.1.0"))
        #expect(ObsidianLink.pluginOpensLines(id: "warped-todo", version: "0.60.0"))
        #expect(ObsidianLink.pluginOpensLines(id: "warped-todo", version: "0.61.2"))
        #expect(ObsidianLink.pluginOpensLines(id: "warped-todo", version: "1.0"))
        #expect(!ObsidianLink.pluginOpensLines(id: "warped-todo", version: "0.59.1"))
        #expect(!ObsidianLink.pluginOpensLines(id: "warped-todo", version: "0.6.9"))
        #expect(!ObsidianLink.pluginOpensLines(id: "other", version: "9.0.0"))
    }

    @Test func theOpenURLEncodesAsEncodeURIComponent() {
        let url = ObsidianLink.open(vault: "My Vault", path: "/Users/me/My Vault/Notes/C++ & more.md", line: 4, text: "Fix a + b", heading: nil)
        #expect(url.absoluteString == "obsidian://space-command?vault=My%20Vault&path=%2FUsers%2Fme%2FMy%20Vault%2FNotes%2FC%2B%2B%20%26%20more.md&line=4&text=Fix%20a%20%2B%20b")
    }

    @Test func landing() {
        let lines = [ObsidianLink.Candidate(line: 3, text: "Ship it", heading: "A"),
                     ObsidianLink.Candidate(line: 9, text: "Ship it", heading: "B"),
                     ObsidianLink.Candidate(line: 15, text: "Ship it", heading: "B"),
                     ObsidianLink.Candidate(line: 20, text: "Other", heading: "B")]
        func land(_ line: Int?, _ text: String?, _ heading: String? = nil) -> Int? {
            ObsidianLink.land(on: lines, line: line, text: text, heading: heading, lineCount: 30)
        }
        #expect(land(9, "Ship it") == 9)              // the given line matches
        #expect(land(10, "Ship it") == 9)             // nearest
        #expect(land(6, "Ship it") == 3)              // 3 and 9 tie at 3 away: the earlier
        #expect(land(6, "Ship it", "B") == 9)         // …unless the heading picks
        #expect(land(nil, "Ship it", "B") == 9)       // no line: by heading, then earlier
        #expect(land(12, "Gone") == 12)               // no match: the given line
        #expect(land(99, "Gone") == 30)               // kept within the file
        #expect(land(nil, "Gone") == nil)
        #expect(land(7, nil) == 7)
    }
}
