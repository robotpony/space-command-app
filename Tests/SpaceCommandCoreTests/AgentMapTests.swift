import Testing
@testable import SpaceCommandCore

@Suite struct AgentMapTests {
    /// As /agent-map writes it (~/.claude/skills/agent-map/SKILL.md › The text).
    let copy = """
    ␣⌘ Agents · space-command commander · 2026-10-26

    space-command (~/projects/utilities/warped-space-command)
    - space-command commander: product manager. Docs, plan and bugs; never app code.
      → space-command agent: build work
      → space-command content: help passes
    - space-command agent: coder. The Mac app, tests, tools and changelog.
      → space-command commander: findings and questions
    - space-command content: help and site.

    w42 (~/projects/sites/w42)
    - w42 theme agent: theme. The blog's Hugo theme.

    elsewhere
    - job-search agent: agent.
    """

    @Test func readsPlacesSessionsAndHandoffs() throws {
        let map = try #require(AgentMap.parse(copy))
        #expect(map.marker.sender == "space-command commander")
        #expect(map.marker.date == "2026-10-26")
        #expect(map.marker.scope == nil)
        #expect(map.places.map(\.name) == ["space-command", "w42", "elsewhere"])
        #expect(map.places.map(\.path) == ["~/projects/utilities/warped-space-command", "~/projects/sites/w42", nil])
        let commander = map.places[0].sessions[0]
        #expect(commander.name == "space-command commander")
        #expect(commander.role == "product manager")
        #expect(commander.lane == "Docs, plan and bugs; never app code")
        #expect(commander.handoffs == [.init(to: "space-command agent", what: "build work"),
                                       .init(to: "space-command content", what: "help passes")])
        #expect(map.places[0].sessions[2].role == "help and site")
        #expect(map.places[0].sessions[2].lane == nil)
        #expect(map.summary == "5 sessions in 3 places")
    }

    @Test func shortNamesDropThePlace() throws {
        let map = try #require(AgentMap.parse(copy))
        #expect(map.places[0].shortName("space-command agent") == "agent")
        #expect(map.places[1].shortName("w42 theme agent") == "theme agent")
        #expect(map.places[2].shortName("job-search agent") == "job-search agent")
        // Never down to nothing.
        #expect(map.places[0].shortName("space-command") == "space-command")
    }

    @Test func onlyTheAgentsMarker() {
        #expect(AgentMap.parse(copy.replacingOccurrences(of: "␣⌘ Agents", with: "␣⌘ Copy")) == nil)
        #expect(AgentMap.parse("␣⌘ Agents · me · 2026-10-26\n\nNo sessions here.\n") == nil)
        #expect(AgentMap.parse("space-command (~/x)\n- a: b.\n") == nil)
    }

    @Test func singularSummaryAndATerminalIndent() throws {
        let map = try #require(AgentMap.parse("  ␣⌘ Agents · me\n\n  solo (~/solo)\n  - solo agent: agent.\n"))
        #expect(map.summary == "1 session in 1 place")
        #expect(map.places[0].sessions[0].role == "agent")
    }
}
