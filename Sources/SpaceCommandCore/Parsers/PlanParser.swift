/// A `PLAN.md` read as phases.
public struct Plan: Equatable, Sendable {
    public struct Phase: Equatable, Sendable {
        public var name: String
        /// Zero-based line of the phase heading.
        public var line: Int
        public var done: Int
        public var total: Int

        public var isComplete: Bool { done == total }

        public init(name: String, line: Int, done: Int, total: Int) {
            self.name = name
            self.line = line
            self.done = done
            self.total = total
        }
    }

    /// Sections with at least one checkbox, in file order.
    public var phases: [Phase]

    public init(phases: [Phase]) {
        self.phases = phases
    }

    public var done: Int { phases.reduce(0) { $0 + $1.done } }
    public var total: Int { phases.reduce(0) { $0 + $1.total } }

    /// The first phase with an open box.
    public var currentPhase: Phase? { phases.first { !$0.isComplete } }
}

/// `PLAN.md` files: every checkbox is a task, and so is a bullet or line
/// tagged `#todo` or `#todone`; its phase is the section it's in. A `##` always starts a phase. A `###` starts one only when it
/// isn't inside a `##`, so a plan written with `###` as its top level still
/// gets phases, while `### 3.1` steps fold into their `## Phase 3`. Sections
/// without checkboxes (a narrative intro, notes) aren't phases.
enum PlanParser {
    public static func parse(_ document: MarkdownDocument, path: String) -> (plan: Plan, items: [Item]) {
        var phases: [Plan.Phase] = []
        var current: (phase: Plan.Phase, level: Int)?
        var items: [Item] = []

        func close() {
            if let phase = current?.phase, phase.total > 0 { phases.append(phase) }
        }

        for line in document.lines where line.isBody {
            if let heading = line.heading {
                if heading.level == 2 || (heading.level == 3 && (current == nil || current?.level == 3)) {
                    close()
                    let name = ItemText.label(heading.text)
                    current = (Plan.Phase(name: name, line: line.index, done: 0, total: 0), heading.level)
                }
                continue
            }
            guard isTask(line), ItemText.hasContent(line) else { continue }
            let done = isDone(line)
            current?.phase.total += 1
            if done { current?.phase.done += 1 }

            var item = TaggedLinesParser.makeItem(
                line, document: document, path: path,
                kind: CheckboxListParser.explicitKind(line.tags.map(\.role)) ?? .todo,
                status: done ? .done : .open,
                source: .taskFile(.plan), section: current?.phase.name)
            item.form = TaggedLinesParser.form(of: line)
            items.append(item)
        }
        close()
        return (Plan(phases: phases), items)
    }

    /// A plan's task: any checkbox line, or a bullet or paragraph line
    /// tagged as a task (`#todo`, `#todone` or an alias), as in any note.
    /// A line tagged `#idea` or `#principle` isn't one, since a phase counts
    /// work to do (docs/design/tasks.md › A strike-through means done
    /// everywhere, Bruce, 2026-12-12).
    static func isTask(_ line: MarkdownLine) -> Bool {
        guard line.isBody, line.heading == nil else { return false }
        if line.listItem?.checkbox != nil { return true }
        return TaggedLinesParser.kind(of: line.tags.map(\.role)) == .todo
    }

    /// A plan's task that's done: a ticked box, `#todone`, or a strike
    /// across the whole of it, as in every file.
    static func isDone(_ line: MarkdownLine) -> Bool {
        guard isTask(line) else { return false }
        return line.listItem?.checkbox?.isDone == true || line.tags.contains { $0.role == .todone }
            || ItemText.isStruckThrough(content: line.content)
    }
}
