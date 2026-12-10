import Foundation
import Testing
@testable import SpaceCommandCore

/// Test files' three-state boxes (docs/design/mocks/test-rounds.html).
@Suite struct TestStateTests {
    private let file = doc(
        "# Hand tests",
        "- [ ] T1. Not run",
        "- [x] T2. Passed",
        "- [ ] T3. Failed #fail",
        "- [!] T4. Failed by its box",
        "- [x] T5. Ticked but failed #fail",
        "- [!] T6. Both #fail")

    private func states(_ path: String = "TESTING.md") -> [String: TestState?] {
        Dictionary(uniqueKeysWithValues: parse(file, path: path).map { (String($0.summary.prefix(2)), $0.testState) })
    }

    @Test func aTestFileReadsThreeStates() {
        #expect(states() == ["T1": .notRun, "T2": .pass, "T3": .fail, "T4": .fail, "T5": .fail, "T6": .fail])
        #expect(states("tests.md") == states())
        #expect(states("docs/TEST.md") == states())
    }

    @Test func aFailCountsAsOpen() {
        let open = parse(file, path: "TESTING.md").filter { !$0.isDone }.map { String($0.summary.prefix(2)) }
        #expect(open == ["T1", "T3", "T4", "T5", "T6"])
    }

    @Test func otherFilesKeepTwoStates() {
        #expect(states("TODO.md").values.allSatisfy { $0 == nil })
        #expect(TagRole("fail") == .fail)
    }

    @Test func eachStateWritesItsBox() throws {
        let path = "TESTING.md"
        #expect(try mutated(.setTest(.pass), "T1", in: file, path: path).contains("- [x] T1. Not run\n"))
        #expect(try mutated(.setTest(.fail), "T1", in: file, path: path).contains("- [ ] T1. Not run #fail\n"))
        #expect(try mutated(.setTest(.fail), "T2", in: file, path: path).contains("- [ ] T2. Passed #fail\n"))
        #expect(try mutated(.setTest(.notRun), "T2", in: file, path: path).contains("- [ ] T2. Passed\n"))
        #expect(try mutated(.setTest(.notRun), "T3", in: file, path: path).contains("- [ ] T3. Failed\n"))
        #expect(try mutated(.setTest(.pass), "T3", in: file, path: path).contains("- [x] T3. Failed\n"))
        // A [!] box: cleared or passed, it goes; failing never writes one.
        #expect(try mutated(.setTest(.notRun), "T4", in: file, path: path).contains("- [ ] T4. Failed by its box\n"))
        #expect(try mutated(.setTest(.pass), "T6", in: file, path: path).contains("- [x] T6. Both\n"))
        #expect(try mutated(.setTest(.pass), "T5", in: file, path: path).contains("- [x] T5. Ticked but failed\n"))
    }

    @Test func aStateItAlreadyHasIsRefused() throws {
        #expect(try refusal(.setTest(.fail), "T4", in: file, path: "TESTING.md") == .notApplicable("Already failed."))
        #expect(try refusal(.setTest(.pass), "T1", in: file, path: "TODO.md") == .notApplicable("It isn't a test in a test file."))
    }

    @Test func completingAFailedTestPassesIt() throws {
        #expect(try mutated(.complete, "T3", in: file, path: "TESTING.md").contains("- [x] T3. Failed\n"))
        #expect(try mutated(.complete, "T5", in: file, path: "TESTING.md").contains("- [x] T5. Ticked but failed\n"))
        // A fail tag before a todo tag: the todo tag's place is read after
        // the fail tag goes (it crashed on a stale range, review 2026-12-08).
        let tagged = doc("# Hand tests", "- [ ] T7. Both tags #fail #todo", "- [ ] T8. #fail first #todo then text")
        #expect(try mutated(.complete, "T7", in: tagged, path: "TESTING.md").contains("- [x] T7. Both tags #todone\n"))
        #expect(try mutated(.complete, "T8", in: tagged, path: "TESTING.md").contains("- [x] T8. first #todone then text\n"))
    }

    @Test func aClickStepsThrough() {
        #expect(TestState.notRun.next == .pass)
        #expect(TestState.pass.next == .fail)
        #expect(TestState.fail.next == .pass)
    }
}
