import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct AstroTests {
    @Test func config() {
        let config = Astro.Config(text: """
        import { defineConfig } from 'astro/config';
        export default defineConfig({
          site: 'https://astro.example',
          base: '/blog',
          integrations: [mdx(), sitemap()],
        });
        """)
        #expect(config.address?.absoluteString == "https://astro.example/blog/")
        #expect(config.outDir == "dist")
        #expect(Astro.Config(text: "export default defineConfig({ outDir: './build' })").outDir == "build")
        #expect(Astro.Config(text: "export default defineConfig({})").address == nil)
    }

    @Test func collections() {
        #expect(Astro.globBases("""
        const blog = defineCollection({
          loader: glob({ base: './src/content/blog', pattern: '**/*.{md,mdx}' }),
        });
        const notes = defineCollection({ loader: glob({ pattern: "**/*.md", base: "src/data/notes" }) });
        """) == ["src/content/blog", "src/data/notes"])
    }

    @Test func days() {
        #expect(Astro.day(of: "Jul 08 2022") == "2022-07-08")
        #expect(Astro.day(of: "July 8, 2022") == "2022-07-08")
        #expect(Astro.day(of: "2026-11-07T10:00:00Z") == "2026-11-07")
        #expect(Astro.day(fields: ["pubDate": "Jul 08 2022"], date: "2020-01-01") == "2022-07-08")
        #expect(Astro.day(fields: nil, date: "2020-01-01") == "2020-01-01")
        #expect(Astro.dateKey([["title", "date"], ["title"]]) == "date")
        #expect(Astro.dateKey([["title"]]) == "pubDate")
    }

    @Test func pagePaths() {
        #expect(Astro.pagePath(collection: "src/content/blog", inside: "first-post.md", slug: nil) == "blog/first-post/")
        #expect(Astro.pagePath(collection: "src/content/blog", inside: "2024/Rye/index.mdx", slug: nil) == "blog/2024/rye/")
        #expect(Astro.pagePath(collection: "src/content/blog", inside: "x.md", slug: "soup") == "blog/soup/")
    }

    @Test func publish() {
        #expect(Astro.publish("---\ntitle: S\ndraft: true\n---\n", day: "2026-11-07", dateKey: "pubDate")
            == .success("---\ntitle: S\ndraft: false\npubDate: 2026-11-07\n---\n"))
        #expect(Astro.publish("---\ntitle: S\npubDate: 'Jul 08 2022'\ndraft: true\n---\n", day: "2026-11-07", dateKey: "pubDate")
            == .success("---\ntitle: S\npubDate: 'Jul 08 2022'\ndraft: false\n---\n"))
    }

    @Test func newPosts() {
        let newest = "---\ntitle: 'First post'\ndescription: 'Lorem ipsum'\npubDate: 'Jul 08 2022'\nheroImage: '../../assets/hero.jpg'\ntags: [a, b]\nfeatured: true\n---\nBody\n"
        #expect(Astro.newPost(title: "Rye", newest: newest, day: "2026-11-07", dateKey: "pubDate", usesDraft: false)
            == "---\ntitle: \"Rye\"\ndescription: \"\"\npubDate: 2026-11-07\nheroImage: \"\"\ntags: []\nfeatured: false\n---\n\n")
        #expect(Astro.newPost(title: "Rye", newest: nil, day: "2026-11-07", dateKey: "pubDate", usesDraft: true)
            == "---\ntitle: \"Rye\"\npubDate: 2026-11-07\ndraft: true\n---\n\n")
    }

    @Test func preview() {
        #expect(Astro.address(in: "┃ Local    http://localhost:4321/")?.absoluteString == "http://127.0.0.1:4321")
        #expect(Astro.address(in: "┃ Network  use --host to expose") == nil)
        #expect(StaticBlog.prepared("npx astro dev", freePort: { 4322 }) == "npx astro dev --port 4322")
    }
}
