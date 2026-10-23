import Testing
@testable import SpaceCommandCore

struct CopyMarkerTests {
    @Test func readsEachFieldWithInLast() throws {
        let marker = try #require(CopyMarker.parse("␣⌘ Questions · commander · 2026-10-23 · in w42\n\n1. Is it?\n"))
        #expect(marker == CopyMarker(kind: "Questions", sender: "commander", date: "2026-10-23", scope: "w42"))
        #expect(!marker.isFilingOnly)
    }

    @Test func everyFieldIsOptional() {
        #expect(CopyMarker.parse("␣⌘ Copy · in w42") == CopyMarker(kind: "Copy", scope: "w42"))
        #expect(CopyMarker.parse("␣⌘ Questions") == CopyMarker(kind: "Questions"))
        #expect(CopyMarker.parse("␣⌘ Questions · 2026-10-23") == CopyMarker(kind: "Questions", date: "2026-10-23"))
        #expect(CopyMarker.parse("␣⌘ Questions · agent") == CopyMarker(kind: "Questions", sender: "agent"))
    }

    @Test func aScopeCanBeAPathWithSpaces() throws {
        let marker = try #require(CopyMarker.parse("  ␣⌘ Copy · in ~/projects/sites/my blog/  "))
        #expect(marker.scope == "~/projects/sites/my blog/")
        #expect(CopyMarker.isPath(marker.scope!))
        #expect(CopyMarker.expand(marker.scope!, home: "/Users/b") == "/Users/b/projects/sites/my blog")
        #expect(!CopyMarker.isPath("w42"))
        #expect(CopyMarker.expand("~", home: "/Users/b") == "/Users/b")
    }

    @Test func inOnlyCountsAsTheLastField() {
        #expect(CopyMarker.parse("␣⌘ Questions · in w42 · 2026-10-23") == CopyMarker(kind: "Questions", sender: "in w42", date: "2026-10-23"))
        #expect(CopyMarker.parse("␣⌘ Copy · in ")?.scope == nil)
    }

    @Test func onlyTheFirstLineThatIsntBlank() {
        #expect(CopyMarker.parse("\n\n  \n␣⌘ Copy · in w42\nText")?.scope == "w42")
        #expect(CopyMarker.parse("Text\n␣⌘ Copy · in w42") == nil)
        #expect(CopyMarker.parse("␣⌘Copy") == nil)
        #expect(CopyMarker.parse("␣⌘ ") == nil)
        #expect(CopyMarker.parse("␣⌘ in the menu bar") == nil)
    }

    @Test func aFilingLineGoesAndAQuestionsLineStays() {
        #expect(CopyMarker.removingFilingLine("␣⌘ Copy · in w42\n\nThe text\nmore\n") == "The text\nmore\n")
        #expect(CopyMarker.removingFilingLine("␣⌘ Copy · in w42\r\nThe text") == "The text")
        #expect(CopyMarker.removingFilingLine("␣⌘ Copy · in w42") == "")
        #expect(CopyMarker.removingFilingLine("␣⌘ Copy · in w42\n  \n") == "")
        let questions = "␣⌘ Questions · in w42\n1. Is it?\n2. Or?\n"
        #expect(CopyMarker.removingFilingLine(questions) == questions)
        #expect(CopyMarker.removingFilingLine("Plain text") == "Plain text")
    }
}
