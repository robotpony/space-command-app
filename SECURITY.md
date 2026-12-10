# Security

If you find a security problem in Space Command or one of its integrations, email support@space-command.ca rather than opening a public issue. Say what you found, how to reproduce it, and which version you were using (Space Command › About, or the integration's version).

You'll get a reply within a week. Fixes ship in the next beta, and the changelog says what changed once the fix is out.

## What's in scope

- The Space Command app (`App/`, `Sources/`).
- Space Command for Claude Code, Obsidian and VS Code (`integrations/`).
- The release and update path: the Sparkle feed and the downloads on space-command.ca and GitHub Releases.

Space Command runs a site's own tools (Hugo, Jekyll, Eleventy, Astro, Hexo) when you press Preview or make a new post, so a site folder you don't trust can run code that way. That's expected, not a vulnerability.
