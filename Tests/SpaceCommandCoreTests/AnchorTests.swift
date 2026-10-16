import Testing
@testable import SpaceCommandCore

@Suite struct AnchorTests {
    let original = doc(
        "## Home",
        "",
        "- [ ] Fix the gate #todo",
        "- [ ] Paint the fence #todo",
        "",
        "## Work",
        "",
        "- [ ] Send the report #todo")

    func anchor(_ prefix: String, in text: String) throws -> Anchor {
        try #require(parse(text).first { $0.summary.hasPrefix(prefix) }).anchor
    }

    func locate(_ anchor: Anchor, in text: String) -> LocateResult {
        Locator.locate(anchor, in: parse(text))
    }

    @Test func stateChangesDontChangeTheAnchor() throws {
        let before = try anchor("Fix", in: original)
        let after = try anchor("Fix", in: original.replacing("- [ ] Fix the gate #todo", with: "- [x] Fix the gate #todone #p1 #focus"))
        #expect(before == after)
        #expect(before.text == "Fix the gate")
        #expect(before.heading == "Home")
    }

    @Test func linesAddedElsewhere() throws {
        let gate = try anchor("Fix", in: original)
        let changed = "# Chores\n\nIntro.\n\n" + original
        guard case .found(let item) = locate(gate, in: changed) else { Issue.record(); return }
        #expect(item.lineNumber == 7)
    }

    @Test func movedToAnotherSection() throws {
        let report = try anchor("Send", in: original)
        let moved = doc("## Home", "", "- [ ] Send the report #todo", "", "## Work", "", "- [ ] Other #todo")
        guard case .found(let item) = locate(report, in: moved) else { Issue.record(); return }
        #expect(item.section == "Home")
    }

    @Test func rewordedInPlace() throws {
        let fence = try anchor("Paint", in: original)
        let reworded = original.replacing("Paint the fence", with: "Paint the fence white")
        guard case .found(let item) = locate(fence, in: reworded) else { Issue.record(); return }
        #expect(item.summary == "Paint the fence white #todo")
    }

    @Test func neighboursBreakTies() throws {
        let text = doc("- [ ] a #todo", "- [ ] same #todo", "- [ ] b #todo", "", "- [ ] c #todo", "- [ ] same #todo", "- [ ] d #todo")
        let second = try #require(parse(text).last { $0.summary.hasPrefix("same") }).anchor
        guard case .found(let item) = locate(second, in: text) else { Issue.record(); return }
        #expect(item.lineNumber == 6)
    }

    @Test func tiedIsAmbiguous() throws {
        let text = doc("- [ ] same #todo", "- [ ] same #todo")
        let first = try anchor("same", in: doc("- [ ] same #todo"))
        #expect(locate(first, in: text) == .ambiguous([Candidate(line: 0, section: nil), Candidate(line: 1, section: nil)]))
    }

    @Test func goneIsMissing() throws {
        let gate = try anchor("Fix", in: original)
        let text = doc("## Elsewhere", "", "- [ ] Unrelated #todo", "- [ ] Another #todo")
        #expect(locate(gate, in: text) == .missing)
    }

    @Test func hashIsStable() {
        // Stored in the index, so it must never change between runs or builds.
        #expect(StableHash.fnv1a("") == 0xcbf29ce484222325)
        #expect(StableHash.fnv1a("a") == 0xaf63dc4c8601ec8c)
    }
}
