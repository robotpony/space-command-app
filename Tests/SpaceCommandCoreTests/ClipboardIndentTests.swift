import Testing
@testable import SpaceCommandCore

@Suite struct ClipboardIndentTests {
    /// The user's copy from Claude Code's terminal (2026-10-19): items
    /// indented two, each wrapped once, its continuation indented six.
    static let terminalList = """
      1. Playtest the focus queue: focus a second item, and try Focus Now,
          Cancel and Focus Next.
      2. Drag the panel to the middle and click the desktop: it stays; drop
          it near an edge and it docks.
         - A nested note under the second item, wrapped once
           onto a second line.
      3. Tick an item that moves.
    """

    @Test func aWrappedTerminalListIsOfferedUnwrap() {
        let analysis = ClipAnalysis.of(Self.terminalList)
        #expect(analysis.suggested.contains(.unwrap))
        #expect(analysis.offered.prefix(2) == [.unwrap, .unindent])
    }

    @Test func unwrapJoinsEachItemAndKeepsTheList() {
        #expect(ClipTransform.unwrap(Self.terminalList) == """
        1. Playtest the focus queue: focus a second item, and try Focus Now, Cancel and Focus Next.
        2. Drag the panel to the middle and click the desktop: it stays; drop it near an edge and it docks.
           - A nested note under the second item, wrapped once onto a second line.
        3. Tick an item that moves.
        """)
    }

    @Test func aListWithoutWrapsIsntHardWrapped() {
        #expect(!ClipAnalysis.isHardWrapped(["  1. One", "  2. Two", "     - Nested"]))
    }

    static let midLine = "the copy starts mid-line\n  and the rest\n    - keeps its nesting\n  sits two in"

    @Test func unindentModes() {
        let list = "  - one\n    - nested\n  - two"
        #expect(UnindentMode.common.apply(to: list) == "- one\n  - nested\n- two")
        #expect(UnindentMode.common.apply(to: Self.midLine) == Self.midLine)
        #expect(UnindentMode.ignoringFirstLine.apply(to: Self.midLine)
                == "the copy starts mid-line\nand the rest\n  - keeps its nesting\nsits two in")
        #expect(UnindentMode.flush.apply(to: list) == "- one\n- nested\n- two")
        #expect(UnindentMode.flush.next == .common)
    }

    @Test func unindentIsSuggestedAfterTheFirstLine() {
        let analysis = ClipAnalysis.of(Self.midLine)
        #expect(analysis.suggested.contains(.unindent))
        #expect(analysis.unindent == .ignoringFirstLine)
        // Applied ahead of Unwrap, in its mode.
        #expect(ClipTransform.apply([.unindent], to: Self.midLine, unindent: analysis.unindent).hasPrefix("the copy starts mid-line\nand the rest"))
    }

    @Test func unindentIsOfferedOnlyWithAnIndentToTakeOut() {
        #expect(!ClipAnalysis.of("Check the privacy prompt").offered.contains(.unindent))
        #expect(!ClipAnalysis.of("- one\n- two").offered.contains(.unindent))
        #expect(!ClipAnalysis.of("  Indented", rich: true).offered.contains(.unindent))
        #expect(ClipAnalysis.of("  - one\n  - two").offered == [.unindent])
        // Indented throughout: on by default, unless that's turned off.
        #expect(ClipAnalysis.of("  - one\n  - two").suggested == [.unindent])
        #expect(ClipAnalysis.of("  - one\n  - two").unindent == .common)
        #expect(ClipAnalysis.of("  - one\n  - two", unindentByDefault: false).suggested.isEmpty)
        // Flush alone would flatten the list, so it's only offered.
        #expect(!ClipAnalysis.of("- one\n  - nested").suggested.contains(.unindent))
        // Verbatim takes every space as it is.
        #expect(ClipTransform.toggling(.verbatim, in: [.unindent]) == [.verbatim])
    }

    @Test func aBoldLabelReadsAsAHeading() {
        let copy = "**Setup**\n\nInstall it.\n\n**Then, carefully.**\n\nA line with **bold** in it."
        #expect(MarkdownStyle.standard.apply(to: copy)
                == "## Setup\n\nInstall it.\n\n**Then, carefully.**\n\nA line with **bold** in it.")
        // One below the copy's highest heading.
        #expect(MarkdownStyle.standard.apply(to: "# Guide\n\n__Steps__\n\nGo.") == "# Guide\n\n## Steps\n\nGo.")
        #expect(MarkdownStyle.standard.apply(to: "## Part\n\n**Steps**") == "## Part\n\n### Steps")
        #expect(MarkdownStyle.boldHeadings.apply(to: copy).hasPrefix("**Setup**\n"))
        #expect(MarkdownStyle.plainLinks.apply(to: copy).hasPrefix("Setup\n"))
        // Not standing alone, or in code.
        #expect(MarkdownStyle.standard.apply(to: "**Setup**\nInstall it.") == "**Setup**\nInstall it.")
        #expect(MarkdownStyle.standard.apply(to: "```\n\n**Setup**\n\n```") == "```\n\n**Setup**\n\n```")
    }

    @Test func unindentTidiesTheEnds() {
        // "Tidy clips == happy clips": blank lines at the ends and trailing spaces go.
        let messy = "\n  \nFirst line   \n  second\t\n\n   \n"
        #expect(UnindentMode.common.apply(to: messy) == "First line\n  second")
        #expect(UnindentMode.untidy(messy))
        #expect(!UnindentMode.untidy("Clean\n  and indented"))
        // Offered, and on by default, for the ends alone.
        let analysis = ClipAnalysis.of("Check the privacy prompt  \n")
        #expect(analysis.offered == [.unindent])
        #expect(analysis.suggested == [.unindent])
        #expect(analysis.hint == "Spaces at the ends")
        #expect(ClipAnalysis.of("Check the privacy prompt  \n", unindentByDefault: false).suggested.isEmpty)
        // Verbatim still keeps every character: turning it on turns Unindent off.
        #expect(ClipTransform.toggling(.verbatim, in: [.unindent]) == [.verbatim])
    }

    @Test func loneTrailingNewlineGoesQuietly() {
        // A copied line's own ending isn't untidy: no chip, and Copy drops it.
        for text in ["Check the privacy prompt\n", "Check the privacy prompt\r\n"] {
            #expect(!UnindentMode.untidy(text))
            #expect(ClipAnalysis.of(text).offered.isEmpty)
            #expect(ClipTransform.apply([], to: text) == "Check the privacy prompt")
        }
        // A blank line after it still is.
        #expect(UnindentMode.untidy("Check the privacy prompt\n\n"))
        #expect(ClipTransform.apply([], to: "One\n\n") == "One\n\n")
        #expect(ClipTransform.droppingLoneNewline("One") == "One")
    }

    @Test func unindentStartsInTheSetMode() {
        // Flush (the app's default) starts the chip at Flush, on by default.
        let list = ClipAnalysis.of("- one\n    - nested", unindentMode: .flush)
        #expect(list.unindent == .flush)
        #expect(list.suggested.contains(.unindent))
        #expect(ClipAnalysis.of(Self.midLine, unindentMode: .flush).unindent == .flush)
        // The shared indent gives way to After the first line for a mid-line copy.
        #expect(ClipAnalysis.of(Self.midLine, unindentMode: .common).unindent == .ignoringFirstLine)
        #expect(ClipAnalysis.of("  - one\n  - two", unindentMode: .common).unindent == .common)
    }
}
