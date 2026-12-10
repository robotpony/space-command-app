import Foundation
import Testing
@testable import SpaceCommandCore

/// Applies a mutation to the first item whose text starts with `prefix`.
func mutate(_ mutation: Mutation, _ prefix: String, in text: String, path: String = "note.md",
            formats: [TaskFormat] = []) throws -> Result<Edit, Refusal> {
    let item = try #require(parse(text, path: path, formats: formats).first { $0.summary.hasPrefix(prefix) })
    return Mutator.apply(mutation, to: item.anchor, in: text, formats: formats)
}

func mutated(_ mutation: Mutation, _ prefix: String, in text: String, path: String = "note.md",
             formats: [TaskFormat] = []) throws -> String {
    try mutate(mutation, prefix, in: text, path: path, formats: formats).get().text
}

func refusal(_ mutation: Mutation, _ prefix: String, in text: String, path: String = "note.md") throws -> Refusal? {
    if case .failure(let refusal) = try mutate(mutation, prefix, in: text, path: path) { return refusal }
    return nil
}

@Suite struct CompleteTests {
    @Test func taggedLineSwapsTheTagWithNoDate() throws {
        #expect(try mutated(.complete, "Call", in: "Call the bank #todo #p1\n") == "Call the bank #todone #p1\n")
    }

    @Test func taggedCheckboxGetsBoth() throws {
        #expect(try mutated(.complete, "Buy", in: "- [ ] Buy stamps #todo\n") == "- [x] Buy stamps #todone\n")
    }

    @Test func pluralAndCaseAreKept() throws {
        #expect(try mutated(.complete, "A", in: "A #todos\n") == "A #todones\n")
        #expect(try mutated(.complete, "B", in: "B #TODO\n") == "B #TODONE\n")
    }

    @Test func sectionChildGetsOnlyTheBox() throws {
        let text = doc("### Trip #todo", "- [ ] Book flights", "- [ ] Pack")
        #expect(try mutated(.complete, "Book", in: text) == doc("### Trip #todo", "- [x] Book flights", "- [ ] Pack"))
    }

    @Test func plainBulletChildGetsABox() throws {
        let text = doc("### Trip #todo", "- Book flights")
        #expect(try mutated(.complete, "Book", in: text) == doc("### Trip #todo", "- [x] Book flights"))
    }

    @Test func ideaWithoutABoxIsStruckThrough() throws {
        #expect(try mutated(.complete, "Standing", in: "Standing desk #idea #p2\n") == "~~Standing desk~~ #idea #p2\n")
        #expect(try mutated(.complete, "Standing", in: "- Standing desk #idea\n") == "- ~~Standing desk~~ #idea\n")
    }

    @Test func ideaWithABoxIsTicked() throws {
        #expect(try mutated(.complete, "Standing", in: "- [ ] Standing desk #idea\n") == "- [x] Standing desk #idea\n")
    }

    @Test func headingWithChildrenRefuses() throws {
        let text = doc("### Trip #todo", "- [ ] Pack")
        #expect(try refusal(.complete, "Trip", in: text) == .notApplicable("Complete the items under this heading one by one."))
    }

    @Test func alreadyDoneRefuses() throws {
        #expect(try refusal(.complete, "Done", in: "Done #todone\n") == .notApplicable("Already done."))
    }

    @Test func planItem() throws {
        #expect(try mutated(.complete, "Parsers", in: doc("## Phase 3", "- [ ] Parsers"), path: "PLAN.md")
                == doc("## Phase 3", "- [x] Parsers"))
    }

    @Test func checkboxListPlainBullet() throws {
        #expect(try mutated(.complete, "Add", in: doc("## Future", "- Add caching"), path: "TODO.md")
                == doc("## Future", "- [x] Add caching"))
    }

    @Test func reopenReverses() throws {
        #expect(try mutated(.reopen, "Buy", in: "- [x] Buy stamps #todone\n") == "- [ ] Buy stamps #todo\n")
        #expect(try mutated(.reopen, "Desk", in: "~~Desk~~ #idea\n") == "Desk #idea\n")
        #expect(try mutated(.reopen, "Old", in: "- [x] ~~Old~~ #todo\n") == "- [ ] Old #todo\n")
        #expect(try mutated(.reopen, "Renew", in: "Renew #todone\n") == "Renew #todo\n")
    }

    @Test func reopenFromAClosedSectionRefuses() throws {
        let text = doc("## Done", "- Shipped it")
        #expect(try refusal(.reopen, "Shipped", in: text, path: "TODO.md")
                == .notApplicable("It's done because of the section it's in. Move it to reopen it."))
    }

    @Test func pattern() throws {
        let format = TaskFormat(glob: Glob("*.txt"), reader: .pattern(try LinePattern(#"^\[(?<done>.)\] (?<text>.+)$"#)))
        #expect(try mutated(.complete, "buy", in: "[ ] buy milk\n", path: "a.txt", formats: [format]) == "[x] buy milk\n")
        #expect(try mutated(.reopen, "buy", in: "[x] buy milk\n", path: "a.txt", formats: [format]) == "[ ] buy milk\n")
    }
}

@Suite struct TagMutationTests {
    @Test func setPriorityReplacesInPlace() throws {
        #expect(try mutated(.setPriority(.p0), "Fix", in: "Fix #p2 the gate #todo\n") == "Fix #p0 the gate #todo\n")
    }

    @Test func setPriorityAppends() throws {
        #expect(try mutated(.setPriority(.p1), "Fix", in: "- [ ] Fix the gate #todo\n") == "- [ ] Fix the gate #todo #p1\n")
    }

    @Test func setPriorityKeepsAHardBreak() throws {
        #expect(try mutated(.setPriority(.p1), "Fix", in: "Fix #todo  \n") == "Fix #todo #p1  \n")
    }

    @Test func setPriorityDropsExtras() throws {
        #expect(try mutated(.setPriority(.p3), "Fix", in: "Fix #p1 #todo #p2\n") == "Fix #p3 #todo\n")
    }

    @Test func clearPriority() throws {
        #expect(try mutated(.setPriority(nil), "Fix", in: "Fix #p1 the gate #todo\n") == "Fix the gate #todo\n")
        #expect(try refusal(.setPriority(nil), "Fix", in: "Fix #todo\n") == .notApplicable("It has no priority."))
    }

    @Test func clearingAnInheritedPriorityRefuses() throws {
        let text = doc("### Trip #todo #p1", "- [ ] Pack")
        #expect(try refusal(.setPriority(nil), "Pack", in: text) == .notApplicable("Its priority comes from its heading."))
    }

    @Test func snoozeAndUnsnooze() throws {
        #expect(try mutated(.snooze(until: nil), "Desk", in: "Desk #idea #p1\n") == "Desk #idea #p1 #snooze\n")
        #expect(try mutated(.unsnooze, "Desk", in: "Desk #future #idea #snoozed\n") == "Desk #idea\n")
        #expect(try refusal(.snooze(until: nil), "Desk", in: "Desk #idea #future\n") == .notApplicable("Already snoozed."))
    }

    @Test func snoozeKeepsPriority() throws {
        // Unlike warped-command, snooze is independent of priority.
        #expect(try mutated(.snooze(until: nil), "Fix", in: "Fix #todo #p1\n") == "Fix #todo #p1 #snooze\n")
    }

    @Test func focusAndUnfocus() throws {
        #expect(try mutated(.focus, "Fix", in: "- [ ] Fix #todo\n") == "- [ ] Fix #todo #focus\n")
        #expect(try mutated(.unfocus, "Fix", in: "- [ ] Fix #focus #todo\n") == "- [ ] Fix #todo\n")
        #expect(try mutated(.unfocus, "#focus", in: "#focus Fix #todo\n") == "Fix #todo\n")
    }

    @Test func focusFromAHeading() throws {
        let text = doc("### Launch #todo #focus", "- [ ] Write notes")
        let child = try #require(parse(text).first { $0.displayText == "Write notes" })
        #expect(child.isFocus)
        #expect(try refusal(.focus, "Write notes", in: text) == .notApplicable("Already the focus."))
        #expect(try refusal(.unfocus, "Write notes", in: text) == .notApplicable("Its focus comes from its heading, Launch."))
    }

    @Test func makeTask() throws {
        #expect(try mutated(.makeTask, "Desk", in: "- Desk #idea #p2\n") == "- Desk #todo #p2\n")
        #expect(try mutated(.makeTask, "Desk", in: "Desk #ideas\n") == "Desk #todos\n")
        #expect(try mutated(.makeTask, "Dune", in: doc("### Reading #idea", "- Dune")) == doc("### Reading #idea", "- Dune #todo"))
        #expect(try refusal(.makeTask, "Fix", in: "Fix #todo\n") == .notApplicable("It isn't an idea."))
    }

    @Test func tagsInCodeAreNotTouched() throws {
        #expect(try mutated(.complete, "Use", in: "Use `#todo` here #todo\n") == "Use `#todo` here #todone\n")
    }
}

@Suite struct TextPreservationTests {
    @Test func crlfAndBOM() throws {
        let text = "\u{FEFF}# Notes\r\n\r\n- [ ] One #todo\r\n- [ ] Two #todo\r\n"
        #expect(try mutated(.complete, "Two", in: text) == "\u{FEFF}# Notes\r\n\r\n- [ ] One #todo\r\n- [x] Two #todone\r\n")
    }

    @Test func noTrailingNewline() throws {
        #expect(try mutated(.focus, "Two", in: "One #todo\nTwo #todo") == "One #todo\nTwo #todo #focus")
    }

    @Test func otherLinesAreUntouched() throws {
        let text = "Odd   spacing\tkept  \n- [ ] Task   with  gaps #todo\n\n\n"
        #expect(try mutated(.setPriority(.p1), "Task", in: text) == "Odd   spacing\tkept  \n- [ ] Task   with  gaps #todo #p1\n\n\n")
    }

    @Test func missingAndAmbiguous() throws {
        let item = try #require(parse("- [ ] Fix #todo\n").first)
        #expect(Mutator.apply(.complete, to: item.anchor, in: "Other #todo\nThings #todo\n") == .failure(.missing(path: "note.md")))
        #expect(Mutator.apply(.complete, to: item.anchor, in: "- [ ] Fix #todo\n\n- [ ] Fix #todo\n")
                == .failure(.ambiguous([Candidate(line: 0, section: nil), Candidate(line: 2, section: nil)])))
        let picked = Mutator.apply(.complete, toItemOn: 2, path: "note.md", in: "- [ ] Fix #todo\n\n- [ ] Fix #todo\n")
        #expect(picked == .success(Edit(text: "- [ ] Fix #todo\n\n- [x] Fix #todone\n", line: 2)))
    }
}

@Suite struct BlockMoveTests {
    @Test func completeMovesToFixed() throws {
        let text = try Fixture.text("BUGS-report.md")
        let result = try mutated(.complete, "Tag cloud", in: text, path: "BUGS.md")
        #expect(result == """
        # Bugs

        ## Open

        ### Should image files be scanned at all?

        Worth reconsidering the whole approach here. #idea

        ```
        # this looks like #idea but it's example output
        ```

        ## Fixed

        ### Table width miscalculates on narrow terminals

        Resolved by clamping to the minimum column width.

        ### Tag cloud shows pills with zero matching TODOs

        **Found**: manual testing session.

        **Repro**:
        1. Do a thing.
        2. See the bug.

        - `renderActiveTodos` correctly excludes non-tasks.
        - `renderProjects` uses a looser filter. #p1

        """)
        let moved = try #require(parse(result, path: "BUGS.md").first { $0.summary.hasPrefix("Tag cloud") })
        #expect(moved.isDone)
    }

    @Test func reopenMovesBackToOpen() throws {
        let text = try Fixture.text("BUGS-report.md")
        let result = try mutate(.reopen, "Table", in: text, path: "BUGS.md").get()
        let items = parse(result.text, path: "BUGS.md")
        #expect(items.allSatisfy { !$0.isDone })
        #expect(items[2].summary == "Table width miscalculates on narrow terminals")
        #expect(result.line == items[2].line)
        #expect(result.text.hasSuffix("## Fixed\n"), "\(result.text)")
    }

    @Test func placeholderIsReplaced() throws {
        let text = doc("# Bugs", "", "## Open", "", "### Crash on save", "", "Details.", "", "## Fixed", "", "_None yet._")
        #expect(try mutated(.complete, "Crash", in: text, path: "BUGS.md")
                == doc("# Bugs", "", "## Open", "", "## Fixed", "", "### Crash on save", "", "Details."))
    }

    @Test func missingSectionIsAdded() throws {
        let text = doc("# Bugs", "", "## Open", "", "### Crash on save", "Details.")
        #expect(try mutated(.complete, "Crash", in: text, path: "BUGS.md")
                == doc("# Bugs", "", "## Open", "", "## Fixed", "", "### Crash on save", "Details."))
    }

    @Test func crlfIsKept() throws {
        let text = "## Open\r\n\r\n### A\r\nBody\r\n\r\n## Fixed\r\n"
        #expect(try mutated(.complete, "A", in: text, path: "BUGS.md") == "## Open\r\n\r\n## Fixed\r\n\r\n### A\r\nBody\r\n")
    }

    @Test func standaloneHeadingGetsAMarker() throws {
        let text = try Fixture.text("ISSUES-standalone.md")
        let done = try mutated(.complete, "Issue: Bug", in: text, path: "ISSUES.md")
        #expect(done.hasPrefix("## Issue: Bug/Issue tracking logic scans image files ✅ RESOLVED\n"))
        let reopened = try mutated(.reopen, "Issue: Current", in: text, path: "ISSUES.md")
        #expect(reopened.contains(#"## Issue: Current Directory Display Shows "." Instead of Directory Name"# + "\n"))
    }

    /// Reopen takes off only the marker at the heading's end, never
    /// "resolved" inside its title.
    @Test func reopenTakesOffOnlyTheTrailingMarker() throws {
        let text = doc("## Issue: Unresolved crash on save ✅ RESOLVED", "", "### Problem", "Details.")
        #expect(try mutated(.reopen, "Issue: Unresolved", in: text, path: "ISSUES.md")
                == doc("## Issue: Unresolved crash on save", "", "### Problem", "Details."))
        let plain = doc("## Issue: Crash resolved by the cache ✅ resolved  ", "", "### Problem", "Details.")
        #expect(try mutated(.reopen, "Issue: Crash", in: plain, path: "ISSUES.md")
                == doc("## Issue: Crash resolved by the cache", "", "### Problem", "Details."))
    }
}

@Suite struct FrontMatterEditorTests {
    @Test func publishAndUnpublish() throws {
        let text = try Fixture.text("post.md")
        let published = try FrontMatterEditor.publish(text).get()
        #expect(published == text.replacing("draft: true", with: "draft: false"))
        #expect(try FrontMatterEditor.unpublish(published).get() == text)
        #expect(FrontMatterEditor.publish(published) == .failure(.notApplicable("Already published.")))
    }

    @Test func markReviewedUsesTheKeyTheDocKeeps() throws {
        #expect(try FrontMatterEditor.markReviewed(doc("---", "updated: 2026-01-01", "---"), day: "2026-10-18").get()
                == doc("---", "updated: 2026-10-18", "---"))
        #expect(try FrontMatterEditor.markReviewed(doc("---", "reviewed: 2026-01-01", "updated: 2026-01-01", "---"), day: "2026-10-18").get()
                == doc("---", "reviewed: 2026-10-18", "updated: 2026-01-01", "---"))
        #expect(try FrontMatterEditor.markReviewed(doc("---", "title: Hi", "---"), day: "2026-10-18").get()
                == doc("---", "title: Hi", "reviewed: 2026-10-18", "---"))
    }

    @Test func addsAMissingKey() throws {
        let text = doc("+++", #"title = "Hi""#, "+++", "Body")
        #expect(try FrontMatterEditor.set("reviewed", to: "2026-10-16", in: text).get()
                == doc("+++", #"title = "Hi""#, #"reviewed = "2026-10-16""#, "+++", "Body"))
    }

    @Test func keepsQuotesAndSpacing() throws {
        let text = doc("---", "updated:   '2026-01-01'", "---")
        #expect(try FrontMatterEditor.set("updated", to: "2026-10-16", in: text).get() == doc("---", "updated:   '2026-10-16'", "---"))
    }

    @Test func tomlTablesAreLeftToTheirKeys() throws {
        // draft lands before [params], where Hugo reads it, and a table's
        // own draft isn't the page's (review 2026-12-08).
        let text = doc("+++", "title = \"Hi\"", "", "[params]", "  draft = false", "+++", "Body")
        #expect(FrontMatter(MarkdownDocument(text))?["draft"] == nil)
        #expect(try FrontMatterEditor.unpublish(text).get()
            == doc("+++", "title = \"Hi\"", "draft = true", "", "[params]", "  draft = false", "+++", "Body"))
        let cascade = doc("+++", "title = \"Hi\"", "[cascade]", "draft = true", "+++")
        #expect(FrontMatter(MarkdownDocument(cascade))?.bool("draft") == nil)
    }

    @Test func aCommentAndIndentedTOMLKeysStay() throws {
        let toml = doc("+++", "draft = true # until it's edited", "[params]", "  author = \"me\"", "+++")
        #expect(FrontMatter(MarkdownDocument(toml))?.bool("draft") == true)
        #expect(try FrontMatterEditor.publish(toml).get()
            == doc("+++", "draft = false # until it's edited", "[params]", "  author = \"me\"", "+++"))
        let yaml = doc("---", "title: \"A # in it\" # a note", "tags:", "  - a", "draft: true", "---")
        #expect(FrontMatter(MarkdownDocument(yaml))?.string("title") == "A # in it")
        #expect(try FrontMatterEditor.set("tags", to: "b", in: yaml).get()
            == doc("---", "title: \"A # in it\" # a note", "tags: b", "draft: true", "---"))
    }

    @Test func noFrontMatterRefuses() {
        #expect(FrontMatterEditor.unpublish("Just text\n") == .failure(.notApplicable("It has no front-matter.")))
    }
}

@Suite struct ModelTests {
    @Test func slugs() {
        #expect(Project.slug("Space Command") == "space-command")
        #expect(Project.slug("space_command") == "space-command")
        #expect(Project.slug("warped.org") == "warped-org")
        #expect(Project(name: "Not A Chef", path: "not-a-chef", signals: [.git]).tagSlug == "not-a-chef")
    }

    @Test func health() throws {
        let reviewed = Date(timeIntervalSince1970: 0)
        #expect(Health.docDrift(doc: "README.md", reviewed: reviewed, lastActivity: reviewed.addingTimeInterval(29 * 86_400)) == nil)
        #expect(Health.docDrift(doc: "README.md", reviewed: reviewed, lastActivity: reviewed.addingTimeInterval(31 * 86_400))?.tone == .attention)
        #expect(Health.missingSetup(fileNames: ["readme.md", "LICENSE", "CHANGELOG.md"]) == .missingSetup(files: ["CLAUDE"]))
        #expect(Health.missingSetup(fileNames: ["README", "LICENSE.txt", "CHANGELOG.md", "CLAUDE.md"]) == nil)
    }
}

@Suite struct CommentTaskTests {
    @Test func aOneLineCommentGoesWithItsBlankLine() throws {
        let text = doc("Intro.", "", "<!-- #todo find the photo -->", "", "Body.")
        #expect(try mutated(.completeInPost, "#todo find", in: text) == doc("Intro.", "", "Body."))
    }

    @Test func aCommentInProseGoesAndTheProseCloses() throws {
        let text = doc("Leek soup. <!-- #todo check the ratio --> An hour.")
        #expect(try mutated(.completeInPost, "Leek", in: text) == doc("Leek soup. An hour."))
    }

    @Test func inALongerCommentOnlyItsLineGoes() throws {
        let text = doc("<!--", "Notes for later.", "#todo ask about the blender -->", "", "Body.")
        #expect(try mutated(.completeInPost, "#todo ask", in: text) == doc("<!--", "Notes for later.", "-->", "", "Body."))
        let middle = doc("<!--", "#todo one", "Notes.", "-->")
        #expect(try mutated(.completeInPost, "#todo one", in: middle) == doc("<!--", "Notes.", "-->"))
    }

    @Test func aCommentLeftEmptyGoes() throws {
        let text = doc("Intro.", "", "<!--", "#todo only task", "-->", "", "Body.")
        #expect(try mutated(.completeInPost, "#todo only", in: text) == doc("Intro.", "", "Body."))
    }

    @Test func outsideACommentItIsDoneAsUsual() throws {
        let text = doc("<!-- a note -->", "Call the bank #todo")
        #expect(try mutated(.completeInPost, "Call", in: text) == doc("<!-- a note -->", "Call the bank #todone"))
        #expect(try mutated(.complete, "#todo find", in: doc("<!-- #todo find it -->")) == doc("<!-- #todone find it -->"))
    }

    @Test func aCommentBesideATaskStays() throws {
        // The comment isn't the task, so it isn't taken out (review 2026-12-08).
        let text = doc("Find the photo #todo <!-- ask #sam first -->")
        #expect(try mutated(.completeInPost, "Find", in: text) == doc("Find the photo #todone <!-- ask #sam first -->"))
        // A tagged comment after a plain one: only the tagged one goes.
        let two = doc("Soup. <!-- a note --> Stock. <!-- #todo check it -->")
        #expect(try mutated(.completeInPost, "Soup", in: two) == doc("Soup. <!-- a note --> Stock."))
    }
}

/// Quotes and Obsidian callouts (review 2026-12-08).
@Suite struct QuotedLineTests {
    @Test func aFenceInACalloutIsCode() {
        let text = doc("> [!note]", "> ```", "> - Example #todo", "> ```", "- Real #todo")
        #expect(parse(text).map(\.displayText) == ["Real #todo"])
    }

    @Test func aQuotedFenceLeftOpenEndsWithTheQuote() {
        let text = doc("> ```", "> - Example #todo", "", "- Real #todo")
        #expect(parse(text).map(\.displayText) == ["Real #todo"])
    }

    @Test func aCalloutCheckboxTicks() throws {
        let text = doc("### Chores #todo", "> [!tip]", "> - [ ] Water plants")
        #expect(parse(text).map(\.displayText) == ["Chores #todo", "Water plants"])
        #expect(try mutated(.complete, "Water", in: text) == doc("### Chores #todo", "> [!tip]", "> - [x] Water plants"))
    }
}

@Suite struct OrderedCheckboxTests {
    @Test func aNumberedBoxInATaskFileIsATask() throws {
        // (review 2026-12-08); a numbered line without a box stays prose.
        let text = doc("# Todo", "1. [ ] First", "2. [x] Second", "3. Just a step")
        #expect(parse(text, path: "TODO.md").map(\.displayText) == ["First", "Second"])
        #expect(try mutated(.complete, "First", in: text, path: "TODO.md") == doc("# Todo", "1. [x] First", "2. [x] Second", "3. Just a step"))
    }
}

@Suite struct TitleTests {
    @Test func aLaterHashOneIsASectionNotTheTitle() {
        // Its priority doesn't reach the items above it (review 2026-12-08).
        let text = doc("## Now", "- [ ] Early #todo", "# Later #p1", "- [ ] After #todo")
        let items = parse(text)
        #expect(items.first { $0.displayText.hasPrefix("Early") }?.priority == nil)
        #expect(items.first { $0.displayText.hasPrefix("After") }?.priority == .p1)
        #expect(MarkdownDocument(doc("# Title", "## A", "# B")).titleIndex == 0)
    }
}

@Suite struct TagEdgeTests {
    @Test func aTrailingDashOrSlashIsntPartOfTheTag() {
        // (review 2026-12-08)
        #expect(TagExtractor.tags(in: "Ship it #todo- now").map(\.raw) == ["todo"])
        #expect(TagExtractor.tags(in: "Ship it #todo/").map(\.raw) == ["todo"])
        #expect(TagExtractor.tags(in: "Wake #snooze/2026-12-20").map(\.raw) == ["snooze/2026-12-20"])
        #expect(TagExtractor.tags(in: "Issue #12-").isEmpty)
        #expect(parse("- Ship it #todo-").map(\.kind) == [.todo])
    }

    @Test func aTagCanStartRightAfterATilde() {
        // The user, 2026-12-09: a struck-through tagged line reads as done.
        #expect(TagExtractor.tags(in: "~~#todo fix~~").map(\.raw) == ["todo"])
        #expect(parse("- ~~#todo fix the hinge~~").map(\.status) == [.done])
        #expect(TagExtractor.tags(in: "a~#todo").map(\.raw) == ["todo"])
        #expect(TagExtractor.tags(in: "a#todo").isEmpty)
    }

    @Test func linksAndUnclosedBracketsMatchAsBefore() {
        #expect(TagExtractor.tags(in: "See [the #plan](x.md#todo) #todo").map(\.raw) == ["plan", "todo"])
        #expect(TagExtractor.tags(in: "![alt #idea](a.png) [ref][#p1] #todo").map(\.raw) == ["todo"])
        #expect(TagExtractor.tags(in: "\\[not a link](#todo) and (#idea)").map(\.raw) == ["todo", "idea"])
        #expect(TagExtractor.tags(in: "[a [b](c #x) #todo").map(\.raw) == ["todo"])
        // Thousands of unclosed brackets: one pass, not one per bracket.
        let line = String(repeating: "[", count: 20_000) + " #todo"
        let took = ContinuousClock().measure { #expect(TagExtractor.tags(in: line).map(\.raw) == ["todo"]) }
        #expect(took < .seconds(1))
    }
}

@Suite struct SectionStatusTests {
    /// Whole words only, with "un…" and "not" before a closed word reading open.
    @Test(arguments: [
        ("Fixed", true), ("Resolved", true), ("Done ✓", true), ("Closed issues", true), ("Completed", true),
        ("Open", false), ("TODOs", false), ("Enhancements", false), ("Future", false),
        ("Unresolved", false), ("Not fixed", false), ("Undone", false), ("Issue: Unresolved crash", false),
        ("Reopened", nil), ("Openness", nil), ("Fixedness", nil), ("Issue: crash on save", nil), ("Notes", nil),
        ("Issue: crash on save ✅ RESOLVED", true),
    ] as [(String, Bool?)])
    func classify(heading: String, closed: Bool?) {
        #expect(SectionStatus.classify(heading) == closed)
    }

    @Test(arguments: [
        ("Open", false), ("Fixed", true), ("Completed ✓", true), ("**Done**", true), ("Not fixed", false),
        ("Unresolved", false), ("Issue: crash on save ✅ RESOLVED", nil), ("Reopened", nil), ("Not", nil),
        ("Closed issues", nil),
    ] as [(String, Bool?)])
    func onlyAStatusIsASection(heading: String, closed: Bool?) {
        #expect(SectionStatus.sectionStatus(heading) == closed)
    }

    /// A bug under "Unresolved" in BUGS.md is open, not done.
    @Test func unresolvedSectionIsOpen() throws {
        let items = parse(doc("# Bugs", "", "## Unresolved", "", "### Crash on save", "Details."), path: "BUGS.md")
        #expect(items.first { $0.summary.hasPrefix("Crash") }?.status == .open)
    }
}
