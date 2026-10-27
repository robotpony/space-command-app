import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// New post (docs/design/posts.md, Finishing Phase 11): + on a site's
/// header opens a row at the top of its Drafts. With `hugo`, `hugo new
/// content` makes the text from the site's archetype, into a scratch
/// content folder so the site isn't touched; without it, the app writes the
/// front-matter. Either way the Writer creates the file, so ⌘Z removes it
/// (and its folder) while it's unchanged.
extension PostsController {
    /// The site's folder on disk.
    func folderURL(of site: HugoSite) -> URL {
        URL(filePath: library.folder(of: site.ref))
    }

    /// The sections its posts sit in, newest post's first.
    func sections(of site: HugoSite) -> [HugoNewPost.Section] {
        let prefix = (site.ref.path.isEmpty ? "" : site.ref.path + "/") + site.contentDir + "/"
        let sections = HugoNewPost.sections(of: site.posts.map { String($0.file.path.dropFirst(prefix.count)) })
        return sections.isEmpty ? [HugoNewPost.Section(path: "posts", bundles: false)] : sections
    }

    func layout(of site: HugoSite) -> HugoNewPost.Layout {
        Preferences.shared.newPostLayouts[site.ref].flatMap(HugoNewPost.Layout.init(rawValue:)) ?? .matchSection
    }

    /// Whether a new post in `section` is a folder, by the site's layout.
    func bundles(_ section: HugoNewPost.Section, in site: HugoSite) -> Bool {
        switch layout(of: site) {
        case .matchSection: section.bundles
        case .folders: true
        case .singleFiles: false
        }
    }

    /// The new post's file, relative to the site: `content/posts/stew.md`.
    func newPostPath(_ title: String, section: String, bundle: Bool, in site: HugoSite) -> String {
        site.contentDir + "/" + HugoNewPost.path(section: section, slug: HugoNewPost.slug(title), bundle: bundle)
    }

    func exists(_ path: String, in site: HugoSite) -> Bool {
        FileManager.default.fileExists(atPath: folderURL(of: site).appending(path: path).path(percentEncoded: false))
    }

    /// Create Draft. Returns what went wrong, for the row, or nil once the
    /// draft is written: then it shows at the top of Drafts, expanded, and
    /// opens in its editor.
    func createPost(_ title: String, section: String, bundle: Bool, in site: HugoSite) async -> HugoError? {
        let inside = HugoNewPost.path(section: section, slug: HugoNewPost.slug(title), bundle: bundle)
        let relative = site.contentDir + "/" + inside
        let file = RootPath(root: site.ref.root, path: site.ref.path.isEmpty ? relative : site.ref.path + "/" + relative)
        // Before `hugo` runs, so a read-only beta doesn't make a draft it can't save.
        if let reason = library.readOnly() { return HugoError(line: reason) }
        let text: String
        if let path = await preview.hugoPATH() {
            switch await Self.hugoNew(inside, in: folderURL(of: site), path: path, log: HugoPreview.log(of: site.name)) {
            case .success(let made): text = HugoNewPost.adjusted(made, title: title)
            case .failure(let error): return error
            }
        } else {
            text = written(title, section: section, in: site)
        }
        if let refused = await library.perform("New Post", [FileChange(file, .create(text))]) {
            return HugoError(line: RefusalText(refused, rootName: { _ in nil })?.message ?? "Couldn't create \(relative).")
        }
        composing = nil
        expanded = file
        opener.open(file)
        return nil
    }

    /// The draft the app writes without `hugo`, in the archetype's format,
    /// or its newest post's.
    private func written(_ title: String, section: String, in site: HugoSite) -> String {
        let folder = folderURL(of: site)
        func read(_ path: String) -> String? {
            (try? Data(contentsOf: folder.appending(path: path))).flatMap { String(data: $0, encoding: .utf8) }
        }
        let archetype = HugoNewPost.archetypeCandidates(section: section).lazy.compactMap(read).first
        let newest = site.posts.first.flatMap { url(of: $0.file) }
            .flatMap { (try? Data(contentsOf: $0)).flatMap { String(data: $0, encoding: .utf8) } }
        return HugoNewPost.draft(title: title, date: .now, format: HugoNewPost.format(archetype: archetype, post: newest),
                                 archetype: archetype)
    }

    /// What stopped a new post: `hugo`'s error, with whether the command or
    /// the site failed, or the Writer's refusal (no failure).
    struct HugoError: Error {
        var line: String
        var failure: HugoServer.Failure?
    }

    /// `hugo new content <inside>` in the site's folder, into a scratch
    /// content folder, so the site is untouched until the Writer makes the
    /// file. Returns the text it made. Its output replaces the site's log,
    /// as a Preview start's does.
    private nonisolated static func hugoNew(_ inside: String, in folder: URL, path: String,
                                            log: URL) async -> Result<String, HugoError> {
        await Task.detached {
            let scratch = FileManager.default.temporaryDirectory.appending(path: "space-command-new-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: scratch) }
            // `hugo` refuses a content folder that isn't there.
            try? FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
            let process = Process()
            process.executableURL = URL(filePath: "/usr/bin/env")
            process.arguments = ["hugo", "new", "content", inside, "--contentDir", scratch.path(percentEncoded: false)]
            process.currentDirectoryURL = folder
            var environment = ProcessInfo.processInfo.environment
            environment["PATH"] = path
            process.environment = environment
            process.standardInput = FileHandle.nullDevice
            let output = Pipe()
            process.standardOutput = output
            process.standardError = output
            let command = "hugo new content \(inside)"
            func write(_ said: String) {
                try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? Data("\(Date.now.formatted(.iso8601)) \(command)\nin \(folder.path(percentEncoded: false))\n\n\(said)".utf8)
                    .write(to: log)
            }
            do {
                try process.run()
            } catch {
                write(error.localizedDescription + "\n")
                return .failure(HugoError(line: error.localizedDescription, failure: .command))
            }
            let timeout = DispatchWorkItem { process.terminate() }
            DispatchQueue.global().asyncAfter(deadline: .now() + 30, execute: timeout)
            let said = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            timeout.cancel()
            write(said)
            let made = (try? Data(contentsOf: scratch.appending(path: inside))).flatMap { String(data: $0, encoding: .utf8) }
            guard process.terminationStatus == 0, let made else {
                return .failure(HugoError(line: HugoServer.errorLine(in: said, folder: folder.path(percentEncoded: false))
                    ?? "hugo couldn't make the post.",
                    failure: HugoServer.failure(status: process.terminationStatus, output: said)))
            }
            return .success(made)
        }.value
    }
}

/// The new-post row, at the top of a site's Drafts, in Add Task's shape
/// (docs/design/posts.md, New post's row, redesigned): a dashed ring, the
/// system's field (focused) with the section as a chip at its end, and the
/// file it will make under it in Faint mono. The chip's menu picks the
/// section, then Folder or Single file. Return writes it, Esc cancels; a
/// file that's already there turns the ring Amber, and Return waits.
struct NewPostRow: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    @State private var title = ""
    @State private var section = 0
    /// This post's Folder / Single file, where it differs from the section's habit.
    @State private var bundle: Bool?
    @State private var working = false
    @State private var problem: PostsController.HugoError?
    @State private var focus = 0
    @State private var chipWidth: CGFloat = 0
    @State private var hovering = false

    #if DEBUG
    /// `--new-post`: a title typed, "Sidebars, revisited" or `--new-post-title`'s.
    private static let fixture: String? = {
        let arguments = CommandLine.arguments
        guard arguments.contains("--new-post") else { return nil }
        return arguments.firstIndex(of: "--new-post-title").flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
            ?? "Sidebars, revisited"
    }()
    #endif

    var body: some View {
        let sections = posts.sections(of: site)
        let current = sections[min(section, sections.count - 1)]
        let folders = bundle ?? posts.bundles(current, in: site)
        let slug = HugoNewPost.slug(title)
        let path = posts.newPostPath(slug.isEmpty ? "untitled" : title, section: current.path, bundle: folders, in: site)
        let taken = !slug.isEmpty && posts.exists(path, in: site)
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .strokeBorder(Palette.sage, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2]))
                .frame(width: 10, height: 10)
                .padding(.top, 6)
                .padding(.leading, 2.5)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                NewTaskField(text: $title, placeholder: "Title", trailing: chipWidth + 6, focus: focus,
                             label: "New post title in \(site.name)",
                             onSubmit: { _ in if !slug.isEmpty && !taken { create(current, folders) } },
                             onCancel: { posts.composing = nil })
                    .frame(height: Typeface.scaled(22))
                    .overlay {
                        // The system's ring can't be tinted: a clash draws its own.
                        if taken {
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(Palette.amber, lineWidth: 2)
                                .allowsHitTesting(false)
                        }
                    }
                    .overlay(alignment: .trailing) {
                        chip(current.path.isEmpty ? site.contentDir : current.path,
                             sections: sections, current: current, folders: folders)
                            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { chipWidth = $0 }
                            // Capped from outside, so the chip is only as wide as it reads, and
                            // the field keeps the rest of its room and its clicks.
                            .frame(maxWidth: 150, alignment: .trailing)
                            .padding(.trailing, 3)
                    }
                    .onChange(of: title) { problem = nil }
                if taken {
                    (Text(path).font(Typeface.code(byMeta: true)) + Text(" already exists."))
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.amber)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                } else if let problem, let failure = problem.failure {
                    // `hugo` failed: Preview's way out, in Dim, as under the header.
                    Text(PreviewNote.failed(problem.line, failure))
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.dim)
                        .tint(Palette.sage)
                        .lineLimit(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .environment(\.openURL, PreviewNote.links(for: site, state: state))
                } else if let problem {
                    Text(problem.line)
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.terracotta)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                } else {
                    Text(working ? "Creating \(path)…" : path)
                        .font(Typeface.code(byMeta: true))
                        .foregroundStyle(Palette.faint)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
        .onAppear {
            #if DEBUG
            if let fixture = Self.fixture { title = fixture }
            #endif
        }
    }

    /// The section, as Add Task's destination chip; its menu lists the
    /// sections, then Folder and Single file, each group checked.
    private func chip(_ name: String, sections: [HugoNewPost.Section], current: HugoNewPost.Section,
                      folders: Bool) -> some View {
        HStack(spacing: 2) {
            Text(name)
                .font(Typeface.meta())
                .lineLimit(1)
                .truncationMode(.middle)
            Chevron()
                .stroke(style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                .frame(width: 12, height: 12)
        }
        .foregroundStyle(hovering ? Palette.text : Palette.dim)
        .padding(.horizontal, 5)
        .frame(height: Typeface.scaled(16))
        .background(Palette.overlay, in: .rect(cornerRadius: 4))
        .frame(minHeight: 22)
        .fixedSize(horizontal: false, vertical: true)
        .overlay(ClickTarget(toolTip: "Choose where it goes", opensMenu: true, onHover: { hovering = $0 }) {
            menu(sections: sections, current: current, folders: folders).popUp(below: $0, trailing: true)
        })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Section: \(name)")
        .accessibilityAddTraits(.isButton)
    }

    private func menu(sections: [HugoNewPost.Section], current: HugoNewPost.Section, folders: Bool) -> NSMenu {
        let menu = NSMenu()
        for (index, option) in sections.enumerated() {
            let item = ClosureMenuItem(title: option.path.isEmpty ? site.contentDir : option.path) {
                section = index
                bundle = nil
                problem = nil
                focus += 1
            }
            item.state = option == current ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        for folder in [true, false] {
            let item = ClosureMenuItem(title: folder ? "Folder" : "Single file") {
                bundle = folder
                problem = nil
                focus += 1
            }
            item.state = folder == folders ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    private func create(_ section: HugoNewPost.Section, _ folders: Bool) {
        guard !working else { return }
        working = true
        problem = nil
        Task {
            problem = await posts.createPost(title.trimmingCharacters(in: .whitespacesAndNewlines), section: section.path,
                                             bundle: folders, in: site)
            working = false
        }
    }
}

/// Site Info's New posts: Match each section, Folders, or Single files.
struct NewPostLayoutPicker: View {
    let site: HugoSite
    let posts: PostsController
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        Picker("New posts", selection: Binding(
            get: { posts.layout(of: site) },
            set: { prefs.newPostLayouts[site.ref] = $0 == .matchSection ? nil : $0.rawValue }
        )) {
            Text("Match each section").tag(HugoNewPost.Layout.matchSection)
            Text("Folders").tag(HugoNewPost.Layout.folders)
            Text("Single files").tag(HugoNewPost.Layout.singleFiles)
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
    }

    /// "posts/ uses folders, notes/ uses single files", for Match each section.
    static func habits(_ sections: [HugoNewPost.Section]) -> String {
        sections.map { "\($0.path.isEmpty ? "the top" : $0.path + "/") uses \($0.bundles ? "folders" : "single files")" }
            .joined(separator: ", ")
    }
}

/// The post's ⓘ: its path, and the front-matter the row doesn't show, as
/// label and value pairs, never raw YAML or TOML.
struct PostInfoView: View {
    let post: Post
    let site: HugoSite
    let posts: PostsController
    @State private var fields: [(label: String, value: String)] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            row("File") {
                Button(post.file.path) {
                    if let url = posts.url(of: post.file) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
                .buttonStyle(.plain)
                .font(Typeface.code(byMeta: true))
                .multilineTextAlignment(.leading)
                .help("Show in Finder")
            }
            ForEach(fields, id: \.label) { field in
                row(field.label) {
                    Text(field.value)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        }
        .font(Typeface.prose())
        .foregroundStyle(Palette.text)
        .padding(14)
        .frame(width: 300, alignment: .leading)
        .task { fields = Self.fields(of: post, in: site, posts: posts) }
    }

    /// Every field but what the row already says: title, date, draft and the
    /// note. The post detail's card shows them as rows too.
    static func fields(of post: Post, in site: HugoSite, posts: PostsController) -> [(label: String, value: String)] {
        guard let url = posts.url(of: post.file), let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8), let frontMatter = FrontMatter(MarkdownDocument(text)) else { return [] }
        let shown: Set<String> = ["title", "date", "draft", site.noteField]
        return frontMatter.fields.compactMap { field in
            guard !shown.contains(field.key) else { return nil }
            let value = field.list?.joined(separator: ", ") ?? field.value
            guard !value.isEmpty, value != "[]" else { return nil }
            let words = field.key.replacingOccurrences(of: "_", with: " ")
            return (words.prefix(1).uppercased() + words.dropFirst(), value)
        }
    }

    private func row(_ label: String, @ViewBuilder value: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .foregroundStyle(Palette.dim)
                .lineLimit(1)
                .frame(width: 80, alignment: .leading)
            value()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
