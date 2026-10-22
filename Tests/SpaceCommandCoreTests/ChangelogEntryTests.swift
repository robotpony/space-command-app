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

    @Test func whatsNewReachesBackForAddedItems() throws {
        let changelog = """
        # Changelog

        ## 0.3.1 — 2026-10-17

        ### Fixed

        - A tweak.

        ## 0.3.0 — 2026-10-16

        ### Added

        - Feature C. With more.
        - Feature B.

        ### Changed

        - Not this.

        ## 0.2.0 — 2026-10-15

        ### Added

        - Feature A.
        """
        let entry = try #require(ChangelogEntry.whatsNew(in: changelog, count: 2))
        #expect(entry.items == ["Feature C.", "Feature B."])
        #expect(entry.title == "Recently added")
        #expect(try #require(ChangelogEntry.whatsNew(in: changelog)).items == ["Feature C.", "Feature B.", "Feature A."])
        let tweaks = try #require(ChangelogEntry.whatsNew(in: changelog, reach: 1))
        #expect(tweaks.items == ["A tweak."])
        #expect(tweaks.title == "What’s new in 0.3.1")
    }

    @Test func debugFlagsArentFeatures() throws {
        let markdown = "## 0.2.0 — 2026-10-22\n\n### Added\n\n- Debug: `--alpha <days>` fakes the age.\n- Alpha builds end.\n"
        #expect(try #require(ChangelogEntry.whatsNew(in: markdown)).items == ["Alpha builds end."])
    }

    @Test func noEntry() {
        #expect(ChangelogEntry.latest(in: "# Changelog\n\nNothing yet.\n") == nil)
    }

    @Test func versionsAndFileNamesKeepTheirDots() {
        #expect(ChangelogEntry.gist("Reads PLAN.md and v0.8.5 files.") == "Reads PLAN.md and v0.8.5 files.")
    }
}
