import Testing
@testable import SpaceCommandCore

struct TriageTests {
    @Test func aTriageCopyHasItsTitleItemsReasonsAndRecommendations() throws {
        let text = """
        ␣⌘ Triage · commander · 2026-10-29 · in space-command
        # Beta requests
        1. Settings search finds a pane's notes (three people missed Squash; recommended: plan)
        2. Drag a task between projects (asked once; Move covers it; Recommended: later)
        3. Colour themes beyond light and dark (no one asked)
        4. A widget (for Today (the tab)) #p2
        """
        let list = try #require(TriageList.parse(text))
        #expect(list.marker.sender == "commander")
        #expect(list.marker.scope == "space-command")
        #expect(list.title == "Beta requests")
        #expect(list.items.map(\.number) == [1, 2, 3, 4])
        #expect(list.items[0].text == "Settings search finds a pane's notes")
        #expect(list.items[0].reason == "three people missed Squash")
        #expect(list.items[0].recommended == .plan)
        #expect(list.items[1].reason == "asked once; Move covers it")
        #expect(list.items[1].recommended == .later)
        #expect(list.items[2].recommended == nil)
        #expect(list.items[2].reason == "no one asked")
        // Not ending in a bracket, it's all text.
        #expect(list.items[3].text == "A widget (for Today (the tab)) #p2")
        #expect(list.summary([0: .plan, 2: .drop]) == "1. Plan\n3. Drop")
    }

    @Test func onlyTheTriageMarkerMakesAList() {
        #expect(TriageList.parse("␣⌘ Questions\n1. Is it?\n") == nil)
        #expect(TriageList.parse("1. Plain\n2. List\n") == nil)
        #expect(TriageList.parse("␣⌘ Triage\n# Nothing numbered\n") == nil)
        // A wrapped line carries its item on.
        let list = TriageList.parse("␣⌘ Triage\n1. A long item\n   that wraps (why; recommended: drop)\n")
        #expect(list?.items.first?.text == "A long item that wraps")
        #expect(list?.items.first?.recommended == .drop)
    }

    @Test func aRecordIsWrittenReadAndReplaced() {
        let line = "- Open the terminal from the header #app"
        let planned = TriageRecord.writing(.planned("Phase 25"), on: line)
        #expect(planned == "- Open the terminal from the header #app → Phase 25")
        #expect(TriageRecord.read(planned) == .planned("Phase 25"))
        let later = TriageRecord.writing(.later, on: planned)
        #expect(later == "- Open the terminal from the header #app → Future")
        #expect(TriageRecord.read(later) == .later)
        let dropped = TriageRecord.writing(.dropped, on: later)
        #expect(dropped == "- ~~Open the terminal from the header~~ #app")
        #expect(TriageRecord.read(dropped) == .dropped)
        #expect(TriageRecord.writing(nil, on: dropped) == line)
        #expect(TriageRecord.read(line) == nil)
    }

    @Test func aTriageHeadingsLinesAreItemsDecidedOnceSorted() {
        let tag = "#" + "triage"
        let items = parse("""
        ## Requests from the beta \(tag)

        - Settings search → Phase 25
        - Drag between projects
        - ~~Colour themes~~
        - Widget → Future
        """)
        let lines = items.filter { $0.source == .sectionChild }
        #expect(lines.count == 4)
        #expect(lines.allSatisfy { $0.kind == .triage })
        #expect(lines.map(\.status) == [.done, .open, .done, .done])
        // A record on any other line is only words.
        #expect(parse("- [ ] Ship it → Future #" + "todo").first?.status == .open)
    }

    @Test func aTriageLinesRecordGoesOnThroughTheMutator() throws {
        let tag = "#" + "triage"
        let text = "## Requests \(tag)\n\n- Drag between projects\n"
        let item = try #require(parse(text).first { $0.source == .sectionChild })
        let edit = try Mutator.apply(.setTriage(.planned("Phase 3")), to: item.anchor, in: text).get()
        #expect(edit.text == "## Requests \(tag)\n\n- Drag between projects → Phase 3\n")
    }

    @Test func planMakesTheListsPhaseAfterTheLastThenJoinsIt() {
        let text = """
        # Plan

        ## Phase 1 · Design

        - [x] Mocks

        ## Phase 24 · Next features

        - [ ] Triage lists

        ## Future

        - [ ] Someday
        """
        let first = TriagePlan.plan("Settings search", title: "Beta requests", in: text)
        #expect(first.phase == "Phase 25 · Beta requests")
        #expect(first.text == """
        # Plan

        ## Phase 1 · Design

        - [x] Mocks

        ## Phase 24 · Next features

        - [ ] Triage lists

        ## Phase 25 · Beta requests

        - [ ] Settings search

        ## Future

        - [ ] Someday
        """)
        let second = TriagePlan.plan("Terminal", title: "Beta requests", in: first.text)
        #expect(second.phase == "Phase 25 · Beta requests")
        #expect(second.text.contains("- [ ] Settings search\n- [ ] Terminal\n\n## Future"))
        #expect(TriagePlan.record(second.phase) == "Phase 25")
        // Taken out again, the empty phase goes with its last line.
        let back = TriagePlan.removing("Terminal", phase: second.phase, in: second.text)
        #expect(back == first.text)
        #expect(TriagePlan.removing("Settings search", phase: first.phase, in: first.text) == text)
    }

    @Test func laterGoesUnderFutureMadeWhenMissing() {
        #expect(TriagePlan.later("Widget", in: "# Plan\n\n## Future\n\n- [ ] Someday\n")
                == "# Plan\n\n## Future\n\n- [ ] Someday\n- [ ] Widget\n")
        #expect(TriagePlan.later("Widget", in: "# Plan\n\n## Phase 1\n\n- [ ] One\n")
                == "# Plan\n\n## Phase 1\n\n- [ ] One\n\n## Future\n\n- [ ] Widget\n")
        // A plan with no phases starts at Phase 1, before Future.
        let planned = TriagePlan.plan("Widget", title: nil, in: "# Plan\n\n## Future\n\n- [ ] Someday\n")
        #expect(planned.phase == "Phase 1")
        #expect(planned.text == "# Plan\n\n## Phase 1\n\n- [ ] Widget\n\n## Future\n\n- [ ] Someday\n")
    }
}

extension TriageTests {
    @Test func aTriageFileTakesItsBulletsAndBoxes() {
        let tag = "#" + "triage"
        for header in ["# Requests \(tag)\n", "# Requests\n\n\(tag)\n"] {
            let items = parse(header + """

            Some prose, not an item.

            - Settings search
              - a note on it, not an item
            - [ ] Drag between projects
            - Widget → Future
            """)
            #expect(items.map(\.text) == ["- Settings search", "- [ ] Drag between projects", "- Widget → Future"])
            #expect(items.allSatisfy { $0.kind == .triage })
            #expect(items.map(\.status) == [.open, .open, .done])
        }
        // Other kinds' files still take boxes only.
        #expect(parse("# Notes #" + "todo\n\n- Plain\n- [ ] Boxed\n").map(\.text) == ["- [ ] Boxed"])
    }

    @Test func anUnnumberedPlanGetsAPlainHeading() {
        let text = "# Plan\n\n## Prototype\n\n- [x] Sketch\n\n## Release\n\n- [ ] Ship\n\n## Future\n\n- [ ] Someday\n"
        let first = TriagePlan.plan("Settings search", title: "Beta requests", in: text)
        #expect(first.phase == "Beta requests")
        #expect(first.text == "# Plan\n\n## Prototype\n\n- [x] Sketch\n\n## Release\n\n- [ ] Ship\n\n## Beta requests\n\n- [ ] Settings search\n\n## Future\n\n- [ ] Someday\n")
        let second = TriagePlan.plan("Terminal", title: "Beta requests", in: first.text)
        #expect(second.text.contains("- [ ] Settings search\n- [ ] Terminal\n\n## Future"))
        #expect(TriagePlan.record(first.phase) == "Beta requests")
        let line = TriageRecord.writing(.planned("Beta requests"), on: "- Settings search #app")
        #expect(line == "- Settings search #app → Beta requests")
        #expect(TriageRecord.read(line) == .planned("Beta requests"))
        #expect(TriageRecord.writing(nil, on: line) == "- Settings search #app")
        #expect(TriagePlan.removing("Settings search", phase: "Beta requests", in: first.text) == text)
    }
}

struct SectionProseTests {
    @Test func aSectionsProseIsItsParagraphsBeforeItsList() {
        let text = """
        # Plan

        ## Search at scale

        Time it on 4,000 and 100,000 items in Release,
        typing and deleting alike.

        - [ ] Build the fixture
        Not prose: after the list.

        ## Next
        """
        #expect(SectionFocus.prose(of: "Search at scale", near: 2, in: text)
                == "Time it on 4,000 and 100,000 items in Release, typing and deleting alike.")
        #expect(SectionFocus.prose(of: "Next", near: 11, in: text) == "")
    }
}
