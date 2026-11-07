import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct CopyForClaudeTests {
    @Test func plainNames() {
        #expect(ClaudeCopy.plain("Screenshot 2026-11-07 at 2.25.10\u{202F}PM.png") == "screenshot-2026-11-07-at-2.25.10-pm.png")
        #expect(ClaudeCopy.plain("Café menu (final).PDF") == "cafe-menu-final.pdf")
        #expect(ClaudeCopy.plain("notes") == "notes")
        #expect(ClaudeCopy.plain("日本.txt") == nil)
    }

    @Test func imageNames() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 7, hour: 14, minute: 25))!
        #expect(ClaudeCopy.imageName(screenshot: true, date: date, ext: "png", calendar: calendar) == "screenshot-2026-11-07-1425.png")
        #expect(ClaudeCopy.imageName(screenshot: false, date: date, ext: "jpg", calendar: calendar) == "image-2026-11-07-1425.jpg")
    }

    @Test func freeNames() {
        #expect(ClaudeCopy.free("a.png", taken: []) == "a.png")
        #expect(ClaudeCopy.free("a.png", taken: ["a.png", "a-2.png"]) == "a-3.png")
    }
}
