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
    func sections(of site: HugoSite) -> [HugoNewPost.Section] { Self.sections(of: site) }

    func layout(of site: HugoSite) -> HugoNewPost.Layout { Self.layout(of: site) }

    static func sections(of site: HugoSite) -> [HugoNewPost.Section] {
        let prefix = (site.ref.path.isEmpty ? "" : site.ref.path + "/") + site.contentDir + "/"
        let sections = HugoNewPost.sections(of: site.posts.map { String($0.file.path.dropFirst(prefix.count)) })
        return sections.isEmpty ? [HugoNewPost.Section(path: "posts", bundles: false)] : sections
    }

    static func layout(of site: HugoSite) -> HugoNewPost.Layout {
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
    /// draft is written: then it shows at the top of Drafts and opens in
    /// its editor.
    func createPost(_ title: String, section: String, bundle: Bool, in site: HugoSite) async -> HugoError? {
        let inside = HugoNewPost.path(section: section, slug: HugoNewPost.slug(title), bundle: bundle)
        let relative = site.contentDir + "/" + inside
        let file = RootPath(root: site.ref.root, path: site.ref.path.isEmpty ? relative : site.ref.path + "/" + relative)
        // Before `hugo` runs, so a read-only beta doesn't make a draft it can't save.
        if let reason = library.writeRefusal() { return HugoError(line: reason) }
        let text: String
        let log = PreviewLog(site: site.name)
        log.begin("New post \(inside)", folder: folderURL(of: site).path(percentEncoded: false))
        if let path = await preview.hugoPATH(logging: log) {
            switch await Self.hugoNew(inside, in: folderURL(of: site), site: site.name, path: path, version: preview.version, log: log) {
            case .success(let made): text = HugoNewPost.adjusted(made, title: title)
            case .failure(let error): return error
            }
        } else {
            log.note("Writing the draft without hugo.")
            text = written(title, section: section, in: site)
        }
        if let refused = await library.perform("New Post", [FileChange(file, .create(text))]) {
            return HugoError(line: RefusalText(refused, rootName: { _ in nil })?.message ?? "Couldn't create \(relative).")
        }
        composing = nil
        opener.open(file)
        return nil
    }

    /// A blog's new post, relative to its root: beside the newest post, in
    /// its folder (a year folder included), named from the title, by day
    /// when the blog's posts are (question 154).
    func blogPostFile(_ title: String, in site: HugoSite) -> RootPath {
        // Jekyll's and Hexo's drafts folder, named from the title as `jekyll draft` and `hexo new draft` do.
        if site.system.staticKind != nil || site.system == .astro, let drafts = site.draftsFolder {
            let stem = StaticBlog.fileStem(fromTitle: title)
            return RootPath(root: site.ref.root, path: drafts + "/" + (stem.isEmpty ? "untitled" : stem) + ".md")
        }
        // Beside a folder post (`blog/rye-week/index.md`) is in `blog/`.
        let folder = site.posts.first.map { post -> String in
            let parent = (post.file.path as NSString).deletingLastPathComponent
            return PostImages.isBundle(post.file.path) ? (parent as NSString).deletingLastPathComponent : parent
        } ?? site.ref.path
        let name = MarkdownBlog.fileName(title: title, day: Self.today(), namedDays: site.namedDays)
        return RootPath(root: site.ref.root, path: folder.isEmpty ? name : folder + "/" + name)
    }

    func exists(_ file: RootPath) -> Bool {
        url(of: file).map { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) } ?? false
    }

    /// Create Post on a blog: one file, as a draft, through the Writer, so
    /// ⌘Z takes it away. Nothing runs.
    func createBlogPost(_ title: String, in site: HugoSite) async -> HugoError? {
        if let reason = library.writeRefusal() { return HugoError(line: reason) }
        let file = blogPostFile(title, in: site)
        let newest = site.posts.first.flatMap { url(of: $0.file) }
            .flatMap { (try? Data(contentsOf: $0)).flatMap { String(data: $0, encoding: .utf8) } }
        let text: String
        if site.system == .astro {
            // Every field its newest post has (question 9).
            text = Astro.newPost(title: title, newest: newest, day: Self.today(), dateKey: site.dateKey, usesDraft: site.usesDraft)
        } else if let kind = site.system.staticKind {
            // Hexo's `scaffolds/draft.md`, when the site has one; nothing of Hexo runs.
            let scaffold = kind == .hexo
                ? (try? Data(contentsOf: folderURL(of: site).appending(path: "scaffolds/draft.md"))).flatMap { String(data: $0, encoding: .utf8) }
                : nil
            text = StaticBlog.newDraft(title: title, kind: kind, scaffold: scaffold, date: Self.now())
        } else {
            text = MarkdownBlog.draft(title: title, newest: newest, usesPublished: site.usesPublished)
        }
        if let refused = await library.perform("New Post", [FileChange(file, .create(text))]) {
            return HugoError(line: RefusalText(refused, rootName: { _ in nil })?.message ?? "Couldn't create \(file.path).")
        }
        composing = nil
        opener.open(file)
        return nil
    }

    /// "2026-11-07 14:25:00", as Hexo's scaffolds fill `{{ date }}`.
    static func now() -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return format.string(from: .now)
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

    /// What stopped a new post: `hugo`'s report, or the Writer's refusal (no report).
    struct HugoError: Error {
        var line: String
        var report: HugoReport?
    }

    /// `hugo new content <inside>` in the site's folder, into a scratch
    /// content folder, so the site is untouched until the Writer makes the
    /// file. Returns the text it made. Its output goes in the site's log,
    /// as a Preview start's does.
    private nonisolated static func hugoNew(_ inside: String, in folder: URL, site: String, path: String, version: String?,
                                            log: PreviewLog) async -> Result<String, HugoError> {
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
            let folderPath = folder.path(percentEncoded: false)
            let logPath = HugoPreview.log(of: site).path(percentEncoded: false)
            log.note("Running: \(command)")
            do {
                try process.run()
            } catch {
                log.note("Couldn't run it: \(error.localizedDescription)")
                return .failure(HugoError(line: error.localizedDescription, report: .unrun(
                    .newPost, site: site, folder: folderPath, command: command, error: error.localizedDescription,
                    date: .now, log: logPath, version: version)))
            }
            // Its whole tree, then SIGKILL to what ignores SIGTERM.
            let pid = process.processIdentifier
            let timeout = DispatchWorkItem { ServerProcesses.stop(pid) }
            DispatchQueue.global().asyncAfter(deadline: .now() + 30, execute: timeout)
            let said = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            timeout.cancel()
            log.append(Data(said.utf8))
            log.note("hugo new \(HugoLog.ending(status: process.terminationStatus, signalled: process.terminationReason == .uncaughtSignal)).")
            let made = (try? Data(contentsOf: scratch.appending(path: inside))).flatMap { String(data: $0, encoding: .utf8) }
            guard process.terminationStatus == 0, let made else {
                return .failure(HugoError(line: HugoServer.errorLine(in: said, folder: folderPath) ?? "hugo couldn't make the post.",
                                          report: .failed(.newPost, site: site, folder: folderPath, command: command, output: said,
                                                          status: process.terminationStatus,
                                                          signalled: process.terminationReason == .uncaughtSignal,
                                                          date: .now, log: logPath, version: version,
                                                          hints: [HugoThemes.hint(site: folder)].compactMap(\.self))
                                              .withRemovedHints(site: folder)))
            }
            return .success(made)
        }.value
    }
}

/// New post, at the top of a site's Drafts, in the edit card
/// (docs/design/tasks.md, Inline edits share one card): "New post in w42 ›
/// posts ▾", the title, the file it will make in mono, then Cancel and
/// Create Post. The destination's menu picks the section, then Folder or
/// Single file. Return writes it, Esc cancels; a file that's already there
/// rings the field Amber, says so, and Return waits.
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

    #if DEBUG
    /// `--new-post`: a title typed, "Sidebars, revisited" or `--new-post-title`'s.
    static let fixture: String? = {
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
        let name = current.path.isEmpty ? site.contentDir : current.path
        let ready = !slug.isEmpty && !taken && !working
        let file = Text(path).font(Typeface.code(byMeta: true))
        EditCard(action: "New post in", destination: Text("\(site.name) › \(name)"),
                 choose: { menu(sections: sections, current: current, folders: folders).popUp(below: $0) },
                 chooseHelp: "Choose the section, and Folder or Single file",
                 note: taken ? Text("\(file) is already there.")
                     : working ? Text("Creating \(file)…") : Text("Makes \(file) as a draft, with hugo new."),
                 warns: taken, verb: "Create Post", canSubmit: ready,
                 cancel: { posts.composing = nil }, submit: { if ready { create(current, folders) } },
                 field: AnyView(CardField(text: $title, placeholder: "Title", focus: focus, label: "New post title in \(site.name)",
                                          warns: taken,
                                          onSubmit: { _ in if ready { create(current, folders) } },
                                          onCancel: { posts.composing = nil })
                     .onChange(of: title) { problem = nil }),
                 extra: problem.map { problem in AnyView(problemLine(problem)) })
            .onAppear {
                #if DEBUG
                if let fixture = Self.fixture { title = fixture }
                #endif
            }
    }

    /// Why `hugo new` didn't make it: Preview's one line and Details, in Dim,
    /// as under the header, or the error in Terracotta.
    @ViewBuilder private func problemLine(_ problem: PostsController.HugoError) -> some View {
        if let report = problem.report {
            HugoErrorLine(report: report, site: site, posts: posts, state: state)
                .font(Typeface.prose())
                .foregroundStyle(Palette.dim)
        } else {
            Text(problem.line)
                .font(Typeface.prose())
                .foregroundStyle(Palette.terracotta)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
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

/// New post on a blog: a title, and the file it makes under it, beside the
/// newest post. Return writes it, Esc cancels; a file that's already
/// there rings the field Amber, as on a Hugo site.
struct BlogPostRow: View {
    let site: HugoSite
    let posts: PostsController
    @State private var title = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let file = posts.blogPostFile(trimmed.isEmpty ? "untitled" : trimmed, in: site)
        // Inside the site's own folder (an Eleventy or Astro blog's site, not its blog folder).
        let top = site.buildRef.path
        let inside = top.isEmpty ? file.path : String(file.path.dropFirst(top.count + 1))
        let taken = !trimmed.isEmpty && posts.exists(file)
        let ready = !trimmed.isEmpty && !taken && !working
        let shown = Text(inside).font(Typeface.code(byMeta: true))
        EditCard(action: "New post in", destination: Text(site.name),
                 note: taken ? Text("\(shown) is already there.")
                     : working ? Text("Creating \(shown)…")
                     // An Astro collection with no drafts publishes it on the next build (question 9).
                     : site.usesDraft ? Text("Makes \(shown) as a draft.") : Text("Makes \(shown). It goes live on the next build."),
                 warns: taken, verb: "Create Post", canSubmit: ready,
                 cancel: { posts.composing = nil }, submit: { if ready { create(trimmed) } },
                 field: AnyView(CardField(text: $title, placeholder: "Title", focus: 0, label: "New post title in \(site.name)",
                                          warns: taken,
                                          onSubmit: { _ in if ready { create(trimmed) } },
                                          onCancel: { posts.composing = nil })
                     .onChange(of: title) { problem = nil }),
                 extra: problem.map { problem in
                     AnyView(Text(problem).font(Typeface.prose()).foregroundStyle(Palette.terracotta)
                         .fixedSize(horizontal: false, vertical: true))
                 })
            .onAppear {
                #if DEBUG
                if let fixture = NewPostRow.fixture { title = fixture }
                #endif
            }
    }

    private func create(_ title: String) {
        guard !working else { return }
        working = true
        Task {
            problem = await posts.createBlogPost(title, in: site)?.line
            working = false
        }
    }
}

/// Settings › Sites' New posts, per Hugo site: Match each section,
/// Folders, or Single files.
struct NewPostLayoutPicker: View {
    let site: HugoSite
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        Picker("New posts", selection: Binding(
            get: { PostsController.layout(of: site) },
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
}

/// A post's front matter beyond what its row says, as label and value
/// pairs, never raw YAML or TOML: the detail card's rows.
@MainActor
enum PostFields {
    /// Every field but what the row already says: title, date, draft and the
    /// note. The post detail's card shows them as rows too.
    static func of(_ post: Post, in site: HugoSite, posts: PostsController) -> [(label: String, value: String)] {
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
}
