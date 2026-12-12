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

/// `PLAN.md` files: every checkbox is a task, and its phase is the section
/// it's in. A `##` always starts a phase. A `###` starts one only when it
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
            guard let checkbox = line.listItem?.checkbox, ItemText.hasContent(line) else { continue }
            // A strike-through is done here too, as in every file.
            let done = checkbox.isDone || line.tags.contains { $0.role == .todone }
                || ItemText.isStruckThrough(content: line.content)
            current?.phase.total += 1
            if done { current?.phase.done += 1 }

            var item = TaggedLinesParser.makeItem(
                line, document: document, path: path,
                kind: CheckboxListParser.explicitKind(line.tags.map(\.role)) ?? .todo,
                status: done ? .done : .open,
                source: .taskFile(.plan), section: current?.phase.name)
            item.form = .checkbox
            items.append(item)
        }
        close()
        return (Plan(phases: phases), items)
    }
}
