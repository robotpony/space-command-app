import Testing
@testable import SpaceCommandCore

@Suite struct ChangelogEntryTests {
    @Test func readsTheTopEntryOnly() throws {
        let entry = try #require(ChangelogEntry.latest(in: """
        # Changelog

        Intro.

        ## 0.8.5 — 2026-10-16

        ### Fixed

        - The ⋮ in the panel opens the app's menu. It had kept an empty placeholder.
        - About opens in front.

        ### Changed

        - `tools/debug.sh` opens with **sample** items: until the tabs read folders.

        ## 0.8.4 — 2026-10-16

        - Older.
        """))
        #expect(entry.version == "0.8.5")
        #expect(entry.items == ["The ⋮ in the panel opens the app's menu.", "About opens in front.",
                                "tools/debug.sh opens with sample items"])
    }

    @Test func noEntry() {
        #expect(ChangelogEntry.latest(in: "# Changelog\n\nNothing yet.\n") == nil)
    }

    @Test func versionsAndFileNamesKeepTheirDots() {
        #expect(ChangelogEntry.gist("Reads PLAN.md and v0.8.5 files.") == "Reads PLAN.md and v0.8.5 files.")
    }
}
