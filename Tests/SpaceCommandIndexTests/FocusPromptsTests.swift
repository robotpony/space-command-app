import Foundation
import Testing
@testable import SpaceCommandIndex

@Suite struct FocusPromptsTests {
    func key(_ text: String) -> TaskList.Key {
        TaskList.Key(file: RootPath(root: "r", path: "TODO.md"), text: text, heading: nil)
    }

    @Test func asksOnceADayPerPrompt() {
        var prompts = FocusPrompts()
        #expect(prompts.asks("r/app", on: "2026-10-17"))
        prompts.putAway("r/app", on: "2026-10-17")
        #expect(!prompts.asks("r/app", on: "2026-10-17"))
        #expect(prompts.asks("today", on: "2026-10-17"))
        #expect(prompts.asks("r/app", on: "2026-10-18"))
    }

    @Test func aFileFocusEndingAsksAgain() {
        var prompts = FocusPrompts()
        prompts.putAway("today", on: "2026-11-13")
        prompts.reopen("today")
        #expect(prompts.asks("today", on: "2026-11-13"))
    }

    @Test func oldDaysAreDropped() {
        var prompts = FocusPrompts()
        prompts.putAway("r/app", on: "2026-10-17")
        prompts.putAway("today", on: "2026-10-18")
        #expect(prompts.done == ["today": "2026-10-18"])
    }

    @Test func aFocusTakenFromTheCardCountsAsSetToday() {
        var prompts = FocusPrompts()
        _ = prompts.saw([key("Old")], on: "2026-10-16")
        prompts.chose(key("Old"), on: "2026-10-17")
        #expect(prompts.saw([key("Old")], on: "2026-10-17") == [key("Old")])
    }

    @Test func carriesTheLastDaysLead() {
        var prompts = FocusPrompts()
        prompts.led(by: key("Morning"), on: "2026-10-17")
        prompts.led(by: key("Evening"), on: "2026-10-17")
        #expect(prompts.carried(on: "2026-10-18") == key("Evening"))
        prompts.led(by: key("New"), on: "2026-10-18")
        #expect(prompts.carried(on: "2026-10-18") == key("Evening"))
    }

    @Test func daysAreCalendarDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Vancouver"))
        let late = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 17, hour: 23, minute: 59)))
        #expect(FocusPrompts.day(late, calendar: calendar) == "2026-10-17")
        #expect(FocusPrompts.day(late.addingTimeInterval(120), calendar: calendar) == "2026-10-18")
    }

    @Test func roundTripsAsJSON() throws {
        var prompts = FocusPrompts()
        prompts.putAway("all", on: "2026-10-17")
        prompts.led(by: key("Lead"), on: "2026-10-17")
        let data = try JSONEncoder().encode(prompts)
        #expect(try JSONDecoder().decode(FocusPrompts.self, from: data) == prompts)
    }

    @Test func focusSetTodayIsFirstSeenToday() {
        var prompts = FocusPrompts()
        #expect(prompts.saw([key("Already there")], on: "2026-10-17").isEmpty)
        #expect(prompts.saw([key("Already there"), key("New")], on: "2026-10-17") == [key("New")])
        #expect(prompts.saw([key("New")], on: "2026-10-18").isEmpty)
        #expect(prompts.saw([key("New"), key("Already there")], on: "2026-10-18") == [key("Already there")])
    }

    @Test func aPlacementLastsWhileItsItemIsAFocusOrForTheDayItWasMade() {
        var prompts = FocusPrompts()
        _ = prompts.saw([key("A")], on: "2026-10-17")
        prompts.place(key("B"), behind: key("A"), on: "2026-10-18")
        prompts.place(key("B"), behind: nil, on: "2026-10-18")
        #expect(prompts.queue.count == 1)
        // Not read as a focus yet, but placed today: it stays.
        _ = prompts.saw([key("A")], on: "2026-10-18")
        #expect(prompts.queue.map(\.key) == [key("B")])
        // The next day, still not a focus: it goes.
        _ = prompts.saw([key("A")], on: "2026-10-19")
        #expect(prompts.queue.isEmpty)
    }
}
