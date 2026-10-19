import AppKit
import Testing
@testable import SpaceCommandCore

/// A copy from Claude Code's terminal (the user's, 2026-10-19): RTF in Fira
/// Code with bold runs, plus plain text. A numbered list wrapped at the
/// terminal's width, items two in and their lines hanging at five, under a
/// first line at the margin.
@Suite struct ClaudeCopyTests {
    /// The runs the app reads from the RTF (`ClipboardController.runs`).
    static func runs() throws -> [ClipFormats.Run] {
        let url = try #require(Bundle.module.url(forResource: "claude-copy.rtf", withExtension: "fixture", subdirectory: "Fixtures"))
        let rich = try #require(NSAttributedString(rtf: try Data(contentsOf: url), documentAttributes: nil))
        var runs: [ClipFormats.Run] = []
        rich.enumerateAttributes(in: NSRange(location: 0, length: rich.length)) { attributes, range, _ in
            let traits = (attributes[.font] as? NSFont)?.fontDescriptor.symbolicTraits ?? []
            runs.append(ClipFormats.Run(rich.attributedSubstring(from: range).string, bold: traits.contains(.bold),
                                        italic: traits.contains(.italic)))
        }
        return runs
    }

    @Test func boldSplitByPlainSpacesIsOneRun() throws {
        let markdown = ClipFormats.markdown(try Self.runs())
        #expect(markdown.contains("**The help is deployed.**"))
        #expect(markdown.contains("**Chunk 7 is dropped. Those weren't bugs, and I misread the entry.**"))
    }

    @Test func theRichCopyIsOfferedUnwrapAndUnindent() throws {
        let analysis = ClipAnalysis.of(ClipFormats.markdown(try Self.runs()), rich: true)
        #expect(analysis.suggested.isSuperset(of: [.unwrap, .unindent, .markdown]))
        #expect(analysis.unindent == .ignoringFirstLine)
        let out = ClipTransform.apply(analysis.suggested, to: ClipFormats.markdown(try Self.runs()), unindent: analysis.unindent)
        #expect(out.contains("\n1. **Chunk 7 is dropped. Those weren't bugs, and I misread the entry.** It recorded that the code review's"))
        #expect(out.contains("\n2. **The help is deployed.** The content session"))
    }

    @Test func thePlainCopyIsOfferedUnwrapAndUnindent() throws {
        let analysis = ClipAnalysis.of(try Fixture.text("claude-copy.txt"))
        #expect(analysis.suggested.isSuperset(of: [.unwrap, .unindent]))
        #expect(analysis.unindent == .ignoringFirstLine)
    }

    @Test func unwrapRejoinsEachItemAndKeepsTheList() throws {
        let analysis = ClipAnalysis.of(try Fixture.text("claude-copy.txt"))
        let out = ClipTransform.apply(analysis.suggested, to: try Fixture.text("claude-copy.txt"), unindent: analysis.unindent)
        #expect(out.hasPrefix("""
        Two updates while you were away:

        1. Chunk 7 is dropped. Those weren't bugs, and I misread the entry. It recorded that the code review's \
        suspected problems were checked in 0.63.4 and didn't happen.
        """))
        #expect(out.contains("\n2. The help is deployed. The content session finished the new content and added 0.69.1"))
        #expect(out.contains("\n\nNeither session has work waiting now. The coder's next tasks depend on your answers to 75"))
    }

    /// A Claude Code reply as the terminal wraps it: a heading-like line,
    /// a paragraph, a list and a code fence, each run straight into the next.
    static let denseReply = """
    Done. Here's what changed:
      1. The scanner maps submodule events
         to the submodule's folder.
      2. Tests cover the mapping.
    ## Next
    The help page needs a line about it,
    when the release goes out.
    ```swift
    let x = 1
    let y = 2
    ```
    > Pushed to main.
    """

    /// Unwrap alone keeps a list's indent (Unindent takes it out); a
    /// heading stays its own line.
    @Test func unwrapSpacesTheBlocksOfATerminalReply() {
        #expect(ClipTransform.unwrap(Self.denseReply) == """
        Done. Here's what changed:

          1. The scanner maps submodule events to the submodule's folder.
          2. Tests cover the mapping.

        ## Next

        The help page needs a line about it, when the release goes out.

        ```swift
        let x = 1
        let y = 2
        ```

        > Pushed to main.
        """)
        // A blank line already there isn't doubled.
        #expect(ClipTransform.unwrap("One\ntwo.\n\n- a\n- b") == "One two.\n\n- a\n- b")
    }

    @Test func aDiagramStaysAsItIs() {
        let diagram = """
        panel  ──>  index
          |           |
          +--> store <+
        """
        #expect(ClipTransform.looksLikeLineArt(diagram))
        #expect(ClipAnalysis.of(diagram).suggested == [.verbatim])
        // Even with Unwrap turned on by hand, no blank lines are added.
        #expect(!ClipTransform.unwrap(diagram).contains("\n\n"))
    }
}
