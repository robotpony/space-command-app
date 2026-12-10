import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct EleventyTests {
    @Test func dirs() {
        let dirs = Eleventy.Dirs(config: """
        export default function (eleventyConfig) {
          eleventyConfig.addPassthroughCopy("img");
        }
        export const config = {
          dir: { input: "./src", output: "dist", data: "../_data" },
        };
        """)
        #expect(dirs.input == "src")
        #expect(dirs.output == "dist")
        #expect(Eleventy.Dirs(config: "module.exports = function () { return {}; };") == Eleventy.Dirs())
        #expect(Eleventy.Dirs(config: "config.dir.input = 'content';").input == "content")
        // Built at run time: the default.
        #expect(Eleventy.Dirs(config: "dir: { input: `${base}/src` }").input == "")
    }

    @Test func dataAndAddress() {
        #expect(Eleventy.tagsPosts(#"{ "tags": "posts", "layout": "post.njk" }"#))
        #expect(Eleventy.tagsPosts(#"export default { tags: ["posts"] };"#))
        #expect(!Eleventy.tagsPosts(#"{ "tags": "notes" }"#))
        #expect(Eleventy.address(metadata: Data(#"{"title": "x", "url": "https://e.example"}"#.utf8))?.absoluteString == "https://e.example/")
    }

    @Test func pagePaths() {
        #expect(Eleventy.pagePath(inside: "blog/stew.md", permalink: nil) == "blog/stew/")
        #expect(Eleventy.pagePath(inside: "blog/stew/index.md", permalink: nil) == "blog/stew/")
        #expect(Eleventy.pagePath(inside: "blog/stew.md", permalink: "/soup/") == "soup/")
        #expect(Eleventy.pagePath(inside: "blog/stew.md", permalink: "/feed.xml") == "feed.xml")
        #expect(Eleventy.pagePath(inside: "blog/stew.md", permalink: "/{{ page.fileSlug }}/") == "blog/stew/")
    }

    @Test func publish() {
        #expect(Eleventy.publish("---\ntitle: S\ndraft: true\n---\n", day: "2026-11-07") == .success("---\ntitle: S\ndraft: false\ndate: 2026-11-07\n---\n"))
        #expect(Eleventy.publish("---\ntitle: S\npermalink: false\ndate: 2026-01-01\n---\n", day: "2026-11-07") == .success("---\ntitle: S\ndate: 2026-01-01\n---\n"))
        #expect(Eleventy.publish("---\ntitle: S\npermalink: false\n---\n", day: "2026-11-07") == .success("---\ntitle: S\ndate: 2026-11-07\n---\n"))
        // Already published: nothing to take off.
        if case .success = Eleventy.publish("---\ntitle: S\n---\n", day: "d") { Issue.record("published twice") }
    }

    @Test func preview() {
        #expect(Eleventy.address(in: "[11ty] Server at http://localhost:8080/")?.absoluteString == "http://127.0.0.1:8080")
        #expect(StaticBlog.prepared("npx @11ty/eleventy --serve", freePort: { 8081 }) == "npx @11ty/eleventy --serve --port=8081")
    }

    /// Eleventy's server names no address, so Preview loads a preload that
    /// keeps it on 127.0.0.1, added to any NODE_OPTIONS already set.
    @Test func previewStaysOnLoopback() {
        #expect(StaticBlog.runsEleventy("npx @11ty/eleventy --serve"))
        #expect(StaticBlog.runsEleventy("npx @11ty/eleventy@3.0.0 --serve"))
        #expect(!StaticBlog.runsEleventy("npx hexo server"))
        #expect(!StaticBlog.runsEleventy("npm run eleventy-ish"))
        let path = "/Users/a/Library/Application Support/Space Command/preview-loopback.cjs"
        #expect(StaticBlog.loopbackNodeOptions(preload: path, existing: nil) == "--require \"\(path)\"")
        #expect(StaticBlog.loopbackNodeOptions(preload: path, existing: " ") == "--require \"\(path)\"")
        #expect(StaticBlog.loopbackNodeOptions(preload: path, existing: "--max-old-space-size=4096")
                == "--max-old-space-size=4096 --require \"\(path)\"")
        #expect(StaticBlog.loopbackNodeOptions(preload: "/a \"b\"/p.cjs", existing: nil) == #"--require "/a \"b\"/p.cjs""#)
        #expect(StaticBlog.loopbackPreload.contains(#"/^\d+$/"#))
        #expect(StaticBlog.loopbackPreload.contains("\"127.0.0.1\""))
    }
}
