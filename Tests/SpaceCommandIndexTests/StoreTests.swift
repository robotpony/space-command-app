import Foundation
import Testing
@testable import SpaceCommandIndex
@testable import SpaceCommandCore

@Suite struct StoreTests {
    @Test func itemsRoundTripThroughTheStore() throws {
        let text = """
        # Notes

        ### Launch #todo #p1 #space-command
        - [ ] Write the post
        - [x] Pick a date

        - Call the printer #todo #focus
        - ~~Old plan~~ #idea #snooze
        """
        let parsed = DocumentParser.parse(text, path: "notes/launch.md")
        let store = try Store()
        let file = FileRecord(rootID: "r", path: "notes/launch.md", inode: 1, mtime: 1, size: 1, hash: Data([1]),
                              evicted: false, shape: parsed.shape.rawValue, reviewedKey: nil, reviewedDay: nil,
                              declaresProject: false, plan: nil)
        try store.save(file, items: parsed.items)
        let back = try store.itemRecords().compactMap { $0.payload.item(path: $0.path) }
        #expect(back == parsed.items)
        #expect(back.count == 5)
    }

    @Test func taskFileItemsRoundTrip() throws {
        let text = "## Open\n\n### Crash on save\n\nSteps.\n\n## Fixed\n\n### Old one\n"
        let parsed = DocumentParser.parse(text, path: "app/BUGS.md")
        let store = try Store()
        try store.save(FileRecord(rootID: "r", path: "app/BUGS.md", inode: 1, mtime: 1, size: 1, hash: nil, evicted: false,
                                  shape: nil, reviewedKey: nil, reviewedDay: nil, declaresProject: false, plan: nil),
                       items: parsed.items)
        #expect(try store.itemRecords().compactMap { $0.payload.item(path: $0.path) } == parsed.items)
    }

    @Test func clearingTheCacheKeepsAppSideState() throws {
        let store = try Store()
        try store.save(GrantRecord(rootID: "r", bookmark: Data([1]), path: "/x", position: 0, addedAt: Date()))
        try store.setPromoted(RootPath(root: "r", path: "book"), true)
        try store.save(TagLinkRecord(tag: "web", rootID: nil, path: nil))
        let anchor = Anchor(path: "a.md", text: "Ship", heading: nil, neighbours: 7)
        try store.setUIState("collapsed", for: anchor, value: Data([1]))
        try store.save(FolderRecord(rootID: "r", path: "", markers: [".git"], chapterFiles: 0))
        try store.save(RootStateRecord(rootID: "r", eventID: 5, deviceUUID: nil, configHash: nil, configProblems: [], scannedAt: nil))

        try store.clearCache()

        #expect(try store.folders(in: "r").isEmpty)
        #expect(try store.rootState("r") == nil)
        #expect(try store.grants().map(\.rootID) == ["r"])
        #expect(try store.promotions().map(\.path) == ["book"])
        #expect(try store.tagLinks()["web"] != nil)
        #expect(try store.uiState("collapsed", for: anchor) == Data([1]))
    }

    @Test func forgettingAFolderTakesWhatsUnderIt() throws {
        let store = try Store()
        for path in ["a/x.md", "a/b/y.md", "ab/z.md"] {
            try store.save(FileRecord(rootID: "r", path: path, inode: 1, mtime: 1, size: 1, hash: nil, evicted: false,
                                      shape: nil, reviewedKey: nil, reviewedDay: nil, declaresProject: false, plan: nil),
                           items: [])
        }
        try store.forget("r", under: "a")
        #expect(try store.files(in: "r").keys.sorted() == ["ab/z.md"])
    }

    @Test func databaseOnDiskReopens() throws {
        let tree = try TempTree()
        let url = tree.url.appending(path: "Index/index.sqlite")
        try Store(url: url).save(GrantRecord(rootID: "r", bookmark: Data([1]), path: "/x", position: 0, addedAt: Date()))
        #expect(try Store(url: url).grants().count == 1)
    }
}
