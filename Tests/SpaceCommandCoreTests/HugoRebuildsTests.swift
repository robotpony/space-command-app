import SpaceCommandCore
import Testing

/// What `hugo server` printed on a rebuild that failed, then one that built
/// (hugo v0.169.0, 2026-11-12).
@Suite struct HugoRebuildsTests {
    static let failed = """
    Change detected, rebuilding site (#1).
    2026-11-12 13:22:17.124 -0700
    Template changed /index.html
    ERROR Rebuild failed: process: "/tmp/site/layouts/index.html:1:1": parse of template failed unexpected "<" in operand
    Web Server is available at //localhost:1399/ (bind address 127.0.0.1)
    Total in 3 ms
    """
    static let built = """
    Change detected, rebuilding site (#2).
    2026-11-12 13:22:20.125 -0700
    Template changed /index.html
    WARN  found no layout file for "html" for kind "taxonomy".
    Web Server is available at //localhost:1399/ (bind address 127.0.0.1)
    Total in 2 ms
    """

    private func read(_ text: String, into rebuilds: inout HugoRebuilds) -> Bool {
        text.split(separator: "\n").map { rebuilds.read(String($0)) }.contains(true)
    }

    @Test func aFailedRebuildIsBrokenUntilOneBuilds() {
        var rebuilds = HugoRebuilds()
        #expect(read(Self.failed, into: &rebuilds))
        #expect(rebuilds.broken == nil)
        let settled = rebuilds.settle()
        #expect(settled)
        #expect(rebuilds.broken?.count == 1)
        #expect(rebuilds.broken?.first?.hasPrefix("ERROR Rebuild failed") == true)
        #expect(read(Self.built, into: &rebuilds))
        let cleared = rebuilds.settle()
        #expect(cleared)
        #expect(rebuilds.broken == nil)
    }

    @Test func anErrorReadAfterTotalStillCounts() {
        var rebuilds = HugoRebuilds()
        _ = rebuilds.read("Change detected, rebuilding site (#1).")
        let ended = rebuilds.read("Total in 3 ms")
        #expect(ended)
        _ = rebuilds.read("\u{1B}[31mERROR\u{1B}[0m template: index.html:3: unexpected EOF")
        rebuilds.settle()
        #expect(rebuilds.broken == ["ERROR template: index.html:3: unexpected EOF"])
    }

    @Test func theFirstBuildAndAGoodRebuildChangeNothing() {
        var rebuilds = HugoRebuilds()
        _ = rebuilds.read("Built in 1 ms")
        let first = rebuilds.settle()
        #expect(!first)
        #expect(read(Self.built, into: &rebuilds))
        let good = rebuilds.settle()
        #expect(!good)
        #expect(rebuilds.broken == nil)
    }

    /// The drop names the rebuild's error by its place.
    @Test func aRebuildErrorHasItsPlace() {
        let problems = HugoServer.problems(in: #"ERROR Rebuild failed: process: "/tmp/site/layouts/home.html:1:1": parse of template failed unexpected "<" in operand"#,
                                           folder: "/tmp/site")
        #expect(problems.last?.place == "layouts/home.html, line 1")
        // `--preview-state broken`'s line, already relative to the site.
        let fixture = HugoServer.problems(in: #"ERROR Rebuild failed: process: "layouts/index.html:45:18": parse of template failed unexpected "<" in operand"#,
                                          folder: "/Users/someone/site")
        #expect(fixture.last?.place == "layouts/index.html, line 45")
        // `--preview-state failed`'s, the same.
        let failed = HugoServer.problems(in: #"ERROR error building site: render: [en v1.0.0 guest] failed to render pages: render of "/" failed: "layouts/index.html:45:18": execute of template failed: template: index.html:45:18: executing "main" at <partial "method/is.html" .>: error calling partial: partial "method/is.html" not found"#,
                                         folder: "/tmp/site")
        #expect(failed.last?.place == "layouts/index.html, line 45")
    }
}
