import MarkdownIt from "markdown-it";
import { describe, expect, it } from "vitest";
import { spaceCommandPreview } from "../previewPlugin";

function render(src: string, enabled = true): string {
  const md = new MarkdownIt({ html: true });
  spaceCommandPreview(md, { enabled: () => enabled, tickLink: (path, line, text) => `tick:${path}:${line}:${text}` });
  return md.render(src, { currentDocument: { scheme: "file", fsPath: "/notes/moon.md" } });
}

describe("preview", () => {
  it("draws a task's box as a tick link to its line, and its tags as chips", () => {
    const out = render("# Moon\n\n- [ ] tune the rover #todo #p1\n- [x] pack the cheese #todone\n");
    expect(out).toContain('<li class="sc-task"><a class="sc-box" href="tick:/notes/moon.md:2:tune the rover" title="Mark Done"></a><span class="sc-text">tune the rover <span class="sc-tag sc-plain">#todo</span> <span class="sc-tag sc-p1">#p1</span></span></li>');
    expect(out).toContain('<li class="sc-done sc-task"><a class="sc-box sc-checked" href="tick:/notes/moon.md:3:pack the cheese" title="Reopen"></a><span class="sc-text">pack the cheese <span class="sc-tag sc-done">#todone</span></span></li>');
  });

  it("leaves code, links and plain lists alone", () => {
    const out = render("- plain bullet\n- use `#p0` here\n\n```\n- [ ] code #todo\n```\n");
    expect(out).not.toMatch(/sc-(tag|box|task|done)/);
  });

  it("draws nothing when Tag Colours is off", () => {
    expect(render("- [ ] tune the rover #todo\n", false)).toBe("<ul>\n<li>[ ] tune the rover #todo</li>\n</ul>\n");
  });

  it("escapes the link", () => {
    expect(render('- [ ] a "quote" & more #todo\n')).toContain('href="tick:/notes/moon.md:0:a &quot;quote&quot; &amp; more"');
  });
});
