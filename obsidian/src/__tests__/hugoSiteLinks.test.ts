import { describe, it, expect } from "vitest";
import { hugoPageAliases, hugoPageUrl, isSitePath, normalizeSitePath } from "../HugoParser";
import { SiteUrlIndex } from "../HugoTitleLinks";

describe("isSitePath", () => {
  it("is a root-relative path, not a protocol-relative URL or a vault-relative link", () => {
    expect(isSitePath("/blog/2025/a-post/")).toBe(true);
    expect(isSitePath("//cdn.example.com/x.js")).toBe(false);
    expect(isSitePath("blog/a-post")).toBe(false);
    expect(isSitePath("Page title")).toBe(false);
  });
});

describe("normalizeSitePath", () => {
  it("drops query and fragment, decodes, lowercases and adds the trailing slash", () => {
    expect(normalizeSitePath("/Blog/2025/A-Post")).toBe("/blog/2025/a-post/");
    expect(normalizeSitePath("/blog/a-post/?ref=x#intro")).toBe("/blog/a-post/");
    expect(normalizeSitePath("/blog/my%20post/")).toBe("/blog/my-post/");
    expect(normalizeSitePath("//blog//a-post")).toBe("/blog/a-post/");
  });

  it("leaves a file path without a trailing slash", () => {
    expect(normalizeSitePath("/index.xml")).toBe("/index.xml");
    expect(normalizeSitePath("/images/A.png")).toBe("/images/a.png");
  });
});

describe("hugoPageUrl", () => {
  it("is a regular page's folder and file name", () => {
    expect(hugoPageUrl("blog/2025/the-comfort-of-home-bases-for-creative-work.md")).toBe(
      "/blog/2025/the-comfort-of-home-bases-for-creative-work/"
    );
    expect(hugoPageUrl("pages/working-with-me-bruce-alderson.md")).toBe("/pages/working-with-me-bruce-alderson/");
  });

  it("is a leaf bundle's folder, with slug replacing the folder name", () => {
    expect(hugoPageUrl("blog/2026/not-a-chef/03-smart-content-on-markdown/index.md")).toBe(
      "/blog/2026/not-a-chef/03-smart-content-on-markdown/"
    );
    expect(
      hugoPageUrl("blog/2026/not-a-chef/03-smart-content-on-markdown/index.md", { slug: "smart-content-on-plain-markdown" })
    ).toBe("/blog/2026/not-a-chef/smart-content-on-plain-markdown/");
  });

  it("lets slug replace a regular page's file name", () => {
    expect(hugoPageUrl("blog/2013/old-name.md", { slug: "New Name" })).toBe("/blog/2013/new-name/");
  });

  it("is a section's folder for _index.md, and / for the home page", () => {
    expect(hugoPageUrl("blog/_index.md")).toBe("/blog/");
    expect(hugoPageUrl("_index.md")).toBe("/");
  });

  it("takes front-matter url outright", () => {
    expect(hugoPageUrl("pages/about.md", { url: "/about", slug: "ignored" })).toBe("/about/");
  });

  it("is null for a non-Markdown file", () => {
    expect(hugoPageUrl("blog/2025/a-post/cover.png")).toBeNull();
  });
});

describe("hugoPageAliases", () => {
  it("keeps root-relative aliases, normalized, from a list or one string", () => {
    expect(hugoPageAliases(["/old/Path", "relative/alias", 3])).toEqual(["/old/path/"]);
    expect(hugoPageAliases("/one")).toEqual(["/one/"]);
    expect(hugoPageAliases(undefined)).toEqual([]);
  });
});

describe("SiteUrlIndex", () => {
  it("resolves a site path, with or without its trailing slash, ignoring case", () => {
    const index = new SiteUrlIndex();
    index.set("content/blog/2025/a-post.md", "/blog/2025/a-post/");
    expect(index.resolve("/blog/2025/a-post/")).toBe("content/blog/2025/a-post.md");
    expect(index.resolve("/Blog/2025/a-post")).toBe("content/blog/2025/a-post.md");
    expect(index.resolve("/blog/2025/other/")).toBeNull();
    expect(index.resolve("blog/2025/a-post")).toBeNull();
  });

  it("prefers a page's own URL over another page's alias", () => {
    const index = new SiteUrlIndex();
    index.set("content/a.md", "/a/", ["/b/"]);
    index.set("content/b.md", "/b/");
    expect(index.resolve("/b/")).toBe("content/b.md");
    index.delete("content/b.md");
    expect(index.resolve("/b/")).toBe("content/a.md");
  });

  it("follows URL changes and deletions, reporting whether anything changed", () => {
    const index = new SiteUrlIndex();
    expect(index.set("content/a.md", "/a/")).toBe(true);
    expect(index.set("content/a.md", "/a/")).toBe(false);
    expect(index.set("content/a.md", "/new/")).toBe(true);
    expect(index.resolve("/a/")).toBeNull();
    expect(index.resolve("/new/")).toBe("content/a.md");
    expect(index.delete("content/a.md")).toBe(true);
    expect(index.delete("content/a.md")).toBe(false);
  });
});
