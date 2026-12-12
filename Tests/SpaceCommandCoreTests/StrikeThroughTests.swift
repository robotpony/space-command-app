import Testing
@testable import SpaceCommandCore

/// A strike-through means done in every file (docs/design/tasks.md › A
/// strike-through means done everywhere): an empty box doesn't win over it.
@Suite struct StrikeThroughTests {
    private func item(_ prefix: String, in text: String, path: String) throws -> Item {
        try #require(parse(text, path: path).first { $0.summary.contains(prefix) })
    }

    @Test func aStruckTaskWithAnEmptyBoxIsDoneInEveryFile() throws {
        #expect(try item("oven", in: "- [ ] ~~Fix the oven timer~~\n", path: "TODO.md").isDone)
        #expect(try item("oven", in: "- [ ] ~~Fix the oven timer~~ #todo\n", path: "notes.md").isDone)
        let plan = doc("## Phase 1", "", "- [ ] ~~Fix the oven timer~~", "- [ ] Weigh the flour")
        #expect(try item("oven", in: plan, path: "PLAN.md").isDone)
        let phase = try #require(DocumentParser.parse(plan, path: "PLAN.md").plan?.phases.first)
        #expect(phase.done == 1 && phase.total == 2)
    }

    @Test func tagsAfterTheStrikeDontCountAgainstIt() throws {
        #expect(try item("oven", in: "- [ ] ~~Fix the oven timer~~ #p1\n", path: "TODO.md").isDone)
        #expect(try item("oven", in: doc("## Phase 1", "- [ ] ~~Fix the oven timer~~ #p1"), path: "PLAN.md").isDone)
    }

    @Test func aPartialStrikeStaysOpen() throws {
        #expect(try !item("oven", in: "- [ ] Fix ~~the oven~~ timer\n", path: "TODO.md").isDone)
        #expect(try !item("oven", in: doc("## Phase 1", "- [ ] Fix ~~the oven~~ timer"), path: "PLAN.md").isDone)
        let wrapped = doc("## Phase 1", "- [ ] ~~Fix the oven~~", "  timer")
        #expect(try !item("oven", in: wrapped, path: "PLAN.md").isDone)
        #expect(try item("oven", in: doc("## Phase 1", "- [ ] ~~Fix the oven", "  timer~~"), path: "PLAN.md").isDone)
    }

    @Test func reopeningTakesTheStrikeOffSoItReadsOpen() throws {
        for (path, tag) in [("TODO.md", ""), ("PLAN.md", ""), ("notes.md", " #todo")] {
            let reopened = try mutated(.reopen, "Fix", in: "- [ ] ~~Fix the oven timer~~\(tag)\n", path: path)
            #expect(reopened == "- [ ] Fix the oven timer\(tag)\n", "\(path)")
            #expect(try !item("oven", in: reopened, path: path).isDone, "\(path)")
            #expect(try mutated(.reopen, "Fix", in: "- [x] ~~Fix the oven timer~~\(tag)\n", path: path)
                == "- [ ] Fix the oven timer\(tag)\n", "\(path)")
        }
    }

    @Test func completingAStruckTaskIsAlreadyDone() throws {
        #expect(try refusal(.complete, "Fix", in: "- [ ] ~~Fix the oven timer~~\n", path: "TODO.md")
            == .notApplicable("Already done."))
    }
}
