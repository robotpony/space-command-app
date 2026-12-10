import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct FriendlyDateTests {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Vancouver")!
        return calendar
    }()

    let now = day(2026, 10, 16, hour: 9)

    static func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func dates(_ style: FriendlyDate.Style = .ordinal, within: Int? = 30, locale: String = "en_CA") -> FriendlyDate {
        FriendlyDate(style: style, relativeWithin: within, calendar: Self.calendar, locale: Locale(identifier: locale))
    }

    @Test(arguments: [
        (16, "today"), (15, "yesterday"), (17, "tomorrow"), (13, "3 days ago"),
        (9, "1 week ago"), (2, "2 weeks ago"), (19, "in 3 days"),
    ])
    func relativeWithinTheMonth(day: Int, expected: String) {
        #expect(dates().relative(Self.day(2026, 10, day), now: now) == expected)
    }

    @Test func aHebrewCalendarDoesntCrash() {
        // Elul is month 13 in Foundation's Hebrew calendar (review 2026-12-08).
        var hebrew = Calendar(identifier: .hebrew)
        hebrew.timeZone = Self.calendar.timeZone
        let adar = Self.day(2026, 9, 1)
        #expect(hebrew.component(.month, from: adar) == 13)
        let dates = FriendlyDate(style: .ordinal, relativeWithin: nil, calendar: hebrew, locale: Locale(identifier: "en_CA"))
        #expect(dates.absolute(adar) == "Sep 1st, 2026")
        let iso = FriendlyDate(style: .iso, relativeWithin: nil, calendar: hebrew, locale: Locale(identifier: "en_CA"))
        #expect(iso.absolute(adar) == "2026-09-01")
    }

    @Test func relativeCountsCalendarDaysNotHours() {
        // Late last night is yesterday, though it's under 24 hours ago.
        #expect(dates().relative(Self.day(2026, 10, 15, hour: 23), now: now) == "yesterday")
    }

    @Test func longerSpans() {
        #expect(dates().relative(Self.day(2026, 8, 16), now: now) == "2 months ago")
        #expect(dates().relative(Self.day(2024, 10, 1), now: now) == "2 years ago")
    }

    @Test func insideTheWindowIsRelativeAndOutsideIsAbsolute() {
        let format = dates()
        #expect(format.string(for: Self.day(2026, 10, 13), now: now) == "3 days ago")
        #expect(format.alternate(for: Self.day(2026, 10, 13), now: now) == "Oct 13th, 2026")
        #expect(format.string(for: Self.day(2026, 9, 4), now: now) == "Sep 4th, 2026")
        #expect(format.alternate(for: Self.day(2026, 9, 4), now: now) == "1 month ago")
    }

    @Test func alwaysAbsolute() {
        #expect(dates(within: nil).string(for: Self.day(2026, 10, 16), now: now) == "Oct 16th, 2026")
    }

    @Test(arguments: [(1, "Mar 1st"), (2, "Mar 2nd"), (3, "Mar 3rd"), (11, "Mar 11th"), (22, "Mar 22nd"), (31, "Mar 31st")])
    func ordinalsWithoutTheYear(day: Int, expected: String) {
        #expect(dates().absolute(Self.day(2026, 3, day), withYear: false) == expected)
    }

    @Test func presets() {
        let date = Self.day(2026, 9, 4)
        #expect(dates(.ordinal).absolute(date) == "Sep 4th, 2026")
        #expect(dates(.dayMonthYear).absolute(date) == "4 September 2026")
        #expect(dates(.iso).absolute(date) == "2026-09-04")
    }

    @Test func ordinalFallsBackToTheSystemFormatOutsideEnglish() {
        let french = dates(.ordinal, locale: "fr_CA").absolute(Self.day(2026, 9, 4))
        #expect(!french.contains("th"))
        #expect(french.contains("2026"))
    }
}
