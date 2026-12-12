/// Everything Core reads from one file.
public struct ParsedDocument: Sendable {
    public var path: String
    public var shape: TaskShape
    public var items: [Item]
    /// For `PLAN.md`-shaped files.
    public var plan: Plan?
    public var frontMatter: FrontMatter?
    /// A bare `#focus` line, which makes the whole file the focus.
    public var focusLine: Int?
    /// Whether that's a `#focus` in the front matter's title.
    public var titleFocus = false
    /// Its body headings, for focusing a section (`SectionFocus`).
    public var headings: [SectionFocus.Heading] = []
    /// Its title and draft state, for Posts' notes and docs.
    public var note: NoteFacts?
}

/// The one entry point the index calls: text in, items out.
public enum DocumentParser {
    /// Parses `text` as the file at `path` (root-relative), choosing the
    /// reader from the root's custom formats, then the built-in names.
    /// Well-known files turned `off` read as tagged lines.
    public static func parse(_ text: String, path: String, formats: [TaskFormat] = [],
                             off: Set<WellKnownFile> = []) -> ParsedDocument {
        parse(MarkdownDocument(text), path: path, format: TaskFormat.resolve(path: path, custom: formats, off: off))
    }

    public static func parse(_ document: MarkdownDocument, path: String, format: TaskFormat) -> ParsedDocument {
        // Items read from wrapped lines joined, so a wrapped item is one item
        // with its tags; a custom pattern matches lines as written.
        let joined: (document: MarkdownDocument, continuations: [Int: Range<Int>])
        if case .pattern = format.reader { joined = (document, [:]) } else { joined = Wrapping.join(document, resultNotes: WellKnownFile.tests.matches(path)) }
        var parsed = read(joined.document, path: path, format: format)
        if !joined.continuations.isEmpty {
            for index in parsed.items.indices {
                parsed.items[index].continuation = joined.continuations[parsed.items[index].line]
            }
        }
        // A file's and a heading's tags reach the items under them.
        let levels = TagLevels(joined.document)
        parsed.items = levels.apply(to: parsed.items)
        parsed.note = NoteFacts(document, frontMatter: parsed.frontMatter, fileTags: levels.file)
        parsed.focusLine = FileFocus.line(in: document)
        parsed.titleFocus = FileFocus.titleTag(in: document) != nil
        parsed.headings = SectionFocus.headings(in: document)
        return parsed
    }

    private static func read(_ document: MarkdownDocument, path: String, format: TaskFormat) -> ParsedDocument {
        let frontMatter = FrontMatter(document)
        switch format.reader {
        case .pattern(let pattern):
            return ParsedDocument(path: path, shape: .pattern,
                                  items: PatternParser.parse(document, path: path, pattern: pattern, kind: format.kind),
                                  frontMatter: frontMatter)
        case .shape(var shape):
            if shape == .checkboxList, format.detectsHeaderReport, HeaderReportParser.matches(document) {
                shape = .headerReport
            }
            var result = ParsedDocument(path: path, shape: shape, items: [], frontMatter: frontMatter)
            switch shape {
            case .taggedLines, .pattern:
                result.items = TaggedLinesParser.parse(document, path: path)
            case .checkboxList:
                result.items = CheckboxListParser.parse(document, path: path, kind: format.kind)
            case .headerReport:
                let items = HeaderReportParser.parse(document, path: path, kind: format.kind)
                // A test file of headings with no boxes and no T-numbers is
                // a guide (how to run the tests), not a checklist: it counts
                // no tests (T255, docs/design/tasks.md › One place for a project).
                result.items = WellKnownFile.tests.matches(path) && HeaderReportParser.isGuide(document, items: items)
                    ? [] : items
            case .plan:
                let (plan, items) = PlanParser.parse(document, path: path)
                result.plan = plan
                result.items = items
            }
            return result
        }
    }
}
