import Testing
@testable import SpaceCommandCore

/// A vault note with every tagged-line case, kept here rather than as a
/// fixture file, so scanning this repo doesn't pick up its tasks.
let vaultNote = """
---
title: Weekly log
tags: [log, todo]
---

# Week of Oct 12th

Some notes about the week. Nothing here is a task.

### Website refresh #todo #warped

- [ ] Swap the hero image #p1
- [x] Fix the footer links
- [ ] ~~Old idea we dropped~~
- [ ] Write the about page #idea
- Check the analytics
  - a note on the item above, not a task
  - [ ] a nested checkbox is still a task
- [ ] #todo

### Reading #idea

- Finish the Le Guin collection
- [x] Started Dune again

### Shipped last week #todone

- [ ] not tracked: its heading is done

## Loose ends

Call the bank about the card #todo #p0 #focus
~~Return the library books #todo~~
Renew the passport #todone
Maybe a standing desk #idea #snooze
Keep commits small #principle

**Tuesday** #weekly

- [ ] Plain checkbox, no tag, not under a tagged heading
- [ ] Buy stamps #todo

```markdown
- [ ] Inside a fence #todo
### Fenced heading #todo
```

Inline code is safe: `#todo` and ``a #todo with `ticks` `` aren't tags.
An issue number #123 and a link https://example.com/#todo aren't tags.
"""

@Suite struct TaggedLinesParserTests {
    @Test func vaultNoteFixture() throws {
        let items = parse(vaultNote, path: "log/week.md")
        let rows = items.map { "\($0.lineNumber) \($0.kind.rawValue) \($0.status.rawValue) \($0.source) \($0.summary)" }
        #expect(rows == [
            "10 todo open taggedHeading Website refresh #todo #warped",
            "12 todo open sectionChild Swap the hero image #p1",
            "13 todo done sectionChild Fix the footer links",
            "14 todo done sectionChild Old idea we dropped",
            "15 idea open sectionChild Write the about page #idea",
            "16 todo open sectionChild Check the analytics",
            "18 todo open sectionChild a nested checkbox is still a task",
            "21 idea open taggedHeading Reading #idea",
            "23 idea open sectionChild Finish the Le Guin collection",
            "24 idea done sectionChild Started Dune again",
            "26 todo done taggedHeading Shipped last week #todone",
            "32 todo open taggedLine Call the bank about the card #todo #p0 #focus",
            "33 todo done taggedLine Return the library books #todo",
            "34 todo done taggedLine Renew the passport #todone",
            "35 idea open taggedLine Maybe a standing desk #idea #snooze",
            "36 principle open taggedLine Keep commits small #principle",
            "41 todo open taggedLine Buy stamps #todo",
        ])
    }

    @Test func sectionsAndInheritance() throws {
        let items = parse(vaultNote)
        let hero = try #require(items.first { $0.summary.hasPrefix("Swap") })
        #expect(hero.section == "Website refresh")
        #expect(hero.categoryTags == ["warped"])
        #expect(hero.priority == .p1)

        let heading = try #require(items.first { $0.source == .taggedHeading })
        #expect(heading.childLines == [11, 12, 13, 14, 15, 17])

        let bank = try #require(items.first { $0.summary.hasPrefix("Call") })
        #expect(bank.section == "Loose ends")
        #expect(bank.priority == .p0)
        #expect(bank.isFocus)

        let stamps = try #require(items.first { $0.summary.hasPrefix("Buy") })
        #expect(stamps.section == "Tuesday")

        let desk = try #require(items.first { $0.summary.hasPrefix("Maybe") })
        #expect(desk.isSnoozed)
    }

    @Test func childrenInheritPrioritySnoozeAndFocus() throws {
        let items = parse(doc("### Later #todo #p2 #snooze #focus", "- [ ] child", "- [ ] urgent child #p0"))
        #expect(items[1].priority == .p2)
        #expect(items[1].isSnoozed)
        #expect(items[1].isFocus)
        #expect(items[2].priority == .p0)
    }

    @Test func anyHeadingEndsTheSection() {
        let items = parse(doc("### Tasks #todo", "- [ ] one", "#### Sub", "- [ ] not a child"))
        #expect(items.count == 2)
    }

    @Test func emptyItemsAreSkipped() {
        let items = parse(doc("- [ ] #todo", "### #todo", "#idea #p1", "- [ ] @2026-01-02 #todo ^abc"))
        #expect(items.isEmpty)
    }

    @Test func doneHeadingDoesntTrackItsList() {
        let items = parse(doc("## Done #todone", "- [ ] still unticked"))
        #expect(items.count == 1)
        #expect(items[0].isDone)
    }

    @Test func headingIsDoneWhenAllItsItemsAre() throws {
        let items = parse(doc("### Trip #todo", "- [x] Pack", "- [x] Book", "", "### Chores #todo", "- [x] Dishes", "- [ ] Floors"))
        #expect(items.filter { $0.source == .taggedHeading }.map(\.status) == [.done, .open])
        let reopen = try #require(items.first).anchor
        #expect(Mutator.apply(.reopen, to: reopen, in: doc("### Trip #todo", "- [x] Pack"))
                == .failure(.notApplicable("It's done because everything under it is. Reopen one of those.")))
    }

    @Test func checkedTodoReadsAsDoneWithoutWriting() {
        // warped-command added #todone on scan; reading here never writes.
        let items = parse(doc("- [x] shipped it #todo"))
        #expect(items[0].isDone)
    }

    @Test func pluralsAreAliases() {
        let items = parse(doc("one #todos", "two #todones", "three #ideas", "four #ideation", "five #principles"))
        #expect(items.map(\.kind) == [.todo, .todo, .idea, .idea, .principle])
        #expect(items.map(\.status) == [.open, .done, .open, .open, .open])
    }

    @Test func strikeThroughWithTrailingTags() {
        let items = parse(doc("- ~~done thing~~ #todo #p1", "- ~~only partly~~ struck #todo"))
        #expect(items[0].isDone)
        #expect(!items[1].isDone)
    }

    @Test func ideaWinsOverTodo() {
        #expect(parse(doc("both #todo #idea"))[0].kind == .idea)
    }

    @Test func plainBulletsNestedUnderAChildAreNotes() {
        let items = parse(doc("### Trip #todo", "- Book flights", "    - window seat", "    - [ ] check bags"))
        #expect(items.map(\.summary) == ["Trip #todo", "Book flights", "check bags"])
    }

    @Test func boldSubheadingInsideATaggedSectionIsNotALabel() {
        let items = parse(doc("### Week #todo", "**Monday**", "- [ ] call"))
        #expect(items[1].section == "Week")
    }

    @Test func htmlCommentWrappingIsDroppedFromTheText() {
        let items = parse(doc("<!-- #todo find the old photo -->", "Prose <!-- #todo check the date --> goes on",
                              "#todo end of a longer comment -->", "a --> b #todo"))
        #expect(items.map(\.displayText) == ["#todo find the old photo", "Prose #todo check the date goes on",
                                              "#todo end of a longer comment", "a --> b #todo"])
    }
}
