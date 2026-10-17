#if DEBUG
import SpaceCommandCore
import SwiftUI

/// The shared pieces with sample items, for reviewing them before the tabs
/// have content: `--sample` puts it in the Tasks tab. Items are parsed from
/// Markdown by Core, as real ones will be.
struct SampleContent: View {
    static let enabled = CommandLine.arguments.contains("--sample")

    private let todo = DocumentParser.parse("""
        ## Scanner
        - [ ] Persist FSEvents IDs per root #p0
        - [ ] Skip evicted iCloud placeholders #p1
        - [x] Decide editor resolution order
        """, path: "TODO.md").items

    private let notes = DocumentParser.parse("""
        ### Theme refresh #todo #p1
        - [ ] Swap the header font
        - [x] Pick the code block palette

        ### Pantry restock #todo #p2
        - [x] Cornmeal, fine and medium
        - [x] Smoked paprika

        ## Ideas
        - Ligature formatter as a Services menu item #idea
        - Ask about the #warped domain renewal before it lapses in the spring #todo #snooze
        """, path: "notes/2026-October.md").items

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GroupCard {
                GroupName(name: "warped-space-command", health: Palette.moss)
            } content: {
                ItemSection(title: "Scanner", source: "TODO.md", onOpenSource: {}) {
                    ForEach(todo, id: \.line) { item in
                        ItemRow(item: item, onToggle: {}) {
                            ChoiceRow(choices: [Choice(title: "Snooze") {}, Choice(title: "Focus") {}])
                        }
                    }
                }
            }
            GroupCard {
                GroupName(name: "warpedvisions.org", health: Palette.amber)
            } content: {
                ForEach(headed(notes), id: \.heading.line) { section in
                    ItemSection(title: section.heading.displayText, source: "notes/2026-October.md",
                                done: section.items.allSatisfy(\.isDone), onOpenSource: {}) {
                        ForEach(section.items, id: \.line) { ItemRow(item: $0, onToggle: {}) }
                    }
                }
                ItemSection(title: "Ideas", source: "notes/2026-October.md") {
                    ForEach(notes.filter { $0.source == .taggedLine }, id: \.line) {
                        ItemRow(item: $0, context: "warpedvisions.org · notes/2026-October.md")
                    }
                }
                ItemSection(title: "Drafts") {
                    draft("Plain text is the database", days: 4)
                    draft("Leaving Obsidian, a little", days: 75)
                }
            }
            SuggestionCard(text: .suggestion("**essays/winter-book** looks like a project"),
                           why: "Found PLAN.md and 12 chapter-numbered files",
                           choices: [Choice(title: "Not Now") {}, Choice(title: "Treat as Project") {}])
        }
    }

    private func headed(_ items: [Item]) -> [(heading: Item, items: [Item])] {
        items.filter { $0.source == .taggedHeading }.map { heading in
            (heading, items.filter { heading.childLines.contains($0.line) })
        }
    }

    private func draft(_ title: String, days: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(Typeface.ui(13)).foregroundStyle(Palette.text)
            HStack(spacing: 0) {
                Text("posts (")
                DateText(date: .now.addingTimeInterval(-Double(days) * 86_400))
                Text(")")
            }
            .font(Typeface.ui(10.5))
            .foregroundStyle(Palette.faint)
        }
        .padding(.vertical, 5)
        .padding(.leading, 30)
    }
}
#endif
