import Foundation
import Testing
@testable import SpaceCommandCore

/// Snooze dates (docs/design/tasks.md, Snooze dates, rounds 1 and 2):
/// `#snooze/2026-12-20` holds until the start of that day, then the item
/// is open again, with the tag left in place.
@Suite struct SnoozeDateTests {
    private func items(_ lines: String..., path: String = "notes.md") -> [Item] {
        DocumentParser.parse(lines.joined(separator: "\n") + "\n", path: path).items
    }

    private func item(_ items: [Item], _ text: String) -> Item? {
        items.first { $0.displayText.hasPrefix(text) }
    }

    private func at(_ day: String, hour: Int = 0) -> Date {
        SnoozeDay(day)!.start().addingTimeInterval(Double(hour) * 3600)
    }

    @Test func theDatedTagIsASnooze() {
        let tags = TagExtractor.tags(in: "Call #snooze/2026-12-20 #future/2027-01-07 #snoozed/someday #snoozers/2026-12-20")
        #expect(tags.map(\.role) == [.snooze, .snooze, .snooze, .category])
        #expect(tags.map(\.snoozeDay) == [SnoozeDay("2026-12-20"), SnoozeDay("2027-01-07"), nil, nil])
    }

    @Test func onlyARealDateParses() {
        #expect(SnoozeDay("2026-12-20")?.description == "2026-12-20")
        #expect(SnoozeDay("2026-02-30") == nil)
        #expect(SnoozeDay("2026-2-3") == nil)
        #expect(SnoozeDay("tomorrow") == nil)
        #expect(SnoozeDay("2026-12-20")!.tag == "snooze/2026-12-20")
    }

    @Test func snoozedUntilTheStartOfItsDay() throws {
        let read = items("- [ ] Send the beta #todo #snooze/2026-12-08", "- [ ] Index the glossary #todo #snooze", "- [ ] Someday #todo #snooze/someday")
        let beta = try #require(item(read, "Send the beta"))
        #expect(beta.isSnoozed(at: at("2026-12-07", hour: 23)))
        #expect(!beta.isSnoozed(at: at("2026-12-08")))
        #expect(!beta.isSnoozed(at: at("2026-12-09", hour: 9)))
        #expect(beta.wakesToday(at("2026-12-08", hour: 10)))
        #expect(!beta.wakesToday(at("2026-12-09", hour: 10)))
        // Bare, or a date that doesn't parse: snoozed until it's taken off.
        #expect(item(read, "Index the glossary")?.isSnoozed(at: at("2030-01-01")) == true)
        #expect(item(read, "Someday")?.isSnoozed(at: at("2030-01-01")) == true)
        #expect(item(read, "Someday")?.snoozeDay == nil)
    }

    @Test func aHeadingsDateCoversItsSectionAndAFilesItsFile() throws {
        let read = items("# Notes", "", "## Later #snooze/2026-12-14", "", "- Fix the icon #todo", "", "## Now", "", "- Ship it #todo")
        #expect(item(read, "Fix the icon")?.isSnoozed(at: at("2026-12-13")) == true)
        #expect(item(read, "Fix the icon")?.isSnoozed(at: at("2026-12-14")) == false)
        #expect(item(read, "Ship it")?.isSnoozed(at: at("2026-12-13")) == false)
        let file = items("#snooze/2026-12-14", "", "- Fix the icon #todo")
        #expect(item(file, "Fix the icon")?.isSnoozed(at: at("2026-12-13")) == true)
    }

    @Test func aTasksOwnTagWins() throws {
        // Its own spent date wakes it, though its heading is snoozed for good.
        let read = items("## Later #snooze", "", "- Fix the icon #todo #snooze/2026-12-01", "- Rename it #todo")
        #expect(item(read, "Fix the icon")?.isSnoozed(at: at("2026-12-07")) == false)
        #expect(item(read, "Rename it")?.isSnoozed(at: at("2026-12-07")) == true)
    }

    @Test func snoozeWritesTheDateAtTheEnd() throws {
        #expect(try mutated(.snooze(until: SnoozeDay("2026-12-08")), "Desk", in: "- [ ] Desk #todo #p1\n")
                == "- [ ] Desk #todo #p1 #snooze/2026-12-08\n")
    }

    @Test func snoozeReplacesASnoozeWhereItStands() throws {
        let day = SnoozeDay("2026-12-14")
        #expect(try mutated(.snooze(until: day), "Desk", in: "- [ ] Desk #todo #snooze #p1\n") == "- [ ] Desk #todo #snooze/2026-12-14 #p1\n")
        #expect(try mutated(.snooze(until: day), "Desk", in: "- [ ] Desk #todo #future/2026-12-01 #p1 #snoozed\n")
                == "- [ ] Desk #todo #snooze/2026-12-14 #p1\n")
        #expect(try mutated(.snooze(until: nil), "Desk", in: "- [ ] Desk #todo #snooze/2026-12-01\n") == "- [ ] Desk #todo #snooze\n")
        #expect(try refusal(.snooze(until: day), "Desk", in: "- [ ] Desk #todo #snooze/2026-12-14\n")
                == .notApplicable("Already snoozed until 2026-12-14."))
    }

    @Test func unsnoozeTakesTheWholeTag() throws {
        let later = SnoozeDay(Date()).adding(days: 3)
        #expect(try mutated(.unsnooze, "Desk", in: "- [ ] Desk #todo #snooze/\(later) #p1\n") == "- [ ] Desk #todo #p1\n")
        // A spent date is a record, not a snooze: nothing to take off.
        let earlier = SnoozeDay(Date()).adding(days: -3)
        #expect(try refusal(.unsnooze, "Desk", in: "- [ ] Desk #todo #snooze/\(earlier)\n") == .notApplicable("It isn't snoozed."))
    }

    /// Whether a dated snooze has woken is read at the `now` given, so the
    /// answer doesn't flip with the clock (CR-16).
    @Test func unsnoozeReadsTheTimeItsGiven() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let text = "- [ ] Desk #todo #snooze/2026-12-14\n"
        let before = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 23, minute: 59)))
        let after = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 0, minute: 1)))
        func unsnooze(at now: Date) -> Result<Edit, Refusal> {
            Mutator.apply(.unsnooze, toItemOn: 0, path: "note.md", in: text, now: now, calendar: calendar)
        }
        #expect(try unsnooze(at: before).get().text == "- [ ] Desk #todo\n")
        #expect(unsnooze(at: after) == .failure(.notApplicable("It isn't snoozed.")))
    }

    @Test func tickingKeepsTheDate() throws {
        let earlier = SnoozeDay(Date()).adding(days: -1)
        #expect(try mutated(.complete, "Desk", in: "- [ ] Desk #todo #snooze/\(earlier)\n") == "- [x] Desk #todone #snooze/\(earlier)\n")
    }

    @Test func notionDropsTheWholeTag() {
        #expect(ClipTransform.notion("Send the beta #snooze/2026-12-08 now") == "Send the beta now")
    }

    @Test func anItemsKeyIgnoresTheDate() throws {
        let one = try #require(items("- [ ] Desk #todo #snooze/2026-12-08").first)
        let two = try #require(items("- [ ] Desk #todo #snooze/2026-12-20").first)
        #expect(one.anchor.text == two.anchor.text)
    }
}
