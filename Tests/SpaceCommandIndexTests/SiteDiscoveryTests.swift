import Foundation
@testable import SpaceCommandIndex
import SpaceCommandCore
import Testing

/// SiteDiscovery.Names: what a site is called on Posts, the one rule the
/// Jekyll and Hexo, Eleventy, Astro and plain-blog sites share.
struct SiteDiscoveryTests {
    private let names = SiteDiscovery.Names(
        projects: [ProjectInfo(ref: RootPath(root: "r", path: "kitchen"), project: Project(name: "kitchen", path: "kitchen", signals: [.git]))],
        grants: [GrantRecord(rootID: "r", bookmark: Data(), path: "/Users/someone/projects", position: 0, addedAt: Date())])

    @Test func aProjectsOwnSiteTakesItsName() {
        let named = names.title(RootPath(root: "r", path: "kitchen"))
        #expect(named.title == "kitchen")
        #expect(named.nestedIn == nil)
    }

    @Test func aSiteInsideAProjectIsNamedInsideItAndNestedInIt() {
        let named = names.title(RootPath(root: "r", path: "kitchen/site/blog"))
        #expect(named.title == ProjectInfo.nestedName("blog", at: "kitchen/site/blog", in: "kitchen", at: "kitchen"))
        #expect(named.title != "blog")
        #expect(named.nestedIn == RootPath(root: "r", path: "kitchen"))
    }

    @Test func aSiteOutsideAnyProjectTakesItsFoldersName() {
        #expect(names.title(RootPath(root: "r", path: "notes/blog")) == ("blog", nil))
        // The root itself: the granted folder's name.
        #expect(names.title(RootPath(root: "r", path: "")).title == "projects")
        // A root that isn't granted has no name to give.
        #expect(names.title(RootPath(root: "gone", path: "")).title == "")
    }
}
