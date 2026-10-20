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
        #expect(list.questions[0].text == "First, which way?\nA: left. B: right.")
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
}
