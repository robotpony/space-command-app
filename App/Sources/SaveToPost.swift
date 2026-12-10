import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// Save to Post (docs/design/clipboard.md › Images, files and Save to
/// Post): an image copy saved into a draft, where the site's own posts keep
/// their images, and its Markdown copied, arriving as the next copy. One
/// ⌘Z takes it back, with Make It a Folder Post when that went first.
/// Nothing is uploaded, and no site script runs.
extension ClipboardController {
    /// A draft an image can go in.
    struct PostChoice: Hashable {
        var site: HugoSite
        var post: Post
    }

    /// The drafts Save to Post offers: the scope's sites' (every site's in
    /// All copies), the post in focus leading, then the most recently edited.
    func postChoices(scope: RootPath?, isFocus: (RootPath) -> Bool) -> [PostChoice] {
        let sites = (library.snapshot?.sites ?? []).filter { site in
            guard let scope else { return true }
            return scope.contains(site.ref) || filed(site.ref) == scope
        }
        let choices = sites.flatMap { site in site.drafts.map { PostChoice(site: site, post: $0) } }
        return choices.sorted { a, b in
            let (fa, fb) = (isFocus(a.post.file), isFocus(b.post.file))
            if fa != fb { return fa }
            return (a.post.modified ?? .distantPast) > (b.post.modified ?? .distantPast)
        }
    }

    /// Whether Save to Post is offered on this copy, in this scope.
    func offersSaveToPost(_ entry: Entry, scope: RootPath?) -> Bool {
        entry.media?.image != nil && !postChoices(scope: scope, isFocus: { _ in false }).isEmpty
    }

    /// A site's image rule: Settings › Sites' own, else what its posts show,
    /// else its system's default; with where it came from, for the card.
    func imageRule(for site: HugoSite) -> (rule: String, learned: Bool, setting: Bool, bundles: Bool) {
        let learned = learnedRule(site)
        let setting = Preferences.shared.imageFolders[site.ref]
        let rule = PostImages.siteRule(setting: setting, learned: learned.rule, fallback: Self.defaultRule(site))
        return (rule, learned.rule != nil, setting.map { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? false,
                learned.bundles || site.system == .hugo && rule.isEmpty)
    }

    /// A site's rule with nothing to learn from: Hugo's `static/images/<slug>/`,
    /// Jekyll's `assets/images/<slug>/`, Hexo's post asset folder (beside
    /// the post) or `source/images/<slug>/`, a blog's `images/<slug>/`.
    static func defaultRule(_ site: HugoSite) -> String {
        switch site.system {
        case .hugo: PostImages.hugoDefault
        case .markdown, .eleventy: PostImages.markdownDefault
        // Beside the post, in the collection's folder.
        case .astro: ""
        case .jekyll: PostImages.jekyllDefault
        case .hexo: site.postAssets ? "" : PostImages.hexoDefault
        }
    }

    func learnedRule(_ site: HugoSite) -> (rule: String?, bundles: Bool) {
        Self.learnedRule(site, url: url(of:))
    }

    /// What a site's newest posts show, read from their files (30 at most)
    /// and kept until one changes. Settings › Sites shows it too.
    static func learnedRule(_ site: HugoSite, url: (RootPath) -> URL?) -> (rule: String?, bundles: Bool) {
        let posts = Array(site.posts.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }.prefix(30))
        let stamp = posts.compactMap(\.modified).max() ?? .distantPast
        if let kept = learnedRules[site.ref], kept.stamp == stamp, kept.count == site.posts.count { return (kept.rule, kept.bundles) }
        let texts = posts.compactMap { post -> PostImages.PostText? in
            guard let file = url(post.file), let body = try? String(contentsOf: file, encoding: .utf8) else { return nil }
            return PostImages.PostText(path: post.file.path, body: body)
        }
        let rule = PostImages.learn(from: texts)
        let bundles = site.system == .hugo && PostImages.usesBundles(site.posts.map(\.file.path))
        learnedRules[site.ref] = (stamp, site.posts.count, rule, bundles)
        return (rule, bundles)
    }

    /// Each site's learned rule, by when its newest post changed and how many it has.
    private static var learnedRules: [RootPath: (stamp: Date, count: Int, rule: String?, bundles: Bool)] = [:]

    /// What Save to Post would do: the image's file, the Markdown, and the
    /// post's new place when it's made a folder post first.
    struct SavePlan: Equatable {
        var image: RootPath
        var markdown: String
        /// The post as a folder post (`on-notebooks/index.md`), when Make It a Folder Post is on.
        var folderPost: RootPath?
        var rule: String
    }

    /// Whether the card offers Make It a Folder Post: a single-file post on
    /// a Hugo site whose posts are page bundles. Never on a plain blog.
    func offersFolderPost(_ choice: PostChoice) -> Bool {
        choice.site.system == .hugo && !PostImages.isBundle(choice.post.file.path) && imageRule(for: choice.site).bundles
    }

    /// The name the card starts with: the post's slug and the first free number.
    func suggestedName(_ choice: PostChoice, image: ClipImage, folderPost: Bool) -> String {
        let slug = PostImages.slug(of: choice.post.file.path)
        guard let plan = plan(choice, image: image, name: slug, alt: "", folderPost: folderPost),
              let folder = url(of: RootPath(root: plan.image.root, path: (plan.image.path as NSString).deletingLastPathComponent)) else {
            return slug + "-1"
        }
        let taken = Set(((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).map { $0.lowercased() })
        return PostImages.suggestedName(slug: slug, ext: image.ext, taken: taken)
    }

    func plan(_ choice: PostChoice, image: ClipImage, name: String, alt: String, folderPost: Bool) -> SavePlan? {
        guard let fileName = PostImages.fileName(name, ext: image.ext) else { return nil }
        let hugo = choice.site.system == .hugo
        var rule = imageRule(for: choice.site).rule
        let moving = folderPost && offersFolderPost(choice)
        let postPath = moving ? PostImages.folderPost(choice.post.file.path) : choice.post.file.path
        // A single-file Hugo post has no folder of its own to put an image beside.
        if hugo, !PostImages.isBundle(postPath), rule.isEmpty { rule = PostImages.hugoDefault }
        let placed = choice.site.postAssets && rule.isEmpty
            // Hexo's post asset folder: `_posts/<slug>/`, linked by name.
            ? PostImages.assetFolderPlacement(of: fileName, post: postPath)
            : PostImages.placement(of: fileName, post: postPath, rule: moving ? "" : rule,
                                   site: choice.site.ref.path, staticDir: hugo ? "static" : choice.site.system == .hexo ? choice.site.staticDir : "")
        return SavePlan(image: RootPath(root: choice.post.file.root, path: placed.file),
                        markdown: PostImages.markdown(alt: alt, link: placed.link),
                        folderPost: moving ? RootPath(root: choice.post.file.root, path: postPath) : nil,
                        rule: moving ? "" : rule)
    }

    func startSaveToPost(_ entry: Entry) {
        refusal = nil
        capturing = nil
        saving = nil
        savingToPost = entry.id
    }

    /// Save to Post: the image (as its options make it) into the post's
    /// place, after moving a single file into its folder when asked, as one
    /// write; then its Markdown, copied and listed as the next copy.
    func saveToPost(_ entry: Entry, choice: PostChoice, plan: SavePlan) {
        guard let image = entry.media?.image,
              let made = ClipImage.render(image.url, type: image.type, pixels: image.pixels, options: image.options) else {
            refusal = (entry.id, RefusalText(message: "Couldn't read the image to save it."))
            return
        }
        var changes: [FileChange] = []
        if let moved = plan.folderPost {
            guard let url = url(of: choice.post.file), let bytes = try? Data(contentsOf: url) else {
                refusal = (entry.id, RefusalText(message: "Couldn't read \((choice.post.file.path as NSString).lastPathComponent) to make it a folder post."))
                return
            }
            changes += [FileChange(choice.post.file, .remove), FileChange(moved, .createData(bytes))]
        }
        changes.append(FileChange(plan.image, .createData(made.data)))
        refusal = nil
        let id = entry.id
        let title = choice.post.title
        Task {
            if let refused = await library.perform("Save to Post", changes) {
                if let message = RefusalText(refused, rootName: { _ in nil }) { refusal = (id, message) }
                return
            }
            savingToPost = nil
            expanded = nil
            if let at = entries.firstIndex(where: { $0.id == id }) { entries[at].savedTo = title }
            // The Markdown, as the next copy: on the clipboard and at the top.
            writeOwn(plan.markdown, project: entry.project)
            var copy = Entry(text: plan.markdown, project: entry.project)
            copy.madeBy = "Save to Post"
            add(copy)
            let undoID = UUID()
            triageUndos.append((undoID, .now))
            // Weakly: the undo list outlives any one copy.
            library.recordAppSide(withWrite: true) { [weak self] in
                guard let self else { return }
                triageUndos.removeAll { $0.id == undoID }
                if let at = entries.firstIndex(where: { $0.id == id }) { entries[at].savedTo = nil }
            }
        }
    }
}

/// An image or Finder files on a tile: the thumbnail (up to 110 pt tall,
/// its shape kept; full width once opened), or the file's icon, name and path.
struct MediaHeader: View {
    let media: ClipMedia
    let open: Bool

    var body: some View {
        switch media {
        case .image(let image):
            thumbnail(image)
        case .files(let files):
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: files.urls.first?.path ?? "/"))
                        .resizable()
                        .frame(width: 28, height: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(files.name)
                            .font(Typeface.body())
                            .foregroundStyle(Palette.text)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(files.urls.first.map { WelcomeView.abbreviated($0) } ?? "")
                            .font(Typeface.code(byMeta: true))
                            .foregroundStyle(Palette.faint)
                            .lineLimit(open ? 3 : 1)
                            .truncationMode(.middle)
                    }
                }
                if open, let image = files.image { thumbnail(image) }
            }
        case .tooLarge(let bytes):
            Text("Too large to keep (\(ClipImage.megabytes(bytes)))")
                .font(Typeface.body())
                .foregroundStyle(Palette.dim)
        }
    }

    @ViewBuilder private func thumbnail(_ image: ClipImage) -> some View {
        if open {
            OpenThumbnail(image: image)
        } else {
            picture(image)
                .frame(maxHeight: 110, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    fileprivate static func picture(_ image: ClipImage) -> some View {
        Image(nsImage: image.thumbnail)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .clipShape(.rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.edge))
            .accessibilityLabel(image.kind)
    }

    private func picture(_ image: ClipImage) -> some View { Self.picture(image) }
}

/// An open image: as tall as its shape needs at the tile's width, up to
/// 320 pt (question 21). A flexible frame took the whole 320 pt whatever
/// the shape, leaving bands above and below. Opened, it's never shorter
/// than closed (the closed thumbnail is at most its own height at that
/// width), so the buttons under it only move down; a sliver of a banner
/// keeps 48 pt, its picture at the top.
private struct OpenThumbnail: View {
    let image: ClipImage
    @State private var width: CGFloat = 0

    static let tallest: CGFloat = 320
    static let shortest: CGFloat = 48

    var body: some View {
        let size = image.thumbnail.size
        let ratio = size.width > 0 ? size.height / size.width : 1
        // Its own height at the tile's width, kept between the two, and no
        // taller than the picture itself would be at its own size.
        let natural = width * ratio
        let height = width == 0 ? Self.shortest : min(Self.tallest, max(Self.shortest, natural))
        MediaHeader.picture(image)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height, alignment: .topLeading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// Save to Post, in the edit card: "Save to <post> ▾", the alt text, the
/// file name (the slug and a number), then a faint line naming the file it
/// makes and the Markdown it copies; on a single-file post of a site of
/// page bundles, Folder Post first, on unless turned off.
struct SaveToPostForm: View {
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    let tasks: TasksController
    let scope: RootPath?
    @State private var chosen: ClipboardController.PostChoice?
    @State private var alt = ""
    @State private var name = ""
    @State private var named = false
    @State private var folderPost = true
    @State private var anchor = MenuAnchor()

    private var choices: [ClipboardController.PostChoice] {
        clipboard.postChoices(scope: scope, isFocus: tasks.isFocusFile)
    }

    var body: some View {
        let choices = choices
        let choice = chosen.flatMap { c in choices.first { $0.post.file == c.post.file } } ?? choices.first
        let image = entry.media?.image
        let plan = choice.flatMap { choice in image.flatMap { clipboard.plan(choice, image: $0, name: name, alt: alt, folderPost: folderPost) } }
        EditCard(action: "Save to",
                 destination: choice.map { Text($0.post.title) } ?? Text("No drafts"),
                 choose: choices.count > 1 ? { menu(choices, current: choice).popUp(below: $0) } : nil,
                 chooseHelp: "Choose the draft; newest first, the focus leading", anchor: anchor,
                 note: choice.flatMap { choice in plan.map { note(choice, $0) } },
                 verb: "Save to Post", canSubmit: plan != nil,
                 cancel: { clipboard.savingToPost = nil }, submit: save,
                 field: AnyView(VStack(alignment: .leading, spacing: 3) {
                     label("Alt text")
                     CardField(text: $alt, placeholder: "What the image shows (optional)", label: "Alt text",
                               onSubmit: { _ in save() }, onCancel: { clipboard.savingToPost = nil })
                 }),
                 extra: AnyView(VStack(alignment: .leading, spacing: 3) {
                     label("File name")
                     TextField("File name", text: $name, prompt: Text("name"))
                         .textFieldStyle(.plain)
                         .font(Typeface.code())
                         .padding(EditCard.Metrics.fieldInset)
                         .background(Palette.overlay, in: .rect(cornerRadius: EditCard.Metrics.fieldRadius))
                         .onSubmit(save)
                         .onChange(of: name) { _, now in if now != suggested(choice) { named = true } }
                 }),
                 choice: choice.map { clipboard.offersFolderPost($0) } == true
                     ? AnyView(Toggle("Folder post", isOn: $folderPost)
                         .toggleStyle(.checkbox)
                         .font(Typeface.control())
                         .help("Make the post a folder of its own first (\((choice!.post.file.path as NSString).lastPathComponent) becomes …/index.md), so the image sits beside it"))
                     : nil)
            .padding(-EditCard.Metrics.margin.leading)
            .onAppear { name = suggested(choice) }
            .onChange(of: choice?.post.file) { if !named { name = suggested(choice) } }
            .onChange(of: folderPost) { if !named { name = suggested(choice) } }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(Typeface.meta()).foregroundStyle(Palette.faint)
    }

    private func suggested(_ choice: ClipboardController.PostChoice?) -> String {
        guard let choice, let image = entry.media?.image else { return "" }
        return clipboard.suggestedName(choice, image: image, folderPost: folderPost)
    }

    /// "Saves content/posts/s/s-1.png and copies ![…](s-1.png). ⌘Z removes the file."
    private func note(_ choice: ClipboardController.PostChoice, _ plan: ClipboardController.SavePlan) -> Text {
        let mono = Typeface.code(byMeta: true)
        // Paths as the site has them, from its own folder.
        let site = choice.site.ref.path
        func shown(_ path: String) -> String { site.isEmpty || !path.hasPrefix(site + "/") ? path : String(path.dropFirst(site.count + 1)) }
        let rule = clipboard.imageRule(for: choice.site)
        let why = plan.folderPost != nil || PostImages.isBundle(choice.post.file.path) ? ""
            : rule.setting ? ", as Settings › Sites says"
            : rule.learned ? ", where the site's posts keep theirs"
            : ", since this post is a single file"
        if let moved = plan.folderPost {
            let old = (choice.post.file.path as NSString).lastPathComponent
            let new = ((moved.path as NSString).deletingLastPathComponent as NSString).lastPathComponent + "/index.md"
            return Text("Makes \(Text(old).font(mono)) a folder post, \(Text(new).font(mono)), saves \(Text(shown(plan.image.path)).font(mono)) beside it, and copies \(Text(plan.markdown).font(mono)). ⌘Z puts both back.")
        }
        return Text("Saves \(Text(shown(plan.image.path)).font(mono))\(why), and copies \(Text(plan.markdown).font(mono)). ⌘Z removes the file.")
    }

    private func menu(_ choices: [ClipboardController.PostChoice], current: ClipboardController.PostChoice?) -> NSMenu {
        let menu = NSMenu()
        let sites = Set(choices.map(\.site.ref))
        menu.addItem(.sectionHeader(title: sites.count == 1 ? "\(choices[0].site.name) drafts" : "Drafts"))
        for choice in choices {
            let title = sites.count > 1 ? "\(choice.post.title) · \(choice.site.name)" : choice.post.title
            let item = ClosureMenuItem(title: title) { chosen = choice }
            item.state = choice.post.file == current?.post.file ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    private func save() {
        let choices = choices
        guard let choice = chosen.flatMap({ c in choices.first { $0.post.file == c.post.file } }) ?? choices.first,
              let image = entry.media?.image,
              let plan = clipboard.plan(choice, image: image, name: name, alt: alt, folderPost: folderPost) else { return }
        clipboard.saveToPost(entry, choice: choice, plan: plan)
    }
}
