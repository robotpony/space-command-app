import Testing
@testable import SpaceCommandCore

struct QuestionListTests {
    @Test func theMarkerMakesACardWithItsCaptionHeadingsAndShapes() throws {
        let text = """
        ␣⌘ Questions · commander · 2026-10-20

        70. Start at 3 rows per project and 12 in all (yes/no)?
        71. Should #p1 count (A), or always show (B, recommended)?
        Still open:
        72. What should the closing line say?
        73. Fold them (A) or list them (B), or both (C)?
        """
        let list = try #require(QuestionList.parse(text))
        #expect(list.caption == "␣⌘ Questions · commander · 2026-10-20")
        #expect(list.questions.map(\.number) == [70, 71, 72, 73])
        #expect(list.parts == [.question(0), .question(1), .heading("Still open:"), .question(2), .question(3)])
        #expect(list.questions[0].choices == ["Yes", "No"])
        #expect(list.questions[1].choices == ["A", "B"])
        #expect(list.questions[1].recommended == "B")
        #expect(list.questions[2].choices.isEmpty)
        #expect(list.questions[3].choices == ["A", "B", "C"])
        #expect(list.questions[3].recommended == nil)
    }

    @Test func twoNumberedQuestionsCountWithoutTheMarker() throws {
        #expect(QuestionList.parse("1. Is this a question?\n2. And this one?\n")?.isMarked == false)
        #expect(QuestionList.parse("1. Is this a question?\n2. A step to follow.\n") == nil)
        #expect(QuestionList.parse("1. Buy milk\n2. Buy eggs\n") == nil)
        // An indented line carries its question on.
        let list = try #require(QuestionList.parse("1. First, which way?\n   A: left. B: right.\n2. Yes or no?\n"))
        #expect(list.questions[0].text == "First, which way? A: left. B: right.")
        #expect(list.questions[0].choices == ["A", "B"])
        #expect(list.questions[1].choices == ["Yes", "No"])
    }

    @Test func answersGoBackInTheQuestionsOwnNumbersSkippingTheUnanswered() throws {
        let list = try #require(QuestionList.parse("␣⌘ Questions\n70. Ok (yes/no)?\n71. Which?\n76. A or B?\n"))
        let text = list.answers([0: .init(choice: "Yes"), 1: .init(), 2: .init(choice: "B", note: "but keep the hint")])
        #expect(text == "70. yes\n76. B, but keep the hint")
        #expect(list.answers([1: .init(note: " Leave it ")]) == "71. Leave it")
    }

    @Test func aRecommendationIsTheDefaultAnswerAndCopiesUntilChanged() throws {
        let list = try #require(QuestionList.parse("""
        ␣⌘ Questions
        1. Count it (A), or always show (B, recommended)?
        2. Keep the hint (yes/no)? Recommended: yes.
        3. Which name?
        """))
        var answers = list.defaults
        #expect(answers == [0: .init(choice: "B"), 1: .init(choice: "Yes")])
        // Left alone, they're copied.
        #expect(list.answers(answers) == "1. B\n2. yes")
        // Picking another or clearing works as before.
        answers[0]?.choice = "A"
        answers[1]?.choice = nil
        #expect(list.answers(answers) == "1. A")
    }

    /// 107 as A · B with A recommended, 108 as Yes · No with yes recommended.
    func expectTerminalPair(_ text: String) throws {
        let list = try #require(QuestionList.parse(text))
        #expect(list.questions.map(\.number) == [107, 108])
        #expect(list.questions[0].choices == ["A", "B"])
        #expect(list.questions[0].recommended == "A")
        #expect(list.questions[1].choices == ["Yes", "No"])
        #expect(list.questions[1].recommended == "Yes")
    }

    @Test func aTerminalCopyIndentedAndWrapped() throws {
        let text = """
          Questions:

          107. Should implied yes/no and named "X or Y" options both get chips (A), or only
               implied yes/no for now (B)? I recommend A.
          108. Should a numbered statement with no "?" count as a question once the list has
               qualified on its other lines? Yes or no? I recommend yes.
        """
        try expectTerminalPair(text)
        let list = try #require(QuestionList.parse(text))
        #expect(list.parts.first == .heading("Questions:"))
        #expect(list.questions[0].text.hasSuffix("or only implied yes/no for now (B)? I recommend A."))
    }

    @Test func aTerminalCopyStartedMidParagraph() throws {
        let list = try #require(QuestionList.parse("""
        the last of them, so they're ready for you.
          Four things to settle before the next build:

          44. Should the new-post row open expanded (A), or as a single title field (B)? I
              recommend A.
          45. Should Create in remember the last section you picked? Yes or no?
          46. Should a failed hugo run fall back to the app's own writer? Yes or no? I
              recommend no.
          47. Should the ⓘ show the front-matter's draft field too? Yes or no?
        """))
        #expect(list.questions.map(\.number) == [44, 45, 46, 47])
        #expect(list.questions[0].text.hasSuffix("as a single title field (B)? I recommend A."))
        #expect(list.questions[0].recommended == "A")
        #expect(list.parts.prefix(2) == [.heading("the last of them, so they're ready for you."), .heading("Four things to settle before the next build:")])
    }

    @Test func theSameQuestionsFlat() throws {
        try expectTerminalPair("""
        107. Should implied yes/no and named "X or Y" options both get chips (A), or only implied yes/no for now (B)? I recommend A.
        108. Should a numbered statement with no "?" count as a question once the list has qualified on its other lines? Yes or no? I recommend yes.
        """)
    }

    @Test func anotherAgentsListWithBoldLabels() throws {
        let list = try #require(QuestionList.parse("""
        ## Questions for you (in docs/REVIEW.md)

        1. **Hosting:** this repo ignores .dh-diag/ and has the empty favicon.gif DreamHost leaves behind. That suggests the same DreamHost account as space-command. Is the site folder ~/brucealderson.ca?
        2. **Default resumé:** which one should the splash link and the old PDF URL point to: technical leadership or engineering management?
        3. **Facts that disagree between the two resumés:** "$300M daily platform volume" vs "$300B ecommerce revenue", your Mailchimp title for 2023–2024, and two different LinkedIn URLs.
        4. **Phone number:** show it on the public HTML and Markdown, or keep it to the PDF and DOCX?
        5. **Copy fixes:** the technical leadership source has a stray "(" and several hyphens standing in for dashes. Should I fix them during import?
        6. **Headshot:** which photo should the splash use?
        """))
        #expect(list.questions.count == 6)
        #expect(list.parts.first == .heading("Questions for you (in docs/REVIEW.md)"))
        #expect(list.questions[0].text.hasPrefix("Hosting: this repo"))
        // Implied yes/no, named options, and a note only where the shape isn't clear.
        #expect(list.questions.map(\.choices) == [["Yes", "No"], ["Technical leadership", "Engineering management"],
                                                   [], [], ["Yes", "No"], []])
        // A named chip copies in its own words.
        #expect(list.answers([1: .init(choice: "Technical leadership")]) == "2. Technical leadership")
    }

    @Test func namedOptionsAndImpliedYesNo() {
        #expect(QuestionList.shape("Should we use tabs or spaces?").0 == ["Tabs", "Spaces"])
        #expect(QuestionList.shape("Which colour: Sage, Moss or Leaf?").0 == ["Sage", "Moss", "Leaf"])
        #expect(QuestionList.shape("Can it ship today?").0 == ["Yes", "No"])
        // The last "?" ends the question asked, whatever follows it.
        #expect(QuestionList.shape("Did it work? Tell me how.").0 == ["Yes", "No"])
        // Too long to be a chip: a note only, never Yes · No.
        #expect(QuestionList.shape("Should we keep the long form of the option here or the short one?").0 == [])
        #expect(QuestionList.shape("What should it say?").0 == [])
    }

    @Test func aLeadHeadingTheCardShowsLeavesTheTilesFirstLine() throws {
        let text = "## Questions for you\n\n1. Is it done?\n2. Should it ship?\n"
        let list = try #require(QuestionList.parse(text))
        #expect(list.withoutLeadHeading(text) == "1. Is it done?\n2. Should it ship?\n")
        // The marker is the card's caption, dropped from the card instead (0.81.1).
        let marked = "␣⌘ Questions\n1. Is it done?\n"
        #expect(try #require(QuestionList.parse(marked)).withoutLeadHeading(marked) == nil)
        // A question first: nothing to drop.
        let plain = "1. Is it done?\n2. Should it ship?\n"
        #expect(try #require(QuestionList.parse(plain)).withoutLeadHeading(plain) == nil)
    }

    /// A Claude Code reply: "⏺ " at the margin, the rest indented two
    /// columns, and long questions wrapped deeper.
    @Test func aClaudeCodeReplyCopiedFromTheTerminal() throws {
        let flat = """
        ⏺ Intro sentence here.
          Before I send the stoplights to the coder, I need these three answered:
          14. Should the lights always show (A), or only while the pointer is over the header (B)? I recommend A.
          15. Should green float a docked panel and dock a floating one, with ⌥-click for full height? Yes or no?
          16. Should the switch be called "Window buttons"? Yes, or suggest a name.
        """
        let wrapped = """
        ⏺ Intro sentence here.
          Before I send the stoplights to the coder, I need these three answered:

          14. Should the lights always show (A), or only while the pointer is over the
              header (B)? I recommend A.
          15. Should green float a docked panel and dock a floating one, with ⌥-click for
              full height? Yes or no?
          16. Should the switch be called "Window buttons"? Yes, or suggest a name.
        """
        for text in [flat, wrapped] {
            let list = try #require(QuestionList.parse(text))
            #expect(list.questions.map(\.number) == [14, 15, 16])
            #expect(list.parts.prefix(2) == [.heading("Intro sentence here."),
                                             .heading("Before I send the stoplights to the coder, I need these three answered:")])
            #expect(list.questions.map(\.choices) == [["A", "B"], ["Yes", "No"], ["Yes", "No"]])
            #expect(list.questions[0].recommended == "A")
            #expect(list.questions[0].text.hasSuffix("over the header (B)? I recommend A."))
            // The tile doesn't repeat the intro the card heads with.
            #expect(list.withoutLeadHeading(text)?.hasPrefix("  Before I send") == true)
        }
    }

    /// The terminal's own wrap, flush with the number: questions 18–23 as the
    /// user copied them (BUGS.md, 0.118.1). 20 kept only its first line, and
    /// each wrapped line drew as a heading under it.
    @Test func aQuestionWrappedFlushWithItsNumber() throws {
        let list = try #require(QuestionList.parse(try Fixture.text("claude-code-wrapped-questions.txt")))
        #expect(list.questions.map(\.number) == [18, 19, 20, 21, 22, 23])
        #expect(list.parts.filter { if case .heading = $0 { true } else { false } }.count == 3)
        #expect(list.questions[2].text.hasPrefix("Should /agent-map take each session's role from what's already written down (a project's"))
        #expect(list.questions[2].text.hasSuffix("the roles would only be guesses from the names."))
        #expect(list.questions[0].text.hasSuffix("and there are 15 today."))
        // "as A, the grouped list, or B, the boxes and arrows": lettered options.
        #expect(list.questions[0].choices == ["A", "B"])
        #expect(list.questions[0].recommended == "A")
        #expect([1, 4, 5].allSatisfy { list.questions[$0].choices == ["Yes", "No"] })
        // A blank line still ends a question, and a heading after it stays one.
        let gap = try #require(QuestionList.parse("1. Is it ready?\n\nNext round\n2. Ship it today?\n## Later\n"))
        #expect(gap.parts == [.question(0), .heading("Next round"), .question(1), .heading("Later")])
    }

    /// A wrap that falls just after a "?" keeps the next sentence in the
    /// question; a label or a few words straight after it are still headings.
    @Test func aWrapRightAfterTheQuestionMark() throws {
        let text = """
          18. Should the map be drawn as A, the grouped list, or B, the boxes and arrows?
          I recommend A: B gets cramped past about a dozen sessions.
          19. Should a newer Agents copy replace the saved one, so you only keep the latest map?
          (Yes or no.)
          Still open:
          20. Is /agent-map the right name for the command?
          Next round
          21. May I add the Agents kind to your global CLAUDE.md?
          """
        let list = try #require(QuestionList.parse(text))
        #expect(list.questions.map(\.number) == [18, 19, 20, 21])
        #expect(list.questions[0].text.hasSuffix("arrows? I recommend A: B gets cramped past about a dozen sessions."))
        #expect(list.questions[0].recommended == "A")
        #expect(list.questions[1].text.hasSuffix("latest map? (Yes or no.)"))
        #expect(list.parts == [.question(0), .question(1), .heading("Still open:"), .question(2),
                               .heading("Next round"), .question(3)])
    }

    /// A terminal copy whose intro is hard-wrapped with a deeper indent: the
    /// intro's lines join into one heading, as Unwrap would (T176).
    @Test func aHardWrappedIntroJoins() throws {
        let text = """
        The 0.145.0 build (Squash Phase, the shared edit card, and the fix that puts a file
          being edited at the top of its project and Today for an hour):

          122. A tick from the panel changes the file too, so as built its section jumps to the
               top for an hour. Should the app's own changes count as "being edited"? (yes/no; I
               recommend no)

          123. Should only the edited set hold still under the pointer? (yes/no)
        """
        let list = try #require(QuestionList.parse(text))
        #expect(list.parts == [.heading("The 0.145.0 build (Squash Phase, the shared edit card, and the fix that puts a file "
                                        + "being edited at the top of its project and Today for an hour):"),
                               .question(0), .question(1)])
        #expect(list.questions[0].text.hasSuffix("count as \"being edited\"? (yes/no; I recommend no)"))
        // Two headings at the same depth stay two.
        let two = try #require(QuestionList.parse("Still open\nNext round\n1. One?\n2. Two?"))
        #expect(two.parts == [.heading("Still open"), .heading("Next round"), .question(0), .question(1)])
    }

    /// Letters each followed by what they mean, a comma inside one.
    @Test func lettersWithDescriptionsInParentheses() {
        let (choices, recommended) = QuestionList.shape(
            "Go with A (headed groups), B (an Appearance tab, recommended), or C (a More options fold)?")
        #expect(choices == ["A", "B", "C"])
        #expect(recommended == "B")
        // Letters leading their options after the question: "(recommended)"
        // belongs to the option it ends, not the letter after it.
        #expect(QuestionList.shape("Should only some go into each turn's stock? (A) leave it until the prizes are designed "
                                   + "(recommended) (B) each extra card has a chance to be left out (C) only the jokers") == (["A", "B", "C"], "A"))
        #expect(QuestionList.shape("Should a set with no combo also clear its cards? (A) no, it only costs steps "
                                   + "(recommended) (B) yes, it clears") == (["A", "B"], "A"))
        #expect(QuestionList.shape("Which? (A) keep it (B) drop it (recommended)").1 == "B")
        // Commas and "or" inside parentheses never split named options.
        #expect(QuestionList.shape("Which: tabs (the default, for now) or spaces?").0 == ["Tabs (the default, for now)", "Spaces"])
        #expect(QuestionList.shape("Which: tabs (as the default, for now and later) or spaces?").0 == [])
        // A letter then a comma, each with its words after it.
        #expect(QuestionList.shape("Keep A, the list, B, the map, or C, both? I recommend C.") == (["A", "B", "C"], "C"))
    }
}
