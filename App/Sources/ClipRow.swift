import AppKit
import ImageIO
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI
import UniformTypeIdentifiers

/// A copy: two lines of it (mono unless it arrived as rich text, so its
/// indents and wraps show), then its age
/// and, in Sage, what the app noticed. A click opens the chips for this
/// copy, the suggested ones on, and the result with a Sage edge; a click on
/// the result shows the original. Nothing changes until Copy.
struct ClipRow: View {
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    let tasks: TasksController
    /// The project the tab is scoped to, which a save goes to.
    let scope: RootPath?
    @Environment(\.friendlyDate) private var dates
    @State private var hovering = false

    private var open: Bool { clipboard.expanded == entry.id }
    /// The trash shows while the pointer's over the tile, and always on an
    /// opened one, so a resting list stays quiet.
    private var showsTrash: Bool { hovering || open || clipboard.hoveredForSnapshot == entry.id }

    var body: some View {
        let target = clipboard.openTarget(entry)
        VStack(alignment: .leading, spacing: 3) {
            if let media = entry.media {
                MediaHeader(media: media, open: open)
                    .padding(.trailing, 20)
                    .padding(.bottom, 2)
                mediaMeta(media)
            } else if let triage = entry.triage {
                // A list to sort reads as its title.
                Text(triage.title ?? "A list to sort")
                    .foregroundStyle(Palette.text)
                    .font(Typeface.body(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 20)
            } else if let map = entry.agents {
                // A map reads as what it holds.
                Text(map.summary)
                    .foregroundStyle(Palette.text)
                    .font(Typeface.body(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 20)
            } else {
                // A link shows as Clean Link leaves it, so toggling the chip shows what it took out.
                // With Q&A on, a lead heading the card shows isn't said twice.
                Text(target.flatMap { if case .link = $0 { clipboard.result(entry) } else { nil } }
                     ?? (entry.qa ? entry.questions?.withoutLeadHeading(entry.original) : nil) ?? entry.original)
                    .font(entry.isRich ? Typeface.body() : Typeface.code())
                    .foregroundStyle(Palette.text)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Clear of the trash.
                    .padding(.trailing, 20)
            }
            if entry.media == nil { HStack(spacing: 0) {
                Text(age)
                    .foregroundStyle(Palette.faint)
                // Questions waiting to be opened; still, as the #p0 dot.
                let dotted = entry.unopened && !Preferences.shared.quietMode
                if dotted {
                    // It stands in for the " · " before the hint.
                    Circle().fill(Palette.terracotta)
                        .frame(width: 5, height: 5)
                        .padding(.horizontal, 5)
                        .accessibilityLabel("Not opened yet")
                }
                if case .link(let url)? = target, let host = url.host() ?? (url.scheme == "mailto" ? "email" : nil) {
                    Text(" · " + host).foregroundStyle(Palette.faint)
                }
                // A copy that offers Q&A is a question list, whatever else it holds.
                if let hint = entry.triage != nil ? "Triage" : entry.agents != nil ? "Agents" : entry.questions != nil ? "Questions" : entry.analysis.hint {
                    if !dotted { Text(" · ").foregroundStyle(Palette.faint) }
                    Text(hint).foregroundStyle(Palette.sage)
                }
                if let sender = entry.agents?.marker.sender ?? entry.triage?.marker.sender {
                    Text(" · from \(sender)").foregroundStyle(Palette.faint).lineLimit(1)
                }
                if let triage = entry.triage {
                    let left = triage.items.indices.count { entry.decided[$0] == nil }
                    Text(" · " + (left == 0 ? "All sorted" : "\(left) to sort")).foregroundStyle(Palette.dim).lineLimit(1)
                }
                // Its annotation named a scope that isn't there, so it's only in All copies.
                if let unfiled = entry.unfiled {
                    Text(" · ").foregroundStyle(Palette.faint)
                    Text("in \(unfiled)?").foregroundStyle(Palette.dim)
                }
                if let madeBy = entry.madeBy {
                    Text(" · from \(madeBy)").foregroundStyle(Palette.faint).lineLimit(1)
                }
            }
            .font(Typeface.meta()) }
            if open {
                if clipboard.savingToPost == entry.id {
                    if entry.media?.image != nil { imageChips.padding(.top, 10) }
                    SaveToPostForm(entry: entry, clipboard: clipboard, tasks: tasks, scope: scope)
                        .padding(.top, 10)
                } else if clipboard.capturing == entry.id {
                    CaptureForm(entry: entry, clipboard: clipboard)
                        .padding(.top, 10)
                } else if clipboard.saving == entry.id {
                    SaveForm(entry: entry, clipboard: clipboard, tasks: tasks, scope: scope)
                        .padding(.top, 10)
                } else {
                    // One block, so it fades in as one when it opens.
                    VStack(alignment: .leading, spacing: 3) { details }
                        .transition(Motion.reveal)
                }
                if let refusal = clipboard.refusal, refusal.id == entry.id {
                    Text(refusal.text.message)
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.terracotta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(open ? Palette.text.opacity(0.04) : .clear, in: .rect(cornerRadius: 8))
        .overlay(alignment: .topTrailing) {
            if showsTrash {
                RemoveButton { withAnimation(Motion.open) { clipboard.remove(entry) } }
                    .padding(.top, 4)
                    .padding(.trailing, 4)
            }
        }
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture { withAnimation(Motion.open) { clipboard.toggleRow(entry) } }
        .contextMenu {
            // Copy, then Remove, as the tile's own controls go; ⌘C beside
            // whichever it does in the mode in view.
            if entry.triage != nil {
                Button("Copy") { clipboard.copy(entry) }
                Button("Copy Summary") { clipboard.copySummary(entry) }
                    .keyboardShortcut("c")
                    .disabled(entry.decided.isEmpty && !entry.notes.values.contains { !$0.isEmpty })
            } else if entry.qa, entry.questions != nil {
                Button("Copy") { clipboard.copy(entry) }
                Button("Copy Answers") { clipboard.copyAnswers(entry) }
                    .keyboardShortcut("c")
                    .disabled(!entry.answers.values.contains { !$0.isEmpty })
            } else {
                Button("Copy") { clipboard.copy(entry) }
                    .keyboardShortcut("c")
                // A file or image that's there to copy (question 13).
                if let media = entry.media,
                   media.image != nil || (media.files.map { !$0.gone } ?? false) {
                    Button("Copy for Claude") { clipboard.copyForClaude(entry) }
                }
                // A Finder file's place: only here since question 19.
                if let files = entry.media?.files {
                    Divider()
                    if !files.gone { Button("Reveal in Finder") { clipboard.revealFiles(entry) } }
                    Button("Copy Path") { clipboard.copyPath(entry) }
                }
            }
            Divider()
            Button("Remove") { withAnimation(Motion.open) { clipboard.remove(entry) } }
        }
    }

    private var age: String {
        let seconds = Date().timeIntervalSince(entry.date)
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(Int(seconds / 60)) min ago" }
        return dates.string(for: entry.date)
    }

    /// An image's or file's line: its age, what it is in Sage, its size
    /// (as the options make it, once opened), where it came from, the post
    /// Save to Post put it in, and a file that's gone.
    private func mediaMeta(_ media: ClipMedia) -> some View {
        let image = media.image
        let made = open ? image.flatMap { $0.made[$0.options] } : nil
        var parts: [Text] = [Text(age).foregroundColor(Palette.faint)]
        switch media {
        case .image(let image): parts.append(Text(image.kind).foregroundColor(Palette.sage))
        case .files: parts.append(Text("File from Finder").foregroundColor(Palette.sage))
        case .tooLarge: parts.append(Text("Image").foregroundColor(Palette.sage))
        }
        if let image {
            parts.append(Text(ClipImage.dimensions(made?.pixels ?? image.pixels)).foregroundColor(Palette.faint))
            parts.append(Text(ClipImage.size(made?.bytes ?? image.bytes)).foregroundColor(Palette.faint))
        }
        if let source = image?.source, case .image = media { parts.append(Text("from \(source)").foregroundColor(Palette.faint)) }
        if let post = entry.savedTo { parts.append(Text("✓ in \(post)").foregroundColor(Palette.moss)) }
        if case .files(let files) = media, files.gone { parts.append(Text("Moved or deleted").foregroundColor(Palette.amber)) }
        if let unfiled = entry.unfiled { parts.append(Text("in \(unfiled)?").foregroundColor(Palette.dim)) }
        return parts.dropFirst().reduce(parts[0]) { Text("\($0)\(Text(" · ").foregroundColor(Palette.faint))\($1)") }
            .font(Typeface.meta())
            .lineLimit(2)
    }

    /// Half Size (a Retina image at 1×) and JPEG, like a text copy's chips.
    @ViewBuilder private var imageChips: some View {
        if let image = entry.media?.image {
            ChipFlow(spacing: 6) {
                if image.canHalve {
                    Chip(title: "Half Size", on: image.half) { clipboard.toggleHalf(entry) }
                        .help("Halve it, as a Retina screenshot shows on screen")
                }
                Chip(title: "JPEG", on: image.jpeg) { clipboard.toggleJPEG(entry) }
                    .help("Smaller, for photos")
            }
        }
    }

    /// An image: its options, then Save to Post… · Open · Copy for Claude ·
    /// Copy. Finder files: Save to Post… on an image file, Copy for Claude ·
    /// Copy, with Reveal in Finder and Copy Path on the right-click
    /// (question 19); a file that's gone has only the right-click's Copy Path.
    @ViewBuilder private var mediaDetails: some View {
        let copy = Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", action: { clipboard.copy(entry) }, help: "Copy (⌘C)")
        // Before Copy (question 17).
        let claude = [Choice(title: clipboard.claudeCopied == entry.id ? "Copied" : "Copy for Claude",
                             help: "Copy it to /tmp/space-command and copy its path, for a Claude Code session") { clipboard.copyForClaude(entry) }]
        let save = clipboard.offersSaveToPost(entry, scope: scope)
            ? [Choice(title: "Save to Post…", help: "Save it into a draft and copy its Markdown") { clipboard.startSaveToPost(entry) }] : []
        switch entry.media {
        case .image?:
            imageChips.padding(.top, 10)
            ChoiceRow(choices: save + [Choice(title: "Open", help: "Open it in Preview") { clipboard.openImage(entry) }] + claude + [copy])
                .padding(.top, 10)
        case .files(let files)?:
            // Reveal in Finder and Copy Path are on the right-click (question 19).
            if !files.gone {
                if files.image != nil { imageChips.padding(.top, 10) }
                ChoiceRow(choices: save + claude + [copy])
                    .padding(.top, 10)
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder private var details: some View {
        if entry.media != nil {
            mediaDetails
        } else if let triage = entry.triage {
            TriageCard(list: triage, entry: entry, clipboard: clipboard)
                .padding(.top, 10)
            let written = entry.decided.values.count { $0 != .drop }
            HStack(spacing: 6) {
                Text(clipboard.planFile(for: entry) == nil ? "Not filed under a project yet, for Plan and Later:"
                     : written > 0 ? "\(written) written to PLAN.md" : "Each choice writes as you pick it. ⌘Z takes it back.")
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .fixedSize(horizontal: false, vertical: true)
                // Filed by hand: it can move while nothing's written (question 39).
                if entry.filedByHand || clipboard.planFile(for: entry) == nil, written == 0 {
                    Menu {
                        ForEach(clipboard.fileUnderChoices, id: \.project) { choice in
                            Button(choice.name) {
                                clipboard.fileUnder(choice.project, entry)
                            }
                        }
                    } label: {
                        Text(entry.project == nil ? "File Under…" : "Move…")
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.sage)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .fixedSize()
                    .help("The project whose PLAN.md Plan and Later write to")
                }
            }
            .padding(.top, 10)
            let summarised = !entry.decided.isEmpty || entry.notes.values.contains { !$0.isEmpty }
            ChoiceRow(choices: [Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", help: "Copy (⌘C)") { clipboard.copy(entry) },
                                Choice(title: clipboard.answersCopied == entry.id ? "Copied" : "Copy Summary",
                                       action: { clipboard.copySummary(entry) }, enabled: summarised, help: "Copy Summary (⌘C)")])
                .padding(.top, 6)
        } else if let map = entry.agents {
            // The chips step aside, as for Q&A: the map is for reading.
            AgentMapList(map: map)
                .padding(.top, 10)
            ChoiceRow(choices: [Choice(title: "Save as Reference", action: { clipboard.startSave(entry) },
                                       help: "Keep this map in the reference file; a newer one replaces it"),
                                Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", action: { clipboard.copy(entry) }, help: "Copy (⌘C)")])
                .padding(.top, 10)
        } else if entry.qa, let questions = entry.questions {
            // Q&A is a view, not a transform: the other chips step aside while it's on.
            qaChip
                .padding(.top, 10)
            QACard(questions: questions, entry: entry, clipboard: clipboard)
                .padding(.top, 10)
            let answered = entry.answers.values.contains { !$0.isEmpty }
            let session = entry.questions?.isMarked == true
                ? [Choice(title: clipboard.sendTitle(entry), action: { clipboard.sendAnswers(entry) },
                          enabled: answered && clipboard.canSendAnswers(entry),
                          help: "The session that asked reads these before your next prompt to it. Needs Space Command for Claude Code.")]
                : []
            // ⌘C does Copy Answers while Q&A is on.
            ChoiceRow(choices: [Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", help: "Copy (⌘C)") { clipboard.copy(entry) }] + session + [
                                Choice(title: clipboard.answersCopied == entry.id ? "Copied" : "Copy Answers",
                                       action: { clipboard.copyAnswers(entry) }, enabled: answered, help: "Copy Answers (⌘C)")])
                .padding(.top, 10)
        } else {
            transforms
        }
    }

    private var qaChip: some View {
        Chip(title: "Q&A", on: entry.qa) {
            clipboard.toggleQA(entry)
        }
    }

    @ViewBuilder private var transforms: some View {
        // Chips turned off in Settings › Clipboard are left out.
        let offered = entry.analysis.offered.filter { !Preferences.shared.hiddenTransforms.contains($0) }
        if !offered.isEmpty || entry.questions != nil {
            // Markdown, Plain and Slack, offered together, are one Format chip
            // where the first sat, every chip staying in view (Scheme B).
            let formats = offered.filter(ClipTransform.formats.contains)
            ChipFlow(spacing: 6) {
                if entry.questions != nil { qaChip }
                ForEach(offered.filter { !formats.dropFirst().contains($0) }, id: \.self) { transform in
                    if transform == formats.first, formats.count > 1 || transform == .markdown {
                        // Named for the format on, or the one a click turns on; a
                        // click while one is on opens the menu.
                        let current = formats.first(where: entry.on.contains)
                        Chip(title: (current ?? transform).title, on: current != nil,
                             menu: current == nil ? nil : { clipboard.formatMenu(entry, offered: formats) }) {
                            clipboard.toggle(transform, on: entry)
                        }
                    } else {
                        // Unindent names its mode, and a click while on steps to the next.
                        Chip(title: transform == .unindent && entry.on.contains(.unindent) ? entry.unindent.title : transform.title,
                             on: entry.on.contains(transform)) {
                            clipboard.toggle(transform, on: entry)
                        }
                    }
                }
            }
            .padding(.top, 10)
            let original = clipboard.showsOriginal.contains(entry.id)
            // Plain text in mono, original and result; a rich copy keeps the
            // body font while its rich form shows, and a Markdown or Plain
            // result made from it is text, so mono.
            let on = entry.on.subtracting(Preferences.shared.hiddenTransforms)
            let richShown = entry.isRich && (original || on.isDisjoint(with: [.markdown, .plain]))
            ClipPreview(text: original ? entry.original : clipboard.result(entry), original: original,
                    mono: !richShown || (!original && on.contains(.verbatim))) {
                clipboard.showsOriginal.formSymmetricDifference([entry.id])
            }
            .padding(.top, 10)
        }
        // A link or a path: Open is the primary, Copy beside it.
        let target = clipboard.openTarget(entry)
        ChoiceRow(choices: [Choice(title: "Save as Reference", help: "Save this copy in a project's reference file") { clipboard.startSave(entry) },
                            Choice(title: "Add as Item", help: "Add this copy as a task or idea") { clipboard.startCapture(entry) },
                            Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", action: { clipboard.copy(entry) }, help: "Copy (⌘C)")]
                  + (target.map { target in [Choice(title: "Open") { clipboard.open(target, with: tasks.opener) }] } ?? []))
            .padding(.top, 10)
    }
}

/// An agent map, opened: each place a quiet heading with its path at the
/// right, then a row per session with the place's colour, its short name,
/// its role, its lane and who it hands work to (docs/design/clipboard.md,
/// Agent map copies; mocks/clipboard-agents.html, A).
struct AgentMapList: View {
    let map: AgentMap

    /// Each place's dot, in turn; `elsewhere` stays Faint.
    static let colours = [Palette.sage, Palette.clay, Palette.oak, Palette.amber, Palette.moss, Palette.terracotta]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(map.places.enumerated()), id: \.offset) { index, place in
                let colour = place.path == nil ? Palette.faint : Self.colours[index % Self.colours.count]
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(place.name.uppercased())
                            .font(Typeface.ui(10.5, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(Palette.dim)
                            .lineLimit(1)
                            .layoutPriority(1)
                        Spacer(minLength: 0)
                        if let path = place.path {
                            Text(path)
                                .font(Typeface.mono(10))
                                .foregroundStyle(Palette.faint)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    ForEach(Array(place.sessions.enumerated()), id: \.offset) { _, session in
                        HStack(alignment: .top, spacing: 7) {
                            Circle().fill(colour)
                                .frame(width: 8, height: 8)
                                .padding(.top, 5)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(Text(place.shortName(session.name)).font(Typeface.ui(12.5, weight: .semibold)).foregroundStyle(Palette.text))\(Text(" · " + session.role).font(Typeface.prose()).foregroundStyle(Palette.dim))")
                                if let lane = session.lane {
                                    Text(lane)
                                        .font(Typeface.ui(11.5))
                                        .foregroundStyle(Palette.dim)
                                }
                                ForEach(Array(session.handoffs.enumerated()), id: \.offset) { _, handoff in
                                    Text("→ \(Text(place.shortName(handoff.to)).fontWeight(.semibold).foregroundStyle(Palette.dim)): \(handoff.what)")
                                        .font(Typeface.meta())
                                        .foregroundStyle(Palette.faint)
                                }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 3)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // A click in the map reads it; it doesn't fold the tile.
        .contentShape(.rect)
        .onTapGesture {}
    }
}

/// The tile's trash: Remove at once, with no confirm, since ⌘Z brings the
/// copy back (docs/design/clipboard.md, Remove from the tile).
struct RemoveButton: View {
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "trash")
                .font(.system(size: 12))
                .foregroundStyle(hovering ? Palette.text : Palette.dim)
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Remove")
        .accessibilityLabel("Remove")
    }
}
