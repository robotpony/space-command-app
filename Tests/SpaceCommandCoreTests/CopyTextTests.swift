import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct CopyTextTests {
    @Test func anItemLosesItsTags() {
        #expect(CopyText.untagged("Fix the sparkline caption #todo #p1") == "Fix the sparkline caption")
        #expect(CopyText.untagged("#todo Ship it #focus") == "Ship it")
        #expect(CopyText.untagged("Read the brief (#todo find link) today") == "Read the brief (find link) today")
        #expect(CopyText.untagged("Issue #123 stays, `#todo` too #idea") == "Issue #123 stays, `#todo` too")
    }

    @Test func aGroupIsItsTitleThenBullets() {
        #expect(CopyText.group(title: "Launch #todo #focus", items: ["Typed by hand", "Second step #p2"])
            == "Launch\n\n- Typed by hand\n- Second step")
        #expect(CopyText.group(title: "Empty", items: []) == "Empty")
    }

    @Test func aCopyIsFiledUnderItsScope() {
        let copy = CopyText.filed("Fix it", in: "space-command")
        #expect(copy == "␣⌘ Copy · in space-command\nFix it")
        #expect(CopyMarker.parse(copy)?.scope == "space-command")
        #expect(CopyMarker.removingFilingLine(copy) == "Fix it")
        #expect(CopyText.filed("Fix it", in: nil) == "␣⌘ Copy\nFix it")
        #expect(CopyText.post(title: "Stew", link: "https://example.com/stew/") == "Stew\nhttps://example.com/stew/")
    }
}
