import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: Sites

/// Settings › Sites (Hugo Sites until plain Markdown blogs, question 156):
/// whether a Hugo site inside a project becomes a
/// project of its own, the folders whose sites never do, and the Preview
/// command. It's to take post defaults too
/// (docs/design/settings.md, A Hugo Sites tab).
struct HugoSitesSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Show posts for sites", group: "Posts", also: "blog posts hugo jekyll hexo eleventy astro"),
        SettingsEntry("When Preview starts", group: "Preview",
                      also: "preview hugo server browser open page site background in front don't open it"),
        SettingsEntry("Treat sites inside a project as projects", group: "Sites inside projects", also: "microsite docs hugo jekyll hexo eleventy astro blog"),
        SettingsEntry("Never treat as sites", group: "Sites inside projects", also: "never treat these as sites not sites fixtures exampleSite hugo",
                      unfolds: NotSitesFold.key),
        SettingsEntry("New posts", group: "Site settings", also: "folders single files bundles section layout"),
        SettingsEntry("Recent", group: "Site settings", also: "all sites published count"),
        SettingsEntry("Draft note", group: "Site settings", also: "working_on front matter field"),
        SettingsEntry("Images", group: "Site settings", also: "save to post image folder static bundle screenshots"),
        SettingsEntry("Preview", group: "Site settings", also: "hugo server command config preview.toml"),
        SettingsEntry("System", group: "Site settings", also: "hugo markdown blog plain"),
        SettingsEntry("Stop Treating as Blog", group: "Site settings", also: "markdown blog folder"),
    ]
    /// Read in the body, so the groups follow the index.
    let sites: () -> [HugoSite]
    let nav: SettingsNav
    let library: Library
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        let all = sites()
        if let ref = nav.site, let site = all.first(where: { $0.ref == ref }) {
            // A site's own page, its name in the title row.
            Form {
                SiteSection(site: site, library: library)
            }
            .formStyle(.grouped)
            .fillsPane()
            .id(ref)
        } else {
            list(all)
        }
    }

    /// As the mock's Proposed pane (mocks/settings-system-style.html): Posts,
    /// Preview, Sites inside projects (with Never folded under it, 122) and
    /// Site settings, each with its line.
    private func list(_ all: [HugoSite]) -> some View {
        Form {
            PaneCard(tab: .hugoSites)
            Section(settings: "Posts", explain: "Which sites list their posts on the Posts tab.") {
                Toggle(isOn: $prefs.postsForSites) {
                    Text("Show posts for sites")
                    Text("Off, show each site from the Posts tab.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "Preview", explain: "Seeing a post as it will look, served by the site's own tools.") {
                Picker(selection: $prefs.previewOpening) {
                    ForEach(Preferences.PreviewOpening.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("When Preview starts")
                    Text("Preview on a post always opens its page in front.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "Sites inside projects",
                    explain: "A docs/ site or blog inside a project, as a project of its own.") {
                Toggle("Treat sites inside a project as projects", isOn: $prefs.micrositesAreProjects)
                if prefs.micrositesAreProjects {
                    NotSitesFold(nav: nav)
                }
            }
            // One row per site, opening its own page (question 89).
            if !all.isEmpty {
                Section(settings: "Site settings", explain: "Each site's new posts, images, draft note, and Preview command.") {
                    ForEach(all, id: \.ref) { site in
                        SiteRow(site: site) { nav.open(.hugoSites, site: site.ref) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }
}

/// A site in Sites' list: its name, its kind and what it sets for itself,
/// and a ›. The whole row opens its page.
struct SiteRow: View {
    let site: HugoSite
    let open: () -> Void
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        Button(action: open) {
            HStack(spacing: SettingsType.scaled(8)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(site.name)
                    Text(summary).font(SettingsType.note).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(SettingsType.note.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Open \(site.name)'s settings")
    }

    /// The site's kind, "Hugo"; what it sets shows on its page (item 50).
    private var summary: String { site.system == .markdown ? "Markdown blog" : site.system.title }
}

/// One site's page: a card naming it, its kind and folder, then New posts
/// (how they're laid out, where their images go, the draft note's field)
/// and Preview (its command), each with its line (question 121), then how
/// many recent posts All sites shows, and Stop Treating as Blog. Kept
/// app-side, per site, as before.
struct SiteSection: View {
    let site: HugoSite
    @Bindable private var prefs = Preferences.shared

    let library: Library?

    private var kind: String { site.system == .markdown ? "Markdown blog" : site.system.title }

    /// "Hugo · ~/projects/sites/w42".
    private var detail: String {
        guard let folder = library?.folder(of: site.ref), !folder.isEmpty else { return kind }
        return "\(kind) · \(abbreviated(URL(fileURLWithPath: folder)))"
    }

    var body: some View {
        // Each names its system (question 156).
        PaneCard(tab: .hugoSites, title: site.name, detail: detail)
        Section(settings: "New posts", explain: "Where a new post goes, and how it's made.") {
            if site.system == .hugo {
                let layout = PostsController.layout(of: site)
                LabeledContent {
                    NewPostLayoutPicker(site: site)
                } label: {
                    Text("New posts")
                    Text(HugoNewPost.summary(PostsController.sections(of: site), layout: layout)).font(SettingsType.note).foregroundStyle(.secondary)
                }
            } else if site.system.staticKind != nil || site.system == .astro {
                LabeledContent("New posts") {
                    // The drafts folder (Astro's, the collection's), inside the site.
                    Text((site.draftsFolder ?? "_drafts").dropFirst(site.buildRef.path.isEmpty ? 0 : site.buildRef.path.count + 1) + "/")
                        .font(SettingsType.mono)
                }
            } else {
                LabeledContent("New posts") {
                    Text("Beside the newest post")
                }
            }
            LabeledContent {
                SiteImagesField(site: site, library: library)
            } label: {
                Text("Images")
                Text(SiteImagesField.note(site, library: library)).font(SettingsType.note).foregroundStyle(.secondary)
            }
            if site.system.builds {
                LabeledContent("Draft note") {
                    SiteNoteField(site: site)
                }
            }
        }
        if site.system.builds {
            // Jekyll's and Hexo's default is their own (question 6), shown
            // as the field's placeholder, so the line needn't say it (14).
            Section(settings: "Preview", explain: "The command ▶ runs in the site's folder.") {
                LabeledContent("Command") {
                    SitePreviewField(site: site, library: library)
                }
            }
        }
        Section(settings: "Posts", explain: "How many of this site's posts count as recent, and where they're kept.") {
            LabeledContent("Recent") {
                Text("\(PostsController.recentCount) posts")
            }
            if site.isChosen, let library {
                // How to undo Treat as Blog, where it's kept (question 150).
                if library.snapshot?.configBlogs.contains(site.ref) == true {
                    LabeledContent("Kept in") {
                        Text(".spacecommand.toml").font(SettingsType.mono)
                    }
                } else {
                    LabeledContent {
                        Button("Stop Treating as Blog") { library.treatAsBlog(site.ref, false) }
                    } label: {
                        Text("A folder of Markdown posts")
                        Text("You made it a blog. Its posts go back to being notes.").font(SettingsType.note).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// A site's own Preview command: Return or leaving the field saves it;
/// blank runs the command for every site (docs/design/posts.md, Preview
/// and a site's preview config).
struct SitePreviewField: View {
    let site: HugoSite
    let library: Library?
    @Bindable private var prefs = Preferences.shared
    @State private var text = ""
    @FocusState private var editing: Bool

    var body: some View {
        TextField("Preview", text: $text, prompt: Text(fallback))
            .labelsHidden()
            .font(SettingsType.mono)
            .multilineTextAlignment(.trailing)
            .focused($editing)
            .onAppear { text = prefs.previewCommands[site.ref] ?? "" }
            .onChange(of: prefs.previewCommands[site.ref]) { _, now in if !editing { text = now ?? "" } }
            .onSubmit(save)
            .onChange(of: editing) { _, now in if !now { save() } }
    }

    /// What blank runs: everyone's Hugo command, or Jekyll's or Hexo's own.
    private var fallback: String {
        PostsController.defaultPreviewCommand(for: site, folder: library?.folder(of: site.ref) ?? "")
    }

    private func save() {
        let command = text.trimmingCharacters(in: .whitespacesAndNewlines)
        prefs.previewCommands[site.ref] = command.isEmpty || command == fallback ? nil : command
        text = prefs.previewCommands[site.ref] ?? ""
    }
}

/// Where Save to Post puts a site's images: blank follows what its posts
/// show (or the system's default), shown as the prompt; `.` is beside the
/// post, `/images/<slug>` a site path, `images/<slug>` beside it in a folder
/// (docs/design/clipboard.md › Images, files and Save to Post, question 112).
struct SiteImagesField: View {
    let site: HugoSite
    let library: Library?
    @Bindable private var prefs = Preferences.shared
    @State private var text = ""
    @FocusState private var editing: Bool

    /// What blank means here: the rule the site's posts show, or the default.
    static func learned(_ site: HugoSite, library: Library?) -> (rule: String, learned: Bool) {
        let learned = library.flatMap { library in
            ClipboardController.learnedRule(site) { file in library.url(of: file.root).map { $0.appending(path: file.path) } }.rule
        }
        return (learned ?? ClipboardController.defaultRule(site), learned != nil)
    }

    static func note(_ site: HugoSite, library: Library?) -> String {
        let (rule, learned) = learned(site, library: library)
        // Hexo's post asset folders: a folder named for each post, beside it.
        let shown = rule.isEmpty ? (site.postAssets ? "each post's own folder" : "beside each post") : rule + "/"
        return "Where Save to Post puts images. " + (learned ? "Blank follows its posts: \(shown)." : "Blank: \(shown).")
    }

    var body: some View {
        let (rule, _) = Self.learned(site, library: library)
        TextField("Images", text: $text, prompt: Text(rule.isEmpty ? "." : rule))
            .labelsHidden()
            .font(SettingsType.mono)
            .multilineTextAlignment(.trailing)
            .focused($editing)
            .onAppear { text = prefs.imageFolders[site.ref] ?? "" }
            .onSubmit(save)
            .onChange(of: editing) { _, now in if !now { save() } }
    }

    private func save() {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        prefs.imageFolders[site.ref] = typed.isEmpty ? nil : typed
        text = typed
    }
}

/// A site's draft note field: Return or leaving the field saves it; blank
/// is the default, `working_on`.
struct SiteNoteField: View {
    let site: HugoSite
    @Bindable private var prefs = Preferences.shared
    @State private var text = ""
    @FocusState private var editing: Bool

    var body: some View {
        TextField("Draft note", text: $text, prompt: Text(PostFacts.defaultNoteField))
            .labelsHidden()
            .font(SettingsType.mono)
            .multilineTextAlignment(.trailing)
            .focused($editing)
            .onAppear { text = prefs.draftNoteFields[site.ref] ?? site.noteField }
            .onSubmit(save)
            .onChange(of: editing) { _, now in if !now { save() } }
    }

    private func save() {
        let field = text.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: ":"))
        prefs.draftNoteFields[site.ref] = field.isEmpty || field == PostFacts.defaultNoteField ? nil : field
        text = field.isEmpty ? PostFacts.defaultNoteField : field
    }
}

/// Settings › Sites › Never treat as sites, folded in place under Treat
/// sites inside a project as projects (question 122, C): the folders whose
/// sites, of any kind, are fixtures (a theme's `exampleSite`, its test
/// sites), which stay inside their project rather than becoming projects.
/// Their files are read all the same; ignores are what skip files. Folded
/// to start; search's match, or `--unfold`, opens it.
struct NotSitesFold: View {
    static let key = "notSites"
    let nav: SettingsNav
    @Bindable private var prefs = Preferences.shared
    @State private var open: Bool = {
        #if DEBUG
        CommandLine.arguments.contains("--unfold")
        #else
        false
        #endif
    }()
    @State private var selection: String?
    @State private var newEntry: String?
    @FocusState private var editing: Bool

    var body: some View {
        Button {
            withAnimation(Motion.open) { open.toggle() }
        } label: {
            HStack(spacing: SettingsType.scaled(8)) {
                Image(systemName: "chevron.right")
                    .font(.system(size: SettingsType.scaled(12), weight: .semibold))
                    .rotationEffect(.degrees(open ? 90 : 0))
                    .foregroundStyle(.secondary)
                    .frame(width: SettingsType.scaled(16))
                Text("Never treat as sites")
                Spacer(minLength: 0)
                Text(count(prefs.notSites.count, "folder")).foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(open ? "Hide the folders never treated as sites" : "Show the folders never treated as sites")
        .accessibilityValue(open ? "Shown" : "Hidden")
        .onChange(of: nav.unfold, initial: true) { _, key in
            guard key == Self.key else { return }
            open = true
            nav.unfold = nil
        }
        if open {
            VStack(alignment: .leading, spacing: SettingsType.scaled(8)) {
                Text("Folders by these names are never sites, like a theme's exampleSite.")
                    .font(SettingsType.note)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                CappedList(maxHeight: SettingsType.scaled(200)) {
                    ForEach(prefs.notSites, id: \.self) { entry in
                        Text(entry)
                            .font(SettingsType.mono)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .selectableRow(entry == selection)
                            .contentShape(Rectangle())
                            .onTapGesture { selection = entry }
                    }
                }
                if newEntry != nil {
                    TextField("Folder name or pattern", text: Binding(get: { newEntry ?? "" }, set: { newEntry = $0 }))
                        .font(SettingsType.mono)
                        .labelsHidden()
                        .focused($editing)
                        .onSubmit(commit)
                        .onExitCommand { newEntry = nil }
                }
                PlusMinus(add: { newEntry = ""; editing = true }, remove: remove, canRemove: selection != nil)
            }
            .padding(.leading, SettingsType.scaled(24))
        }
    }

    private func commit() {
        let entry = (newEntry ?? "").trimmingCharacters(in: .whitespaces)
        newEntry = nil
        guard !entry.isEmpty, !prefs.notSites.contains(entry) else { return }
        prefs.notSites.append(entry)
    }

    private func remove() {
        guard let selection else { return }
        prefs.notSites.removeAll { $0 == selection }
        self.selection = nil
    }
}
